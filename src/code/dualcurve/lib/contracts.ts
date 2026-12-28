// DualCurve — contract addresses + ABIs used by the frontend.
//
// Addresses are loaded from NEXT_PUBLIC_* env vars and fall back to an empty
// string when missing so the app does not crash before .env.local is filled.
// Components must read `isConfigured` and render an empty / banner state when
// addresses are not configured.

type Hex = `0x${string}`;

const zero = "" as Hex;

const env = (k: string): Hex => (process.env[k] as Hex | undefined) ?? zero;

export const ADDRESSES = {
  token:     env("NEXT_PUBLIC_TOKEN_ADDRESS"),
  ranking:   env("NEXT_PUBLIC_RANKING_ADDRESS"),
  snapSmall: env("NEXT_PUBLIC_SNAP_SMALL_ADDRESS"),
  snapLarge: env("NEXT_PUBLIC_SNAP_LARGE_ADDRESS"),
  small:     env("NEXT_PUBLIC_SMALL_ADDRESS"),
  large:     env("NEXT_PUBLIC_LARGE_ADDRESS"),
  router:    env("NEXT_PUBLIC_ROUTER_ADDRESS"),
  hook:      env("NEXT_PUBLIC_HOOK_ADDRESS"),
  // alias kept for backwards-compat with earlier scaffold
  feeRouter: env("NEXT_PUBLIC_ROUTER_ADDRESS"),
} as const;

export const isConfigured = (a: string): boolean =>
  a.length === 42 && a.startsWith("0x");

export const anyConfigured = (): boolean =>
  Object.values(ADDRESSES).some((a) => isConfigured(a));

// Threshold constants used by the contracts. These mirror the on-chain values
// referenced in the protocol spec so the UI can show progress without an extra
// chain read.
export const SMALL_THRESHOLD_WEI = 10_000_000_000_000_000_000n;   // 10 BNB
export const LARGE_THRESHOLD_WEI = 950_000_000_000_000_000_000n;  // 950 BNB
export const SMALL_TOP_N = 100n;
export const LARGE_TOP_N = 20n;
export const SMALL_LOOKBACK_BLOCKS = 10n;
export const LARGE_LOOKBACK_BLOCKS = 100n;
export const CLAIM_WINDOW_DAYS = 30n;
export const HOOK_FEE_BPS = 500n; // 5 % per swap leg (buy + sell)
export const DEFAULT_SPLIT_SMALL_BPS = 7_500n; // 75 % SmallCurve

// Build a Uniswap interface URL for buying DCRV with BNB on BNB Chain.
export function uniswapBuyUrl(amountEth?: string): string {
  const token: string = ADDRESSES.token;
  const baseUrl = "https://app.uniswap.org/swap";
  const params = new URLSearchParams({
    chain: "bnb",
    inputCurrency: "BNB",
    outputCurrency: isConfigured(token) ? token : "0x0",
  });
  if (amountEth && amountEth.length > 0) params.set("exactAmount", amountEth);
  params.set("exactField", "input");
  return `${baseUrl}?${params.toString()}`;
}

// ── ABIs ────────────────────────────────────────────────────────────────────

export const TOKEN_ABI = [
  { name: "name",        type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "string" }] },
  { name: "symbol",      type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "string" }] },
  { name: "decimals",    type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint8"  }] },
  { name: "totalSupply", type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "balanceOf",   type: "function", stateMutability: "view",
    inputs: [{ name: "a", type: "address" }], outputs: [{ type: "uint256" }] },
] as const;

export const RANKING_ABI = [
  { name: "getRankingSize",     type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "getTopN",            type: "function", stateMutability: "view",
    inputs: [{ name: "n", type: "uint256" }], outputs: [{ type: "address[]" }] },
  { name: "getEligibleHolders", type: "function", stateMutability: "view",
    inputs: [], outputs: [{ type: "address[]" }] },
] as const;

export const SMALL_ABI = [
  { name: "accumulated",           type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "lockedForDistribution", type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "totalReclaimable",      type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "distributionPending",   type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "bool"    }] },
  { name: "totalDistributed",      type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "requestBlock",          type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "reclaimable",           type: "function", stateMutability: "view",
    inputs: [{ name: "holder", type: "address" }], outputs: [{ type: "uint256" }] },
  { name: "requestDistribution",   type: "function", stateMutability: "nonpayable", inputs: [], outputs: [] },
  { name: "executeDistribution",   type: "function", stateMutability: "nonpayable", inputs: [], outputs: [] },
  { name: "claimReclaimable",      type: "function", stateMutability: "nonpayable", inputs: [], outputs: [] },
  // events (for activity feed — optional reads)
  { name: "DistributionExecuted",  type: "event", inputs: [
    { name: "totalAmount", type: "uint256", indexed: false },
    { name: "recipients",  type: "uint256", indexed: false },
  ] },
] as const;

export const LARGE_ABI = [
  { name: "accumulated",           type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "lockedForDistribution", type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "totalLockedInRounds",   type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "distributionPending",   type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "bool"    }] },
  { name: "roundsCount",           type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "requestBlock",          type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  {
    name: "rounds", type: "function", stateMutability: "view",
    inputs: [{ name: "id", type: "uint256" }],
    outputs: [
      { name: "merkleRoot",   type: "bytes32" },
      { name: "totalAmount",  type: "uint256" },
      { name: "deadline",     type: "uint256" },
      { name: "totalClaimed", type: "uint256" },
      { name: "swept",        type: "bool" },
    ],
  },
  { name: "claimed", type: "function", stateMutability: "view",
    inputs: [
      { name: "roundId", type: "uint256" },
      { name: "holder",  type: "address" },
    ],
    outputs: [{ type: "bool" }] },
  {
    name: "claim", type: "function", stateMutability: "nonpayable",
    inputs: [
      { name: "roundId", type: "uint256" },
      { name: "amount",  type: "uint256" },
      { name: "proof",   type: "bytes32[]" },
    ],
    outputs: [],
  },
  { name: "requestDistribution", type: "function", stateMutability: "nonpayable", inputs: [], outputs: [] },
  { name: "executeDistribution", type: "function", stateMutability: "nonpayable", inputs: [], outputs: [] },
  { name: "sweepExpired",        type: "function", stateMutability: "nonpayable",
    inputs: [{ name: "roundId", type: "uint256" }], outputs: [] },
] as const;

export const FEE_ROUTER_ABI = [
  { name: "smallCurveBps", type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "largeCurveBps", type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { name: "totalRouted",   type: "function", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
] as const;
