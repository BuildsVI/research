/* ============================================================
 * ETHX Protocol — Read-only state polling
 *
 * Centralised view over the protocol, matched to the shipped
 * contract reads. Pages subscribe to snapshots and re-render.
 *
 * Public surface:
 *   STRC.state.subscribe(fn)  -> unsubscribe fn
 *   STRC.state.startStats()   -> poll protocol stats
 *   STRC.state.startUser()    -> poll user balances/positions
 *   STRC.state.stop()         -> stop polling
 *   STRC.state.snapshot()     -> current cached snapshot
 *   STRC.state.refreshNow()   -> force immediate poll
 * ========================================================= */

(function () {
  const subs = new Set();
  let _timer = null;
  let _stopped = true;
  let _mode = 'stats';
  let _snap = freshSnapshot();

  function freshSnapshot() {
    return {
      protocol: {
        ethrSupply:       null,
        ethUsd:           null,  // USD per ETH (1e18)
        rvUsd:            null,  // ETHR redemption value in USD (1e18)
        sethrTotalAssets: null,
        sethrTotalSupply: null,
        ethxSupply:       null,
        ethxNavUsd:       null,  // ETHX NAV in USD (1e18)
        stakedTotal:      null,
        rewardRate:       null,
        rewardsDuration:  null,
        periodFinish:     null,
        feeAssetBal:      null,  // WETH pending in FeeSplitter
        reserveProposals: null,  // nextProposalId
        tcvWeth:          null,
        seniorLiabWeth:   null,
      },
      user: {
        ethBalance:    null,
        ethrBalance:   null,
        sethrBalance:  null,
        ethxBalance:   null,
        stakedBalance: null,
        earnedReward:  null,
        tickets:       [],       // [{ id, assets, readyAt, claimed }]
      },
      lastUpdated: 0,
      isPolling: false,
      error: null,
    };
  }

  function emit() { subs.forEach((fn) => { try { fn(_snap); } catch { /* ignore */ } }); }

  function subscribe(fn) {
    subs.add(fn);
    try { fn(_snap); } catch {}
    return () => subs.delete(fn);
  }
  function snapshot() { return _snap; }

  async function pollOnce() {
    const C = window.STRC_CONFIG;
    if (!C.isReady()) {
      _snap.error = 'Contracts not configured for this network.';
      _snap.lastUpdated = Date.now();
      emit();
      return;
    }
    _snap.isPolling = true;
    emit();
    try {
      Object.assign(_snap.protocol, await readProtocol());
      if (_mode === 'user' && window.STRC.web3.account()) {
        Object.assign(_snap.user, await readUser(window.STRC.web3.account()));
      }
      _snap.error = null;
    } catch (e) {
      _snap.error = (e && (e.shortMessage || e.message)) || 'Read failed';
    } finally {
      _snap.isPolling = false;
      _snap.lastUpdated = Date.now();
      emit();
    }
  }

  function ctr(name) {
    const addr = window.STRC_CONFIG.contracts[name];
    if (!addr) return null;
    try { return window.STRC.web3.contract(name); } catch { return null; }
  }

  async function readProtocol() {
    const out = {};
    const provider = window.STRC.web3.publicProvider();
    const C = window.STRC_CONFIG.contracts;
    const A = window.STRC_ABI;

    const ethr  = new ethers.Contract(C.ETHR,  A.ETHR,  provider);
    const sethr = new ethers.Contract(C.sETHR, A.SETHR, provider);
    const ethx  = new ethers.Contract(C.ETHX,  A.ERC20, provider);

    const ps = [
      ethr.totalSupply().then(v => out.ethrSupply = v).catch(()=>{}),
      ethr.redemptionValue().then(v => out.rvUsd = v).catch(()=>{}),
      sethr.totalAssets().then(v => out.sethrTotalAssets = v).catch(()=>{}),
      sethr.totalSupply().then(v => out.sethrTotalSupply = v).catch(()=>{}),
      ethx.totalSupply().then(v => out.ethxSupply = v).catch(()=>{}),
    ];

    const nav = ctr('NAVOracle');
    if (nav) {
      ps.push(nav.ethUsd().then(v => out.ethUsd = v).catch(()=>{}));
      ps.push(nav.ethxNAV().then(v => out.ethxNavUsd = v).catch(()=>{}));
    }

    const treasury = ctr('Treasury');
    if (treasury) {
      ps.push(treasury.totalCollateralValue().then(v => out.tcvWeth = v).catch(()=>{}));
      ps.push(treasury.totalSeniorLiabilities().then(v => out.seniorLiabWeth = v).catch(()=>{}));
    }

    if (C.ETHXStaking) {
      const staking = new ethers.Contract(C.ETHXStaking, A.ETHX_STAKING, provider);
      ps.push(
        staking.totalSupply().then(v => out.stakedTotal = v).catch(()=>{}),
        staking.rewardRate().then(v => out.rewardRate = v).catch(()=>{}),
        staking.rewardsDuration().then(v => out.rewardsDuration = v).catch(()=>{}),
        staking.periodFinish().then(v => out.periodFinish = v).catch(()=>{}),
      );
    }

    if (C.FeeSplitter && C.WETH) {
      const weth = new ethers.Contract(C.WETH, A.ERC20, provider);
      ps.push(weth.balanceOf(C.FeeSplitter).then(v => out.feeAssetBal = v).catch(()=>{}));
    }

    if (C.StrategicReserve) {
      const res = new ethers.Contract(C.StrategicReserve, A.STRATEGIC_RESERVE, provider);
      ps.push(res.nextProposalId().then(v => out.reserveProposals = v).catch(()=>{}));
    }

    await Promise.all(ps);
    return out;
  }

  async function readUser(addr) {
    const out = {};
    const provider = window.STRC.web3.publicProvider();
    const C = window.STRC_CONFIG.contracts;
    const A = window.STRC_ABI;
    const ps = [];

    ps.push(provider.getBalance(addr).then(v => out.ethBalance = v).catch(()=>{}));
    if (C.ETHR)  ps.push(new ethers.Contract(C.ETHR,  A.ERC20, provider).balanceOf(addr).then(v => out.ethrBalance  = v).catch(()=>{}));
    if (C.sETHR) ps.push(new ethers.Contract(C.sETHR, A.ERC20, provider).balanceOf(addr).then(v => out.sethrBalance = v).catch(()=>{}));
    if (C.ETHX)  ps.push(new ethers.Contract(C.ETHX,  A.ERC20, provider).balanceOf(addr).then(v => out.ethxBalance  = v).catch(()=>{}));

    if (C.ETHXStaking) {
      const staking = new ethers.Contract(C.ETHXStaking, A.ETHX_STAKING, provider);
      ps.push(staking.balanceOf(addr).then(v => out.stakedBalance = v).catch(()=>{}));
      ps.push(staking.earned(addr).then(v => out.earnedReward = v).catch(()=>{}));
    }

    // Cooldown tickets — ids tracked locally at cooldown time.
    if (C.sETHR && window.STRC.actions?.getTicketIds) {
      const sethr = new ethers.Contract(C.sETHR, A.SETHR, provider);
      const ids = window.STRC.actions.getTicketIds();
      const tickets = [];
      await Promise.all(ids.map(id =>
        sethr.ticket(id).then(t => {
          // Only surface tickets that belong to this user and aren't claimed.
          if (t.owner && t.owner.toLowerCase() === addr.toLowerCase() && !t.claimed) {
            tickets.push({ id, assets: t.assets, readyAt: Number(t.readyAt), claimed: t.claimed });
          } else if (t.claimed) {
            window.STRC.actions.forgetTicketId(id); // prune spent tickets
          }
        }).catch(()=>{})
      ));
      tickets.sort((a, b) => a.readyAt - b.readyAt);
      out.tickets = tickets;
    }

    await Promise.all(ps);
    return out;
  }

  function startStats() { _mode = 'stats'; start(); }
  function startUser()  { _mode = 'user';  start(); }

  function start() {
    if (!_stopped) return;
    _stopped = false;
    pollOnce();
    _timer = setInterval(pollOnce, window.STRC_CONFIG.poll.stats);
  }
  function stop() { _stopped = true; if (_timer) { clearInterval(_timer); _timer = null; } }
  function refreshNow() { return pollOnce(); }

  if (window.STRC?.web3) {
    window.STRC.web3.onAccount(() => { if (!_stopped) pollOnce(); });
  }

  window.STRC = window.STRC || {};
  window.STRC.state = { subscribe, snapshot, startStats, startUser, stop, refreshNow };
})();
