// Algorand xChain Accounts: an EVM wallet (MetaMask, Rabby, Coinbase Wallet…)
// controls a deterministic Algorand account. The account is a LogicSig that
// verifies an EIP-712 signature of the transaction ID (or group ID) with the
// AVM's ecdsa_pk_recover opcode. Same scheme and template as the Algorand
// Foundation's algo-x-evm-sdk, so the derived address is the same one the user
// sees in any other xChain-compatible dApp.

import algosdk from "algosdk";
import { concat, keccak256, recoverAddress, toBytes, type Hex } from "viem";

/** Compiled LogicSig template from algo-x-evm-sdk (build-time pinned). The 20
 * bytes at OWNER_OFFSET are replaced by the EVM owner address. */
const TEMPLATE_B64 =
  "CyYBFO7/7v/u/+7/7v/u/+7/7v/u/+7/MgSBARJBAHkxFy1JVwABgAEBEkRJVwEgSwFXISBPAoFBVYEbCYAgYS8lmOvZZMFrpnqLBtbwjOJKsJEfD/WiZ6Iv4B5oczRPBFACgCIZAc74uYKUFLpKE+qPjEQrdH/+EZxkPSIT0itOE3A2otVzTFACTE8DTwMHAFACVwwUKBJDMgtC/4Q=";
const OWNER_OFFSET = 4;
const OWNER_LENGTH = 20;
const TEMPLATE_LENGTH = 158;

function b64ToBytes(b64: string): Uint8Array {
  const bin = typeof atob === "function" ? atob(b64) : Buffer.from(b64, "base64").toString("binary");
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function hexToBytes(hex: string): Uint8Array {
  const h = hex.startsWith("0x") ? hex.slice(2) : hex;
  if (h.length % 2 !== 0 || /[^0-9a-fA-F]/.test(h)) throw new Error("bad hex");
  const out = new Uint8Array(h.length / 2);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(h.substr(i * 2, 2), 16);
  return out;
}

export function bytesToHex(b: Uint8Array): `0x${string}` {
  let s = "0x";
  for (const x of b) s += x.toString(16).padStart(2, "0");
  return s as `0x${string}`;
}

const TEMPLATE = b64ToBytes(TEMPLATE_B64);
if (TEMPLATE.length !== TEMPLATE_LENGTH) throw new Error("xChain template corrupted");

const programCache = new Map<string, Uint8Array>();

/** Compiled LogicSig program for an EVM address. */
export function xchainProgram(evmAddress: string): Uint8Array {
  const key = evmAddress.toLowerCase();
  const hit = programCache.get(key);
  if (hit) return hit;
  const owner = hexToBytes(key);
  if (owner.length !== OWNER_LENGTH) throw new Error("Invalid EVM address");
  const program = new Uint8Array(TEMPLATE);
  program.set(owner, OWNER_OFFSET);
  programCache.set(key, program);
  return program;
}

/** Algorand address controlled by the given EVM address. */
export function xchainAddress(evmAddress: string): string {
  return new algosdk.LogicSigAccount(xchainProgram(evmAddress), []).address().toString();
}

/** If `program` is an xChain LogicSig, return its EVM owner (lowercase), else null. */
export function evmOwnerOfProgram(program: Uint8Array): string | null {
  if (program.length !== TEMPLATE_LENGTH) return null;
  for (let i = 0; i < program.length; i++) {
    if (i >= OWNER_OFFSET && i < OWNER_OFFSET + OWNER_LENGTH) continue;
    if (program[i] !== TEMPLATE[i]) return null;
  }
  return bytesToHex(program.subarray(OWNER_OFFSET, OWNER_OFFSET + OWNER_LENGTH));
}

export const EIP712_DOMAIN = { name: "Algorand x EVM", version: "1" } as const;
export const EIP712_TYPES = { "Algorand Transaction": [{ name: "Transaction ID", type: "bytes32" }] } as const;

export type XChainTypedData = {
  domain: typeof EIP712_DOMAIN;
  types: typeof EIP712_TYPES;
  primaryType: "Algorand Transaction";
  message: { "Transaction ID": `0x${string}` };
};

export function typedDataFor(payload: Uint8Array): XChainTypedData {
  if (payload.length !== 32) throw new Error("payload must be 32 bytes");
  return { domain: EIP712_DOMAIN, types: EIP712_TYPES, primaryType: "Algorand Transaction", message: { "Transaction ID": bytesToHex(payload) } };
}

/** JSON for eth_signTypedData_v4. (viem's own typed-data helpers reject the
 * struct name "Algorand Transaction" because of the space, so we talk to the
 * wallet's provider directly, exactly like the official xChain SDK does.) */
export function typedDataJson(payload: Uint8Array): string {
  const td = typedDataFor(payload);
  return JSON.stringify({
    types: {
      EIP712Domain: [
        { name: "name", type: "string" },
        { name: "version", type: "string" },
      ],
      ...td.types,
    },
    domain: td.domain,
    primaryType: td.primaryType,
    message: td.message,
  });
}

// Same constants the on-chain LogicSig hard-codes (see the TEAL in algo-x-evm-sdk).
export const DOMAIN_SEPARATOR: Hex = keccak256(
  concat([keccak256(toBytes("EIP712Domain(string name,string version)")), keccak256(toBytes(EIP712_DOMAIN.name)), keccak256(toBytes(EIP712_DOMAIN.version))]),
);
export const MESSAGE_TYPEHASH: Hex = keccak256(toBytes("Algorand Transaction(bytes32 Transaction ID)"));

/** The EIP-712 digest the wallet signs for a payload. */
export function eip712Digest(payload: Uint8Array): Hex {
  const messageHash = keccak256(concat([MESSAGE_TYPEHASH, bytesToHex(payload)]));
  return keccak256(concat(["0x1901", DOMAIN_SEPARATOR, messageHash]));
}

/** Check a wallet signature really comes from `evmAddress` before we submit anything. */
export async function verifyXChainSignature(evmAddress: string, payload: Uint8Array, sig: Hex): Promise<boolean> {
  try {
    const rec = await recoverAddress({ hash: eip712Digest(payload), signature: sig });
    return rec.toLowerCase() === evmAddress.toLowerCase();
  } catch {
    return false;
  }
}

const N = BigInt("0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141");
const HALF_N = N / 2n;

/** 65-byte EVM signature (r||s||v) → LogicSig arg0: 0x01 || r || s(low-S) || v(27/28). */
export function evmSigToLsigArg(sigHex: string): Uint8Array {
  const sig = hexToBytes(sigHex);
  if (sig.length !== 65) throw new Error("Invalid signature length");
  let v = sig[64];
  if (v < 27) v += 27;
  let s = 0n;
  for (let i = 32; i < 64; i++) s = (s << 8n) | BigInt(sig[i]);
  const out = new Uint8Array(66);
  out[0] = 0x01;
  out.set(sig.subarray(0, 32), 1);
  if (s > HALF_N) {
    s = N - s;
    for (let i = 31; i >= 0; i--) {
      out[33 + i] = Number(s & 0xffn);
      s >>= 8n;
    }
    v = v === 27 ? 28 : 27;
  } else {
    out.set(sig.subarray(32, 64), 33);
  }
  out[65] = v;
  return out;
}

/** What the EVM wallet signs for a group: the group ID if >1 txn, else the txn ID. */
export function signPayload(group: algosdk.Transaction[]): Uint8Array {
  if (group.length === 0) throw new Error("empty group");
  if (group.length > 1) {
    const g = group[0].group;
    if (!g || g.length !== 32) throw new Error("group ID not assigned");
    return g;
  }
  return group[0].rawTxID();
}

/**
 * algosdk TransactionSigner for an xChain account. One EVM signature (EIP-712)
 * authorizes every transaction of the group that the xChain account sends.
 */
export function makeXChainSigner(
  evmAddress: string,
  /** Must return the wallet's signature over typedDataJson(payload) (eth_signTypedData_v4). */
  signPayloadWithWallet: (payload: Uint8Array) => Promise<Hex>,
  onBeforeSign?: (group: algosdk.Transaction[], indexes: number[]) => void,
): algosdk.TransactionSigner {
  const program = xchainProgram(evmAddress);
  const address = xchainAddress(evmAddress);
  return async (group, indexesToSign) => {
    for (const i of indexesToSign) {
      if (group[i].sender.toString() !== address) throw new Error("Refusing to sign a transaction from another account");
    }
    onBeforeSign?.(group, indexesToSign);
    const payload = signPayload(group);
    const sigHex = await signPayloadWithWallet(payload);
    if (!(await verifyXChainSignature(evmAddress, payload, sigHex))) {
      throw new Error("The wallet returned a signature for a different account. Switch to the connected account and retry.");
    }
    const lsig = new algosdk.LogicSigAccount(program, [evmSigToLsigArg(sigHex)]);
    return indexesToSign.map((i) => algosdk.signLogicSigTransactionObject(group[i], lsig).blob);
  };
}
