"use client";

import algosdk from "algosdk";
import { RouterClient, type SwapQuote } from "@txnlab/haystack-router";
import { ALGOD_URL, ASSETS, HAYSTACK, PLATFORM_FEE, TOKEN } from "./config";
import { algod } from "./algod";

let _router: RouterClient | null = null;

export function router(): RouterClient {
  if (!_router) {
    _router = new RouterClient({
      apiKey: HAYSTACK.apiKey,
      algodUri: ALGOD_URL.endsWith("/") ? ALGOD_URL : ALGOD_URL + "/",
      algodToken: "",
      algodPort: 443,
      autoOptIn: true, // adds the $FALCON / USDC opt-in to the same group when needed
      ...(HAYSTACK.referrer ? { referrerAddress: HAYSTACK.referrer, feeBps: HAYSTACK.feeBps } : {}),
    });
  }
  return _router;
}

export type Quote = SwapQuote;

// ---------------------------------------------------------------------------
// Platform fee (0.5% by default) on $FALCON swaps made on this site.
//  - buy  (ALGO/USDC → FALCON): fee taken from the input. The user enters X,
//    X·0.5% goes to the fee wallet and X·99.5% is swapped.
//  - sell (FALCON → ALGO/USDC): fee taken from the output, on the *minimum*
//    received (after slippage), paid right after the swap in the same group.
// Always in ALGO or USDC, never in FALCON. Same signature as the swap: if any
// part fails, nothing happens.
// ---------------------------------------------------------------------------

type FeePlan = { mode: "in" | "out"; assetId: number; inAmount?: bigint };
const feePlans = new WeakMap<object, FeePlan>();
const FEE_ASSETS = new Set<number>([ASSETS.ALGO, ASSETS.USDC]);
const FEE_ON = PLATFORM_FEE.bps > 0 && algosdk.isValidAddress(PLATFORM_FEE.address);

export const platformFeeBps = FEE_ON ? PLATFORM_FEE.bps : 0;

function feeOf(amount: bigint): bigint {
  return (amount * BigInt(platformFeeBps)) / 10_000n;
}

function planFor(from: number, to: number, amount: bigint, enabled: boolean): FeePlan | null {
  if (!enabled || !FEE_ON || TOKEN.asaId <= 0) return null;
  if (to === TOKEN.asaId && FEE_ASSETS.has(from)) return { mode: "in", assetId: from, inAmount: feeOf(amount) };
  if (from === TOKEN.asaId && FEE_ASSETS.has(to)) return { mode: "out", assetId: to };
  return null;
}

export async function getQuote(p: { from: number; to: number; amount: bigint; address?: string; platformFee?: boolean }): Promise<Quote> {
  const plan = planFor(p.from, p.to, p.amount, p.platformFee ?? true);
  const swapAmount = plan?.mode === "in" ? p.amount - (plan.inAmount ?? 0n) : p.amount;
  const q = await router().newQuote({
    fromASAID: p.from,
    toASAID: p.to,
    amount: swapAmount,
    type: "fixed-input",
    address: p.address,
    maxGroupSize: plan ? 15 : 16, // keep a slot for the fee transaction
  });
  if (plan) feePlans.set(q as object, plan);
  return q;
}

/** Fee (base units, fee asset) charged for this quote at the given slippage. */
export function platformFeeFor(q: Quote, slippage = 0): { assetId: number; amount: bigint } | null {
  const plan = feePlans.get(q as object);
  if (!plan) return null;
  if (plan.mode === "in") return { assetId: plan.assetId, amount: plan.inAmount ?? 0n };
  const minOut = (BigInt(q.quote) * BigInt(Math.round((100 - slippage) * 100))) / 10_000n;
  return { assetId: plan.assetId, amount: feeOf(minOut) };
}

/** What the user ends up with (base units of the output asset), fee included. */
export function netOut(q: Quote): bigint {
  const plan = feePlans.get(q as object);
  const out = BigInt(q.quote);
  return plan?.mode === "out" ? out - feeOf(out) : out;
}

/** Share of the user's input that actually gets swapped (buy side). */
export function swappedShare(q: Quote): number {
  const plan = feePlans.get(q as object);
  return plan?.mode === "in" ? 1 - platformFeeBps / 10_000 : 1;
}

// The fee wallet must exist (≥0.1 ALGO) and be opted in to USDC to receive
// fees; if it isn't ready the swap goes through without the fee rather than fail.
let readyCache: { at: number; algo: boolean; usdc: boolean } | null = null;
async function feeReceiverReady(assetId: number): Promise<boolean> {
  if (!readyCache || Date.now() - readyCache.at > 60_000) {
    try {
      const info = await algod().accountInformation(PLATFORM_FEE.address).do();
      readyCache = {
        at: Date.now(),
        algo: Number(info.amount) >= 100_000,
        usdc: (info.assets ?? []).some((a) => Number(a.assetId) === ASSETS.USDC),
      };
    } catch {
      readyCache = { at: Date.now(), algo: false, usdc: false };
    }
  }
  return assetId === ASSETS.ALGO ? readyCache.algo : readyCache.algo && readyCache.usdc;
}

async function feeTxn(from: string, fee: { assetId: number; amount: bigint }): Promise<algosdk.Transaction | null> {
  if (fee.amount <= 0n || !(await feeReceiverReady(fee.assetId))) return null;
  const sp = await algod().getTransactionParams().do();
  const note = new TextEncoder().encode(`${TOKEN.ticker} platform fee`);
  return fee.assetId === ASSETS.ALGO
    ? algosdk.makePaymentTxnWithSuggestedParamsFromObject({ sender: from, receiver: PLATFORM_FEE.address, amount: fee.amount, note, suggestedParams: sp })
    : algosdk.makeAssetTransferTxnWithSuggestedParamsFromObject({ sender: from, receiver: PLATFORM_FEE.address, assetIndex: fee.assetId, amount: fee.amount, note, suggestedParams: sp });
}

/** Signs (one wallet prompt) and submits the swap group, waits for confirmation. */
export async function executeSwap(p: { quote: Quote; address: string; signer: algosdk.TransactionSigner; slippage: number }) {
  const swap = await router().newSwap({ quote: p.quote, address: p.address, signer: p.signer, slippage: p.slippage });
  const plan = feePlans.get(p.quote as object);
  const fee = plan ? platformFeeFor(p.quote, p.slippage) : null;
  const ftx = fee ? await feeTxn(p.address, fee) : null;
  if (ftx && plan?.mode === "in") swap.addTransaction(ftx);
  await swap.addSwapTransactions();
  if (ftx && plan?.mode === "out") swap.addTransaction(ftx);
  const res = await swap.execute(8);
  return {
    txIds: res.txIds,
    round: Number(res.confirmedRound),
    inputTxId: swap.getInputTransactionId(),
    platformFee: ftx ? fee : null,
  };
}

/** |price impact| in percent, from the quote. */
export function impactPct(q: Quote): number {
  const v = q.userPriceImpact;
  if (typeof v === "number" && Number.isFinite(v)) return Math.abs(v);
  if (q.usdIn > 0 && q.usdOut >= 0) return Math.max(((q.usdIn - q.usdOut) / q.usdIn) * 100, 0);
  return 0;
}
