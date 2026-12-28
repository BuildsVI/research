/* ============================================================
 * ETHX Protocol — Frontend ABIs (human-readable fragments)
 *
 * These MATCH the shipped contracts in src/. They are the exact
 * surface the UI touches. Regenerate/extend from the Hardhat
 * artifacts (the .abi field in each compiled contract JSON) if a
 * contract surface changes.
 *
 * Retail user paths:
 *   - ETH -> ETHR -> sETHR         : Issuer (depositETH / mintETHRfromETH)
 *   - ETHR -> sETHR (already held) : sETHR.deposit (ERC4626)
 *   - sETHR withdraw               : sETHR.cooldown -> (wait) -> sETHR.claim
 *   - ETH -> ETHX -> stake         : ETHXZapper.buyAndStakeETH
 *   - stake / unstake / claim      : ETHXStaking
 *   - swap quote                   : Uniswap V3 QuoterV2 (staticCall)
 * ========================================================= */

(function () {
  const ERC20 = [
    'function name() view returns (string)',
    'function symbol() view returns (string)',
    'function decimals() view returns (uint8)',
    'function totalSupply() view returns (uint256)',
    'function balanceOf(address) view returns (uint256)',
    'function allowance(address owner, address spender) view returns (uint256)',
    'function approve(address spender, uint256 amount) returns (bool)',
    'function transfer(address to, uint256 amount) returns (bool)',
    'event Transfer(address indexed from, address indexed to, uint256 value)',
    'event Approval(address indexed owner, address indexed spender, uint256 value)',
  ];

  /* ETHR — senior par-stable ($1 target). Primary mint is whitelist-gated
     (arbs); retail uses the Issuer. redeem() is open. */
  const ETHR = [
    ...ERC20,
    'function redemptionValue() view returns (uint256)',
    'function quoteMint(uint256 wethIn) view returns (uint256)',
    'function quoteRedeem(uint256 ethrIn) view returns (uint256)',
    'function mintFeeBps() view returns (uint16)',
    'function redeemFeeBps() view returns (uint16)',
    'function mintCap() view returns (uint256)',
    'function isWhitelisted(address) view returns (bool)',
    'function isDenylisted(address) view returns (bool)',
    'function mint(uint256 wethIn, uint256 minEthrOut, address receiver) returns (uint256 ethrOut)',
    'function redeem(uint256 ethrIn, uint256 minWethOut, address receiver) returns (uint256 wethOut)',
    'event Minted(address indexed receiver, uint256 wethIn, uint256 ethrOut, uint256 feeWeth)',
    'event Redeemed(address indexed receiver, uint256 ethrIn, uint256 wethOut, uint256 feeWeth)',
  ];

  /* Issuer — retail wrapper (ETH/WETH -> ETHR -> sETHR atomically). */
  const ISSUER = [
    'function depositWETH(uint256 wethIn, address receiver, uint256 minSharesOut) returns (uint256 sharesOut)',
    'function depositETH(address receiver, uint256 minSharesOut) payable returns (uint256 sharesOut)',
    'function mintETHR(uint256 wethIn, address receiver, uint256 minEthrOut) returns (uint256 ethrOut)',
    'function mintETHRfromETH(address receiver, uint256 minEthrOut) payable returns (uint256 ethrOut)',
    'function cooldownSETHR(uint256 shares) returns (uint256 ticketId)',
    'function redeemETHR(uint256 ethrIn, address receiver, uint256 minWethOut, bool asETH) returns (uint256 wethOut)',
    'function quoteDeposit(uint256 wethIn) view returns (uint256 ethrOut, uint256 sharesOut)',
    'function quoteRedeem(uint256 shares) view returns (uint256 ethrOut, uint256 wethOut)',
    'function paused() view returns (bool)',
    'event ZapDeposited(address indexed user, address indexed receiver, uint256 wethIn, uint256 ethrMinted, uint256 sharesOut)',
    'event Minted(address indexed user, address indexed receiver, uint256 wethIn, uint256 ethrOut)',
    'event Redeemed(address indexed user, address indexed receiver, uint256 ethrIn, uint256 wethOut, bool unwrapped)',
  ];

  /* sETHR — ERC-4626 vault with cooldown tickets + linear yield vesting. */
  const SETHR = [
    ...ERC20,
    'function asset() view returns (address)',
    'function totalAssets() view returns (uint256)',
    'function convertToShares(uint256 assets) view returns (uint256)',
    'function convertToAssets(uint256 shares) view returns (uint256)',
    'function previewDeposit(uint256 assets) view returns (uint256)',
    'function previewMint(uint256 shares) view returns (uint256)',
    'function previewWithdraw(uint256 assets) view returns (uint256)',
    'function previewRedeem(uint256 shares) view returns (uint256)',
    'function maxRedeem(address) view returns (uint256)',
    'function deposit(uint256 assets, address receiver) returns (uint256 shares)',
    'function mint(uint256 shares, address receiver) returns (uint256 assets)',
    'function cooldown(uint256 shares) returns (uint256 ticketId)',
    'function claim(uint256 ticketId, address receiver) returns (uint256 assets)',
    'function ticket(uint256 ticketId) view returns (tuple(address owner, uint128 assets, uint64 readyAt, bool claimed))',
    'function cooldownPeriod() view returns (uint64)',
    'function vestingPeriod() view returns (uint64)',
    'function nextTicketId() view returns (uint256)',
    'event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares)',
    'event CooldownStarted(address indexed user, uint256 indexed ticketId, uint256 shares, uint256 assets, uint64 readyAt)',
    'event Claimed(address indexed user, uint256 indexed ticketId, uint256 assets, address receiver)',
  ];

  /* ETHX — junior equity + protocol registry hub (plain ERC20Votes). */
  const ETHX = [
    ...ERC20,
    'function governor() view returns (address)',
    'function guardian() view returns (address)',
  ];

  /* ETHXStaking — Synthetix-style; receipt sETHX; rewards in WETH. */
  const ETHX_STAKING = [
    'function stake(uint256 amount)',
    'function stakeFor(address receiver, uint256 amount)',
    'function unstake(uint256 amount)',
    'function claim() returns (uint256 reward)',
    'function exit()',
    'function earned(address account) view returns (uint256)',
    'function rewardPerToken() view returns (uint256)',
    'function getRewardForDuration() view returns (uint256)',
    'function lastTimeRewardApplicable() view returns (uint256)',
    'function rewardRate() view returns (uint256)',
    'function rewardsDuration() view returns (uint256)',
    'function periodFinish() view returns (uint256)',
    'function stakingToken() view returns (address)',
    'function rewardToken() view returns (address)',
    'function balanceOf(address) view returns (uint256)',
    'function totalSupply() view returns (uint256)',
    'event Staked(address indexed user, uint256 amount)',
    'event Unstaked(address indexed user, uint256 amount)',
    'event RewardPaid(address indexed user, uint256 amount)',
    'event RewardAdded(uint256 amount, uint256 newPeriodFinish)',
  ];

  /* ETHXZapper — ETH/WETH -> buy ETHX on UniV3 -> stake, atomic. */
  const ETHX_ZAPPER = [
    'function buyAndStakeWETH(uint256 wethIn, uint256 minEthxOut, address receiver) returns (uint256 ethxOut)',
    'function buyAndStakeETH(uint256 minEthxOut, address receiver) payable returns (uint256 ethxOut)',
    'function paused() view returns (bool)',
    'event Zapped(address indexed user, uint256 wethIn, uint256 ethxOut)',
  ];

  /* Treasury — NAV / RV accounting (read-only views for the UI). */
  const TREASURY = [
    'function totalCollateralValue() view returns (uint256)',
    'function wethPerUSD() view returns (uint256)',
    'function totalSeniorLiabilities() view returns (uint256)',
    'function juniorNAV() view returns (uint256)',
    'function redemptionValue() view returns (uint256)',
  ];

  /* NAVOracle — prices + NAV / premium / peg deviation. */
  const NAV_ORACLE = [
    'function ethUsd() view returns (uint256)',
    'function ethxUsd() view returns (uint256)',
    'function ethrUsd() view returns (uint256)',
    'function ethxNAV() view returns (uint256)',
    'function ethxPremiumBps() view returns (int256)',
    'function ethrPegDeviationBps() view returns (int256)',
  ];

  /* LiquidityManager — UniV3 position custodian (read + collectFees). */
  const LIQUIDITY_MANAGER = [
    'function collectFees() returns (uint256 amount0, uint256 amount1)',
    'function feeReceiver() view returns (address)',
    'function lockedUntil() view returns (uint64)',
    'function mustLockBy() view returns (uint64)',
    'function recoveryReceiver() view returns (address)',
    'function tokenId() view returns (uint256)',
    'function token0() view returns (address)',
    'function token1() view returns (address)',
    'function fee() view returns (uint24)',
    'function guardian() view returns (address)',
    'function owner() view returns (address)',
    'event Seeded(uint256 indexed tokenId, uint128 liquidity, uint256 amount0, uint256 amount1)',
    'event FeesCollected(address indexed receiver, uint256 amount0, uint256 amount1)',
    'event Locked(uint64 untilTimestamp)',
  ];

  /* StrategicReserve — immutable governor-timelocked reserve. */
  const STRATEGIC_RESERVE = [
    'function governor() view returns (address)',
    'function EXECUTION_DELAY() view returns (uint64)',
    'function EXECUTION_GRACE() view returns (uint64)',
    'function MAX_PER_ACTION_BPS() view returns (uint16)',
    'function nextProposalId() view returns (uint256)',
    'function proposals(uint256) view returns (address asset, address recipient, uint256 amount, uint64 queuedAt, uint8 status, string memo)',
    'function proposalState(uint256 id) view returns (uint8 status, uint64 queuedAt, uint64 executableAt, uint64 expiresAt, uint256 amount, address recipient, address asset, string memo)',
    'function currentCap(address asset) view returns (uint256)',
    'event ProposalQueued(uint256 indexed id, address indexed asset, address indexed recipient, uint256 amount, uint64 executableAt, string memo)',
    'event ProposalExecuted(uint256 indexed id, address indexed asset, address indexed recipient, uint256 amount)',
    'event ProposalCancelled(uint256 indexed id, address indexed canceller)',
    'event Received(address indexed asset, address indexed from, uint256 amount)',
  ];

  /* FeeSplitter — immutable 3-leg router (staking / ops / reserve). */
  const FEE_SPLITTER = [
    'function feeAsset() view returns (address)',
    'function secondaryAsset() view returns (address)',
    'function stakingDest() view returns (address)',
    'function opsDest() view returns (address)',
    'function reserveDest() view returns (address)',
    'function stakingBps() view returns (uint16)',
    'function opsBps() view returns (uint16)',
    'function minDistribute() view returns (uint256)',
    'function distribute() returns (uint256 toStaking, uint256 toOps, uint256 toReserve)',
    'function forwardSecondaryAsset() returns (uint256 amount)',
    'function previewDistribute() view returns (uint256 currentBalance, uint256 wouldGoToStaking, uint256 wouldGoToOps, uint256 wouldGoToReserve, bool callable)',
    'event Distributed(address indexed caller, uint256 totalFeeAsset, uint256 toStaking, uint256 toOps, uint256 toReserve)',
    'event SecondaryForwarded(address indexed caller, uint256 amount)',
  ];

  /* Uniswap V3 QuoterV2 — quoteExactInputSingle is state-mutating; call via
     `.staticCall(...)`. Used to size minEthxOut for the zap. */
  const UNIV3_QUOTER = [
    'function quoteExactInputSingle((address tokenIn, address tokenOut, uint256 amountIn, uint24 fee, uint160 sqrtPriceLimitX96)) returns (uint256 amountOut, uint160 sqrtPriceX96After, uint32 initializedTicksCrossed, uint256 gasEstimate)',
  ];

  window.STRC_ABI = {
    ERC20,
    ETHR,
    ISSUER,
    SETHR,
    ETHX,
    ETHX_STAKING,
    ETHX_ZAPPER,
    TREASURY,
    NAV_ORACLE,
    LIQUIDITY_MANAGER,
    STRATEGIC_RESERVE,
    FEE_SPLITTER,
    UNIV3_QUOTER,
  };
})();
