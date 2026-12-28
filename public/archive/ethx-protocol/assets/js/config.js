/* ============================================================
 * ETHX Protocol — Frontend configuration
 *
 * Everything that changes between dev / testnet / mainnet
 * lives here. After a deploy, paste the `webStaticConfig` block
 * produced by `node script/gen-frontend-addresses.js mainnet`
 * into CONTRACTS.mainnet below and the whole frontend re-points
 * with no code changes.
 *
 * Required after deploy:
 *   1. ACTIVE = 'mainnet'
 *   2. Fill CONTRACTS.mainnet with the deployed addresses
 *   3. (Optional) fill META socials / audit links
 * ========================================================= */

(function () {
  /* Active environment. */
  const ACTIVE = 'mainnet'; // 'mainnet' | 'sepolia' | 'local'

  const RPC = {
    mainnet:  'https://ethereum-rpc.publicnode.com',
    sepolia:  'https://ethereum-sepolia-rpc.publicnode.com',
    local:    'http://127.0.0.1:8545',
  };

  const CHAIN = {
    mainnet:  { id: 1,        name: 'Ethereum',  scan: 'https://etherscan.io',         native: 'ETH' },
    sepolia:  { id: 11155111, name: 'Sepolia',   scan: 'https://sepolia.etherscan.io', native: 'ETH' },
    local:    { id: 31337,    name: 'Hardhat',   scan: '',                             native: 'ETH' },
  };

  /* Empty addresses are placeholders — fill after deploy. The frontend
   * tolerates empty strings and shows "—" + disables write actions.
   * WETH and Quoter are canonical Uniswap/network addresses (not deployed
   * by us) and are pre-filled. */
  const CONTRACTS = {
    mainnet: {
      ETHR:             '',
      sETHR:            '',
      ETHX:             '',
      Issuer:           '',
      ETHXStaking:      '',
      ETHXZapper:       '',
      Treasury:         '',
      NAVOracle:        '',
      LiquidityManager: '',
      FeeSplitter:      '',
      StrategicReserve: '',
      WETH:             '0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2',
      Quoter:           '0x61fFE014bA17989E743c5F6cB21bF9697530B21e', // UniV3 QuoterV2
    },
    sepolia: {
      ETHR:             '',
      sETHR:            '',
      ETHX:             '',
      Issuer:           '',
      ETHXStaking:      '',
      ETHXZapper:       '',
      Treasury:         '',
      NAVOracle:        '',
      LiquidityManager: '',
      FeeSplitter:      '',
      StrategicReserve: '',
      WETH:             '0xfFf9976782d46CC05630D1f6eBAb18b2324d6B14',
      Quoter:           '0xEd1f6473345F45b75F8179591dd5bA1888cf2FBB',
    },
    local: {
      ETHR:'', sETHR:'', ETHX:'', Issuer:'', ETHXStaking:'', ETHXZapper:'',
      Treasury:'', NAVOracle:'', LiquidityManager:'', FeeSplitter:'',
      StrategicReserve:'', WETH:'', Quoter:'',
    },
  };

  /* Off-chain UI metadata. */
  const META = {
    protocolName:   'ETHX Protocol',
    seniorName:     'ETHR',
    seniorVault:    'sETHR',
    juniorName:     'ETHX',
    // ETHR is par-TARGETING at 1 USD (priced via Chainlink ETH/USD in the
    // Treasury/NAVOracle). It is NOT ETH-denominated and NOT guaranteed —
    // redemption value floats below $1 when the treasury is underwater.
    parLabel:       '1 ETHR ≈ $1 (USD par-targeting, not guaranteed)',
    docsRepo:       'https://github.com/BuildsVI/ethx-protocol',
    auditReports:   [
    ],
    multisig: {
      // Deployer-owns-all model (no Safe). Filled from ETHX.governor() live.
      governor: '',
    },
    socials: {
      x:        'https://x.com/',
      discord:  '',
      telegram: '',
      github:   'https://github.com/BuildsVI/ethx-protocol',
      mirror:   '',
    },
  };

  /* Polling cadence (ms) for transparency widgets. */
  const POLL = {
    stats:        15000,
    actionState:   8000,
  };

  /* Swap / slippage defaults. */
  const DEFAULTS = {
    slippageBps:   100,   // 1.00% default (thin launch liquidity)
    deadlineSec:   600,   // 10 min
    minNotice:     '0.0001',
    poolFee:       10000, // ETHX/WETH Uniswap V3 fee tier (1%) — for quotes/zaps
  };

  /* Public API */
  window.STRC_CONFIG = {
    network:   ACTIVE,
    chain:     CHAIN[ACTIVE],
    rpc:       RPC[ACTIVE],
    contracts: CONTRACTS[ACTIVE],
    meta:      META,
    poll:      POLL,
    defaults:  DEFAULTS,
    isMainnet: () => ACTIVE === 'mainnet',
    isReady:   () => Boolean(
      CONTRACTS[ACTIVE].ETHR &&
      CONTRACTS[ACTIVE].sETHR &&
      CONTRACTS[ACTIVE].ETHX
    ),
    explorer:  (kind, value) => {
      const base = CHAIN[ACTIVE].scan;
      if (!base) return '';
      const path = kind === 'tx' ? 'tx' : kind === 'block' ? 'block' : 'address';
      return `${base}/${path}/${value}`;
    },
  };
})();
