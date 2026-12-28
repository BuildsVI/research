"use client";

// ETH ⇄ $FALCON for EVM wallets, in two signatures each way:
//   buy : [EVM] send ETH → SideShift → ALGO lands on the user's xChain account → [EIP-712] swap ALGO→FALCON
//   sell: [EIP-712] swap FALCON→ALGO → [EIP-712] send ALGO → SideShift → ETH lands on the EVM wallet
// Every flow is persisted per EVM address so a closed tab can resume exactly where it stopped.

import algosdk from "algosdk";
import { parseEther } from "viem";
import { getAccount as getEvmAccount, getChainId, sendTransaction, switchChain, waitForTransactionReceipt } from "wagmi/actions";
import { mainnet } from "wagmi/chains";
import { wagmiConfig } from "./wagmi";
import { algod, getAccount } from "./algod";
import { ALGO_FEE_BUFFER, ASSETS, PLATFORM_FEE, TOKEN } from "./config";
import { executeSwap, getQuote, platformFeeFor, router } from "./haystack";
import { toBase } from "./format";

export type ShiftInfo = {
  id: string;
  depositAddress: string;
  depositMemo?: string;
  depositAmount: string;
  settleAmount: string;
  expiresAt: string;
  status?: string;
  depositHash?: string;
  settleHash?: string;
  issue?: string;
};

export type FlowStep =
  | "idle"
  | "creating" // asking SideShift for a fixed quote
  | "deposit" // waiting for the deposit signature / tx
  | "shifting" // SideShift working
  | "swap" // Algorand swap pending (buy: after settle · sell: before deposit)
  | "done"
  | "failed"
  | "refunded";

export type Flow = {
  v: 1;
  dir: "buy" | "sell";
  evm: string;
  algo: string;
  createdAt: number;
  input: string; // buy: ETH amount · sell: FALCON amount
  step: FlowStep;
  shift?: ShiftInfo;
  ethTx?: string;
  algoDepositTx?: string;
  swapTx?: string;
  algoFromSwap?: number; // sell: ALGO received from the FALCON→ALGO swap
  tokensOut?: number; // buy: FALCON received
  error?: string;
};

const key = (evm: string) => `falcon:flow:${evm.toLowerCase()}`;

export function loadFlow(evm: string): Flow | null {
  try {
    const raw = localStorage.getItem(key(evm));
    if (!raw) return null;
    const f = JSON.parse(raw) as Flow;
    return f && f.v === 1 ? f : null;
  } catch {
    return null;
  }
}

export function saveFlow(f: Flow | null, evm?: string) {
  try {
    if (f) localStorage.setItem(key(f.evm), JSON.stringify(f));
    else if (evm) localStorage.removeItem(key(evm));
  } catch {
    /* storage unavailable: flow still works, just can't resume */
  }
}

async function api<T>(path: string, init?: RequestInit): Promise<T> {
  const r = await fetch(path, { ...init, headers: { "content-type": "application/json", ...(init?.headers ?? {}) } });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) {
    const e = (j as { error?: { message?: string; code?: string } }).error;
    throw new Error(e?.message || `Request failed (${r.status})`);
  }
  return j as T;
}

export type Pair = { min: string; max: string; rate: string };
export const fetchPair = (dir: "buy" | "sell", amount?: number) =>
  api<Pair>(`/api/shift/pair?dir=${dir}${amount ? `&amount=${amount}` : ""}`);
export const fetchPermissions = () => api<{ createShift: boolean; configured: boolean }>("/api/shift/permissions");
export const fetchShift = (id: string) => api<ShiftInfo & { status: string }>(`/api/shift/${id}`);

export function createShift(dir: "buy" | "sell", amount: string, evm: string, algo: string) {
  return api<ShiftInfo>("/api/shift/create", { method: "POST", body: JSON.stringify({ dir, amount, evmAddress: evm, algoAddress: algo }) });
}

export type ShiftPhase = "waiting" | "working" | "settled" | "refund" | "expired";
export function phaseOf(status: string | undefined): ShiftPhase {
  switch (status) {
    case "settled":
      return "settled";
    case "refund":
    case "refunding":
    case "refunded":
      return "refund";
    case "expired":
      return "expired";
    case "waiting":
    case undefined:
      return "waiting";
    default:
      return "working"; // pending, processing, settling, review, multiple
  }
}

/** Make sure the wallet is on Ethereum mainnet and is still the same account. */
async function ensureEvm(evm: string) {
  const acct = getEvmAccount(wagmiConfig);
  if (!acct.address || acct.address.toLowerCase() !== evm.toLowerCase()) {
    throw new Error(`Switch your wallet back to ${evm.slice(0, 6)}…${evm.slice(-4)} to continue this order`);
  }
  if (getChainId(wagmiConfig) !== mainnet.id) await switchChain(wagmiConfig, { chainId: mainnet.id });
}

/** Buy step 2: send the exact ETH amount to the SideShift deposit address. */
export async function sendEthDeposit(evm: string, shift: ShiftInfo): Promise<string> {
  await ensureEvm(evm);
  if (Date.parse(shift.expiresAt) - Date.now() < 60_000) throw new Error("Quote expired — start again");
  const hash = await sendTransaction(wagmiConfig, {
    to: shift.depositAddress as `0x${string}`,
    value: parseEther(shift.depositAmount),
    chainId: mainnet.id,
  });
  return hash;
}

export async function waitEth(hash: string) {
  return waitForTransactionReceipt(wagmiConfig, { hash: hash as `0x${string}`, chainId: mainnet.id, confirmations: 1, timeout: 15 * 60_000 });
}

/** Sell step 2: one ALGO payment from the xChain account to SideShift (memo in the note). */
export async function sendAlgoDeposit(algoAddress: string, signer: algosdk.TransactionSigner, shift: ShiftInfo): Promise<string> {
  if (Date.parse(shift.expiresAt) - Date.now() < 30_000) throw new Error("Quote expired — start again");
  const sp = await algod().getTransactionParams().do();
  const txn = algosdk.makePaymentTxnWithSuggestedParamsFromObject({
    sender: algoAddress,
    receiver: shift.depositAddress,
    amount: toBase(shift.depositAmount, 6),
    note: shift.depositMemo ? new TextEncoder().encode(shift.depositMemo) : undefined,
    suggestedParams: sp,
  });
  const [blob] = await signer([txn], [0]);
  const { txid } = await algod().sendRawTransaction(blob).do();
  await algosdk.waitForConfirmation(algod(), txid, 8);
  return txid;
}

/** ALGO that can be spent while keeping min balance, the FALCON opt-in reserve and fees. */
export async function spendableAlgo(address: string): Promise<number> {
  const a = await getAccount(address, ALGO_FEE_BUFFER);
  const needsOptIn = !a.assets[TOKEN.asaId];
  return Math.max(a.spendableAlgo - (needsOptIn ? 0.1 : 0) - 0.02, 0);
}

/**
 * ALGO this account sends for a buy of `amountMicro`, beyond the amount itself:
 * network fees plus whatever Haystack adds to the group (its router currently
 * prefunds ~0.2 ALGO of app/opt-in minimum balance), plus our platform fee txn.
 * Measured by composing the real group (nothing is signed or sent).
 */
async function buyOverheadMicro(address: string, q: Awaited<ReturnType<typeof getQuote>>, amountMicro: bigint, slippage: number): Promise<bigint> {
  const noSign: algosdk.TransactionSigner = async () => [];
  const swap = await router().newSwap({ quote: q, address, signer: noSign, slippage });
  await swap.addSwapTransactions();
  let out = 0n;
  for (const { txn } of swap.buildGroup()) {
    if (txn.sender.toString() !== address) continue;
    out += txn.fee;
    if (txn.type === "pay" && txn.payment) out += txn.payment.amount;
  }
  const fee = platformFeeFor(q, slippage);
  if (fee && fee.assetId === ASSETS.ALGO && fee.amount > 0n) out += fee.amount + 1000n;
  return out > amountMicro ? out - amountMicro : 0n;
}

/** Buy step 3: swap the ALGO that arrived into $FALCON (opt-in included in the same signature).
 *  Spends everything that arrived except what fees / minimum balance require, so a
 *  bridge-only user never needs ALGO of their own. */
export async function swapAlgoToToken(address: string, signer: algosdk.TransactionSigner, maxAlgo: number, slippage: number) {
  const acct = await getAccount(address, 0);
  const needsOptIn = !acct.assets[TOKEN.asaId];
  const budget = BigInt(Math.floor((acct.algo - acct.minBalance - (needsOptIn ? 0.1 : 0)) * 1e6)); // µALGO above the minimum balance after opt-in
  const MARGIN = 3_000n; // rounding / fee drift
  const want = (m: bigint) => (m < BigInt(Math.floor(maxAlgo * 1e6)) ? m : BigInt(Math.floor(maxAlgo * 1e6)));
  const quoteFor = (m: bigint) => getQuote({ from: ASSETS.ALGO, to: TOKEN.asaId, amount: m, address, platformFee: PLATFORM_FEE.onBridge });

  // First guess, then shrink by the measured overhead (twice converges; overhead barely depends on size).
  let amount = want(budget - 250_000n);
  if (amount <= 10_000n) throw new Error("Not enough ALGO arrived to swap");
  let quote = await quoteFor(amount);
  for (let i = 0; i < 2; i++) {
    const overhead = await buyOverheadMicro(address, quote, amount, slippage);
    const fit = want(budget - overhead - MARGIN);
    if (fit <= 10_000n) throw new Error("Not enough ALGO arrived to swap");
    if (fit === amount) break;
    amount = fit;
    quote = await quoteFor(amount);
  }
  const res = await executeSwap({ quote, address, signer, slippage });
  return { ...res, tokensOut: Number(quote.quote) / 10 ** TOKEN.decimals, algoIn: Number(amount) / 1e6 };
}

/** Sell step 1: swap $FALCON into ALGO. Returns ALGO actually received (balance delta). */
export async function swapTokenToAlgo(address: string, signer: algosdk.TransactionSigner, tokens: string, slippage: number) {
  const before = await getAccount(address, ALGO_FEE_BUFFER);
  const amount = toBase(tokens, TOKEN.decimals);
  const held = before.assets[TOKEN.asaId]?.amount ?? 0n;
  if (amount <= 0n || amount > held) throw new Error(`Not enough $${TOKEN.ticker}`);
  const quote = await getQuote({ from: TOKEN.asaId, to: ASSETS.ALGO, amount, address, platformFee: PLATFORM_FEE.onBridge });
  const res = await executeSwap({ quote, address, signer, slippage });
  const after = await getAccount(address, ALGO_FEE_BUFFER);
  return { ...res, algoReceived: Math.max(after.algo - before.algo, 0) };
}
