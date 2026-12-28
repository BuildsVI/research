/* ============================================================
 * ETHX Protocol — Protocol actions (write path)
 *
 * Every write the UI can perform, mapped to the SHIPPED contract
 * surface:
 *   - Retail ETHR mint/redeem   -> Issuer (ETHR.mint is whitelist-gated)
 *   - sETHR deposit             -> sETHR.deposit (ERC4626)
 *   - sETHR withdraw            -> sETHR.cooldown -> claim (ticket model)
 *   - ETH -> ETHX -> stake      -> ETHXZapper.buyAndStakeETH (+ UniV3 quote)
 *   - stake/unstake/claim/exit  -> ETHXStaking
 *   - distribute fees           -> FeeSplitter
 * ========================================================= */

(function () {
  const A = {};
  const { parseUnits } = window.STRC_FMT;
  const W = () => window.STRC.web3;
  const C = () => window.STRC_CONFIG;

  function me() { return W().account(); }
  function defaultSlip() { return BigInt(C().defaults.slippageBps); }
  function applySlippage(amount, bps) {
    const b = BigInt(bps ?? C().defaults.slippageBps);
    return (amount * (10_000n - b)) / 10_000n;
  }

  /* ---- Cooldown ticket tracking (localStorage) -------------------------- */
  function ticketKey() { return 'strc.tickets.' + (me() || '').toLowerCase(); }
  function getTicketIds() {
    try { return JSON.parse(localStorage.getItem(ticketKey()) || '[]'); }
    catch { return []; }
  }
  function addTicketId(id) {
    const s = String(id);
    const a = getTicketIds();
    if (!a.includes(s)) { a.push(s); localStorage.setItem(ticketKey(), JSON.stringify(a)); }
  }
  function forgetTicketId(id) {
    const s = String(id);
    localStorage.setItem(ticketKey(), JSON.stringify(getTicketIds().filter(x => x !== s)));
  }

  /* ---- ETHR (retail, via Issuer) --------------------------------------- */

  /** Mint ETHR by sending ETH (ETH -> WETH -> ETHR at par). */
  A.mintEthr = async function (ethAmount) {
    if (!window.STRC.ui.requireConfigured('Issuer')) return;
    if (!window.STRC.ui.requireConfigured('ETHR'))   return;
    const signer = W().requireSigner();
    const eth = parseUnits(ethAmount, 18);
    if (eth <= 0n) throw new Error('Enter a positive ETH amount.');

    const ethr = W().contract('ETHR');                 // read
    let minOut = 0n;
    try { minOut = applySlippage(await ethr.quoteMint(eth)); } catch { /* fall back to 0 */ }

    const issuer = W().contract('Issuer', signer);
    const tx = await issuer.mintETHRfromETH(me(), minOut, { value: eth });
    return await W().txWait(Promise.resolve(tx), 'Mint ETHR');
  };

  /** Redeem ETHR back to ETH (via Issuer, unwrapped). */
  A.redeemEthr = async function (ethrAmount) {
    if (!window.STRC.ui.requireConfigured('Issuer')) return;
    if (!window.STRC.ui.requireConfigured('ETHR'))   return;
    const signer = W().requireSigner();
    const amt = parseUnits(ethrAmount, 18);
    if (amt <= 0n) throw new Error('Enter a positive ETHR amount.');

    const ethr = W().contract('ETHR');
    let minWeth = 0n;
    try { minWeth = applySlippage(await ethr.quoteRedeem(amt)); } catch { /* 0 */ }

    // Issuer pulls ETHR from the user, so approve it.
    await W().ensureAllowance(C().contracts.ETHR, me(), C().contracts.Issuer, amt);
    const issuer = W().contract('Issuer', signer);
    const tx = await issuer.redeemETHR(amt, me(), minWeth, true /* asETH */);
    return await W().txWait(Promise.resolve(tx), 'Redeem ETHR');
  };

  /* ---- sETHR (ERC-4626 vault) ------------------------------------------ */

  /** Deposit already-held ETHR into the sETHR vault. */
  A.depositSethr = async function (ethrAmount) {
    if (!window.STRC.ui.requireConfigured('sETHR')) return;
    if (!window.STRC.ui.requireConfigured('ETHR'))  return;
    const signer = W().requireSigner();
    const amt = parseUnits(ethrAmount, 18);
    if (amt <= 0n) throw new Error('Enter a positive ETHR amount.');
    await W().ensureAllowance(C().contracts.ETHR, me(), C().contracts.sETHR, amt);
    const sethr = W().contract('sETHR', signer);
    const tx = await sethr.deposit(amt, me());
    return await W().txWait(Promise.resolve(tx), 'Deposit ETHR');
  };

  /** Deposit ETH straight into sETHR (ETH -> ETHR -> sETHR) via Issuer. */
  A.depositEthToSethr = async function (ethAmount) {
    if (!window.STRC.ui.requireConfigured('Issuer')) return;
    if (!window.STRC.ui.requireConfigured('sETHR'))  return;
    const signer = W().requireSigner();
    const eth = parseUnits(ethAmount, 18);
    if (eth <= 0n) throw new Error('Enter a positive ETH amount.');
    let minShares = 0n;
    try {
      const issuerRead = W().contract('Issuer');
      const [, sharesOut] = await issuerRead.quoteDeposit(eth);
      minShares = applySlippage(sharesOut);
    } catch { /* 0 */ }
    const issuer = W().contract('Issuer', signer);
    const tx = await issuer.depositETH(me(), minShares, { value: eth });
    return await W().txWait(Promise.resolve(tx), 'Deposit ETH → sETHR');
  };

  /** Begin cooldown on sETHR shares. Records the ticket id locally. */
  A.startCooldown = async function (sharesAmount) {
    if (!window.STRC.ui.requireConfigured('sETHR')) return;
    const signer = W().requireSigner();
    const amt = parseUnits(sharesAmount, 18);
    if (amt <= 0n) throw new Error('Enter a positive share amount.');
    const sethr = W().contract('sETHR', signer);
    const receipt = await W().txWait(Promise.resolve(await sethr.cooldown(amt)), 'Start cooldown');
    // Parse the CooldownStarted event to capture the ticket id.
    try {
      const iface = sethr.interface;
      for (const log of receipt.logs) {
        let parsed; try { parsed = iface.parseLog(log); } catch { continue; }
        if (parsed && parsed.name === 'CooldownStarted') {
          addTicketId(parsed.args.ticketId.toString());
          break;
        }
      }
    } catch { /* non-fatal */ }
    return receipt;
  };

  /** Claim a matured cooldown ticket → ETHR back to the user. */
  A.claimCooldown = async function (ticketId) {
    if (!window.STRC.ui.requireConfigured('sETHR')) return;
    const signer = W().requireSigner();
    if (ticketId == null) throw new Error('No ticket to claim.');
    const sethr = W().contract('sETHR', signer);
    const receipt = await W().txWait(Promise.resolve(await sethr.claim(ticketId, me())), 'Claim sETHR');
    forgetTicketId(ticketId);
    return receipt;
  };

  /* ---- ETHX (junior tranche) ------------------------------------------- */

  /** Zap: ETH -> buy ETHX on UniV3 -> stake, one tx (ETHXZapper). */
  A.zapStakeEthx = async function (ethAmount, slippageBps) {
    if (!window.STRC.ui.requireConfigured('ETHXZapper')) return;
    const signer = W().requireSigner();
    const eth = parseUnits(ethAmount, 18);
    if (eth <= 0n) throw new Error('Enter a positive ETH amount.');

    const minOut = await A.quoteZapMinOut(eth, slippageBps); // throws if no quote
    const zapper = W().contract('ETHXZapper', signer);
    const tx = await zapper.buyAndStakeETH(minOut, me(), { value: eth });
    return await W().txWait(Promise.resolve(tx), 'Zap + stake ETHX');
  };

  /** Quote ETHX out for `ethIn` WETH via UniV3 QuoterV2, minus slippage. */
  A.quoteZapMinOut = async function (ethIn, slippageBps) {
    const cfg = C().contracts;
    if (!cfg.Quoter || !cfg.WETH || !cfg.ETHX) {
      throw new Error('Quote unavailable — router not configured.');
    }
    const quoter = W().contract('Quoter'); // read provider
    const params = {
      tokenIn: cfg.WETH,
      tokenOut: cfg.ETHX,
      amountIn: ethIn,
      fee: C().defaults.poolFee,
      sqrtPriceLimitX96: 0n,
    };
    // quoteExactInputSingle is state-mutating in the ABI; use staticCall.
    const res = await quoter.quoteExactInputSingle.staticCall(params);
    const amountOut = Array.isArray(res) ? res[0] : res.amountOut;
    return applySlippage(amountOut, slippageBps);
  };

  /** Stake already-held ETHX. */
  A.stakeEthx = async function (ethxAmount) {
    if (!window.STRC.ui.requireConfigured('ETHXStaking')) return;
    if (!window.STRC.ui.requireConfigured('ETHX'))        return;
    const signer = W().requireSigner();
    const amt = parseUnits(ethxAmount, 18);
    if (amt <= 0n) throw new Error('Enter a positive ETHX amount.');
    await W().ensureAllowance(C().contracts.ETHX, me(), C().contracts.ETHXStaking, amt);
    const staking = W().contract('ETHXStaking', signer);
    const tx = await staking.stake(amt);
    return await W().txWait(Promise.resolve(tx), 'Stake ETHX');
  };

  A.unstakeEthx = async function (ethxAmount) {
    if (!window.STRC.ui.requireConfigured('ETHXStaking')) return;
    const signer = W().requireSigner();
    const amt = parseUnits(ethxAmount, 18);
    if (amt <= 0n) throw new Error('Enter a positive ETHX amount.');
    const staking = W().contract('ETHXStaking', signer);
    const tx = await staking.unstake(amt);
    return await W().txWait(Promise.resolve(tx), 'Unstake ETHX');
  };

  A.claimRewards = async function () {
    if (!window.STRC.ui.requireConfigured('ETHXStaking')) return;
    const signer = W().requireSigner();
    const staking = W().contract('ETHXStaking', signer);
    const tx = await staking.claim();
    return await W().txWait(Promise.resolve(tx), 'Claim rewards');
  };

  A.exitStaking = async function () {
    if (!window.STRC.ui.requireConfigured('ETHXStaking')) return;
    const signer = W().requireSigner();
    const staking = W().contract('ETHXStaking', signer);
    const tx = await staking.exit();
    return await W().txWait(Promise.resolve(tx), 'Exit (unstake + claim)');
  };

  /* ---- FeeSplitter (permissionless) ------------------------------------ */

  A.distributeFees = async function () {
    if (!window.STRC.ui.requireConfigured('FeeSplitter')) return;
    const signer = W().requireSigner();
    const fs = W().contract('FeeSplitter', signer);
    const tx = await fs.distribute();
    return await W().txWait(Promise.resolve(tx), 'Distribute fees');
  };

  // Expose ticket helpers for the withdraw page / state layer.
  A.getTicketIds   = getTicketIds;
  A.forgetTicketId = forgetTicketId;

  window.STRC = window.STRC || {};
  window.STRC.actions = A;
})();
