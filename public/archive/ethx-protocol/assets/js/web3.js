/* ============================================================
 * STRC on-chain — Web3 layer
 *
 * Provider / signer / contract factories. Uses ethers v6 via
 * CDN (loaded in each HTML page).
 *
 * Public surface:
 *   STRC.web3.publicProvider()          -> read-only JsonRpcProvider
 *   STRC.web3.connect()                 -> connect injected wallet
 *   STRC.web3.disconnect()              -> clear cached session
 *   STRC.web3.account()                 -> current address or null
 *   STRC.web3.signer()                  -> ethers.Signer or null
 *   STRC.web3.requireSigner()           -> Signer or throws
 *   STRC.web3.contract(name, [signer])  -> ethers.Contract
 *   STRC.web3.onAccount(fn) / offAccount(fn)
 *   STRC.web3.txWait(txPromise, label)  -> pending toast + confirm
 * ========================================================= */

(function () {
  const STORAGE_KEY = 'strc.connected';

  // Lazy state
  let _readProvider = null;
  let _browserProvider = null;
  let _signer = null;
  let _account = null;
  let _chainId = null;

  const subscribers = new Set();

  function emit(account) {
    subscribers.forEach((fn) => { try { fn(account); } catch (e) { /* ignore */ } });
  }

  function publicProvider() {
    if (!_readProvider) {
      _readProvider = new ethers.JsonRpcProvider(window.STRC_CONFIG.rpc, window.STRC_CONFIG.chain.id);
    }
    return _readProvider;
  }

  function hasInjectedWallet() { return Boolean(window.ethereum); }

  async function connect() {
    if (!hasInjectedWallet()) {
      throw new Error('No wallet detected. Install MetaMask or Rabby and reload.');
    }
    _browserProvider = new ethers.BrowserProvider(window.ethereum, 'any');
    const accounts = await _browserProvider.send('eth_requestAccounts', []);
    if (!accounts || !accounts.length) throw new Error('No accounts authorised.');
    _account = ethers.getAddress(accounts[0]);
    _signer = await _browserProvider.getSigner();

    const net = await _browserProvider.getNetwork();
    _chainId = Number(net.chainId);

    // If user is on the wrong chain, attempt switch.
    const target = window.STRC_CONFIG.chain.id;
    if (_chainId !== target) {
      try {
        await window.ethereum.request({
          method: 'wallet_switchEthereumChain',
          params: [{ chainId: '0x' + target.toString(16) }],
        });
        _chainId = target;
      } catch (e) {
        // user rejected. Surface the mismatch instead of crashing.
        STRC.ui?.toast?.({
          kind: 'warn',
          title: 'Wrong network',
          body: `Switch to ${window.STRC_CONFIG.chain.name} (chainId ${target}) to interact.`
        });
      }
    }

    localStorage.setItem(STORAGE_KEY, '1');
    bindWalletEvents();
    emit(_account);
    return _account;
  }

  function disconnect() {
    _signer = null;
    _account = null;
    _browserProvider = null;
    _chainId = null;
    localStorage.removeItem(STORAGE_KEY);
    emit(null);
  }

  function bindWalletEvents() {
    if (!window.ethereum || window.ethereum._strcBound) return;
    window.ethereum.on?.('accountsChanged', (accts) => {
      if (!accts || !accts.length) { disconnect(); return; }
      _account = ethers.getAddress(accts[0]);
      _browserProvider?.getSigner().then((s) => { _signer = s; emit(_account); });
    });
    window.ethereum.on?.('chainChanged', () => { window.location.reload(); });
    window.ethereum._strcBound = true;
  }

  async function reconnectIfCached() {
    if (!hasInjectedWallet()) return;
    if (localStorage.getItem(STORAGE_KEY) !== '1') return;
    try {
      _browserProvider = new ethers.BrowserProvider(window.ethereum, 'any');
      const accounts = await _browserProvider.send('eth_accounts', []);
      if (!accounts || !accounts.length) return;
      _account = ethers.getAddress(accounts[0]);
      _signer = await _browserProvider.getSigner();
      const net = await _browserProvider.getNetwork();
      _chainId = Number(net.chainId);
      bindWalletEvents();
      emit(_account);
    } catch (e) { /* silent */ }
  }

  function account()  { return _account; }
  function chainId()  { return _chainId; }
  function signer()   { return _signer; }
  function requireSigner() {
    if (!_signer) throw new Error('Connect your wallet first.');
    return _signer;
  }
  function onAccount(fn)  { subscribers.add(fn);    return () => subscribers.delete(fn); }
  function offAccount(fn) { subscribers.delete(fn); }

  /**
   * Build an ethers.Contract for one of the registered protocol contracts.
   * Falls back to the read provider when signer is not supplied.
   */
  function contract(name, signerOrProvider) {
    const addr = window.STRC_CONFIG.contracts[name];
    if (!addr) throw new Error(`Address for ${name} not configured.`);
    const abi  = abiFor(name);
    return new ethers.Contract(addr, abi, signerOrProvider || publicProvider());
  }

  function abiFor(name) {
    const A = window.STRC_ABI;
    switch (name) {
      case 'ETHR':             return A.ETHR;
      case 'sETHR':            return A.SETHR;
      case 'ETHX':             return A.ETHX;
      case 'Issuer':           return A.ISSUER;
      case 'ETHXStaking':      return A.ETHX_STAKING;
      case 'ETHXZapper':       return A.ETHX_ZAPPER;
      case 'LiquidityManager': return A.LIQUIDITY_MANAGER;
      case 'Treasury':         return A.TREASURY;
      case 'NAVOracle':        return A.NAV_ORACLE;
      case 'StrategicReserve': return A.STRATEGIC_RESERVE;
      case 'FeeSplitter':      return A.FEE_SPLITTER;
      case 'Quoter':           return A.UNIV3_QUOTER;
      case 'WETH':             return A.ERC20;
      default:                 return A.ERC20;
    }
  }

  function erc20(addr, signerOrProvider) {
    return new ethers.Contract(addr, window.STRC_ABI.ERC20, signerOrProvider || publicProvider());
  }

  /**
   * Convenience wrapper that:
   *  - sends the tx
   *  - shows a pending toast
   *  - awaits 1 confirmation
   *  - shows success / failure toast
   */
  async function txWait(txPromise, label = 'Transaction') {
    let pending;
    try {
      pending = STRC.ui?.toast?.({ kind: 'info', title: label, body: 'Confirm in wallet…', sticky: true });
      const tx = await txPromise;
      STRC.ui?.toastUpdate?.(pending, {
        kind: 'info',
        title: label,
        body: 'Pending… <span class="dots"></span>',
        link: STRC_CONFIG.explorer('tx', tx.hash),
      });
      const receipt = await tx.wait();
      STRC.ui?.toastUpdate?.(pending, {
        kind: 'success',
        title: `${label} confirmed`,
        body: `Block ${receipt.blockNumber}`,
        link: STRC_CONFIG.explorer('tx', tx.hash),
        sticky: false,
      });
      return receipt;
    } catch (err) {
      const msg = readableError(err);
      STRC.ui?.toastUpdate?.(pending, { kind: 'danger', title: `${label} failed`, body: msg, sticky: false });
      throw err;
    }
  }

  function readableError(e) {
    if (!e) return 'Unknown error';
    if (typeof e === 'string') return e;
    const code = e?.info?.error?.code ?? e?.code;
    if (code === 4001 || e?.code === 'ACTION_REJECTED') return 'Rejected in wallet';
    const reason = e?.shortMessage || e?.reason || e?.info?.error?.message || e?.message;
    return reason || 'Transaction failed';
  }

  /** Approve helper that skips if allowance already sufficient. */
  async function ensureAllowance(tokenAddr, owner, spender, neededAmt) {
    const tk = erc20(tokenAddr, _signer || publicProvider());
    const allowance = await tk.allowance(owner, spender);
    if (allowance >= neededAmt) return null;
    const tx = await tk.approve(spender, ethers.MaxUint256);
    return await txWait(Promise.resolve(tx), 'Approve');
  }

  window.STRC = window.STRC || {};
  window.STRC.web3 = {
    publicProvider,
    connect,
    disconnect,
    reconnectIfCached,
    account,
    chainId,
    signer,
    requireSigner,
    contract,
    erc20,
    onAccount,
    offAccount,
    txWait,
    readableError,
    ensureAllowance,
    hasInjectedWallet,
  };
})();
