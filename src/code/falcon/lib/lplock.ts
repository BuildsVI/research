// Minimal LP time-lock.
//
// A fresh "locker" account receives the LP tokens and, in the SAME atomic
// group, is rekeyed to the LogicSig below. From then on only that program can
// authorize transactions for the locker, and the program:
//   - before UNLOCK_ROUND: approves NOTHING (no transfer, no close, no rekey);
//   - from UNLOCK_ROUND: approves exactly one transaction shape — a 0-ALGO
//     payment to itself that rekeys the locker back to OWNER (fee ≤ 0.01 ALGO).
// After that the owner controls the locker again and can withdraw the LP.
// Tinyman v2 LP tokens have no manager / freeze / clawback, so nobody can
// pull them out of the locker by other means.
//
// Source (TEAL v10), compiled once; only two fixed-width constants change:
//   txn FirstValid; pushbytes <unlock round, 8 bytes>; btoi; >=; assert
//   txn TypeEnum; pushint 1 (pay); ==; assert
//   txn Receiver; txn Sender; ==; assert
//   txn Amount; pushint 0; ==; assert
//   txn CloseRemainderTo; global ZeroAddress; ==; assert
//   txn RekeyTo; pushbytes <owner, 32 bytes>; ==; assert
//   txn Fee; pushint 10000; <=; assert
//   pushint 1
// (LogicSigs cannot read the current round; `txn FirstValid >= X` is the
// standard way to say "not before round X": a txn is only valid once the
// chain reaches its FirstValid.)

import algosdk from "algosdk";

const TEMPLATE_HEX =
  "0a310280080102030405060708170f4431108101124431073100124431088100124431093203124431208020abababababababababababababababababababababababababababababababab1244310181904e0e448101";
const ROUND_OFFSET = 5;
const OWNER_OFFSET = 44;
const TEMPLATE_LENGTH = 87;

function hexToBytes(h: string): Uint8Array {
  const out = new Uint8Array(h.length / 2);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(h.substr(i * 2, 2), 16);
  return out;
}

const TEMPLATE = hexToBytes(TEMPLATE_HEX);
if (TEMPLATE.length !== TEMPLATE_LENGTH) throw new Error("lock template corrupted");

export function lockProgram(owner: string, unlockRound: number | bigint): Uint8Array {
  const r = BigInt(unlockRound);
  if (r <= 0n || r >= 2n ** 63n) throw new Error("bad unlock round");
  const ownerPk = algosdk.decodeAddress(owner).publicKey;
  const p = new Uint8Array(TEMPLATE);
  let x = r;
  for (let i = 7; i >= 0; i--) {
    p[ROUND_OFFSET + i] = Number(x & 0xffn);
    x >>= 8n;
  }
  p.set(ownerPk, OWNER_OFFSET);
  return p;
}

/** Address the locker is rekeyed to (hash of the program). */
export function lockAuthAddress(owner: string, unlockRound: number | bigint): string {
  return new algosdk.LogicSigAccount(lockProgram(owner, unlockRound), []).address().toString();
}

export type LockConfig = { locker: string; owner: string; unlockRound: number };

/** NEXT_PUBLIC_LP_LOCK = "LOCKER_ADDRESS:OWNER_ADDRESS:UNLOCK_ROUND" */
export function parseLockConfig(s: string | undefined): LockConfig | null {
  if (!s) return null;
  const [locker, owner, round] = s.split(":").map((x) => x.trim());
  if (!locker || !owner || !round) return null;
  if (!algosdk.isValidAddress(locker) || !algosdk.isValidAddress(owner)) return null;
  const unlockRound = Number(round);
  if (!Number.isSafeInteger(unlockRound) || unlockRound <= 0) return null;
  return { locker, owner, unlockRound };
}

export function formatLockConfig(c: LockConfig): string {
  return `${c.locker}:${c.owner}:${c.unlockRound}`;
}

/** Locker funding: min balance (0.1) + LP opt-in (0.1) + fees for the future unlock txn. */
export const LOCKER_FUNDING = 250_000n;

/**
 * Builds the atomic lock group. `owner` signs [0] and [2]; the throw-away locker
 * key signs [1] and [3] (done here). If any part fails, nothing happens.
 *   0  owner  → locker   pay 0.25 ALGO
 *   1  locker → locker   opt in to the LP asset
 *   2  owner  → locker   all LP tokens
 *   3  locker → locker   0 ALGO, rekey to the time-lock program
 */
export function buildLockGroup(p: {
  owner: string;
  lpAssetId: number;
  lpAmount: bigint;
  unlockRound: number;
  sp: algosdk.SuggestedParams;
}) {
  if (p.lpAmount <= 0n) throw new Error("no LP tokens to lock");
  const ephemeral = algosdk.generateAccount();
  const locker = ephemeral.addr.toString();
  const authAddr = lockAuthAddress(p.owner, p.unlockRound);
  const txns = [
    algosdk.makePaymentTxnWithSuggestedParamsFromObject({ sender: p.owner, receiver: locker, amount: LOCKER_FUNDING, suggestedParams: p.sp }),
    algosdk.makeAssetTransferTxnWithSuggestedParamsFromObject({ sender: locker, receiver: locker, assetIndex: p.lpAssetId, amount: 0, suggestedParams: p.sp }),
    algosdk.makeAssetTransferTxnWithSuggestedParamsFromObject({ sender: p.owner, receiver: locker, assetIndex: p.lpAssetId, amount: p.lpAmount, suggestedParams: p.sp }),
    algosdk.makePaymentTxnWithSuggestedParamsFromObject({ sender: locker, receiver: locker, amount: 0, rekeyTo: authAddr, suggestedParams: p.sp }),
  ];
  algosdk.assignGroupID(txns);
  const lockerSigned = { 1: txns[1].signTxn(ephemeral.sk), 3: txns[3].signTxn(ephemeral.sk) };
  // the throw-away key is useless after the rekey; drop it
  ephemeral.sk.fill(0);
  return { txns, locker, authAddr, lockerSigned, config: { locker, owner: p.owner, unlockRound: p.unlockRound } as LockConfig };
}

/** After unlockRound: the only transaction the program accepts — gives the locker back to the owner. */
export function buildUnlockTxn(c: LockConfig, sp: algosdk.SuggestedParams): Uint8Array {
  const txn = algosdk.makePaymentTxnWithSuggestedParamsFromObject({
    sender: c.locker,
    receiver: c.locker,
    amount: 0,
    rekeyTo: c.owner,
    suggestedParams: { ...sp, flatFee: true, fee: 1000n },
  });
  const lsig = new algosdk.LogicSigAccount(lockProgram(c.owner, c.unlockRound), []);
  return algosdk.signLogicSigTransactionObject(txn, lsig).blob;
}

/** Average block time over the last `span` rounds (seconds). */
export async function avgBlockSeconds(algod: algosdk.Algodv2, span = 5000): Promise<{ last: number; secs: number }> {
  const last = Number((await algod.status().do()).lastRound);
  const [a, b] = await Promise.all([algod.block(last - span).headerOnly(true).do(), algod.block(last).headerOnly(true).do()]);
  const secs = (Number(b.block.header.timestamp) - Number(a.block.header.timestamp)) / span;
  return { last, secs: secs > 0 ? secs : 2.8 };
}
