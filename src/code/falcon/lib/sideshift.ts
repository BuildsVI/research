// Server-side SideShift client (ETH ⇄ ALGO). Never import from client code:
// it reads the account secret. Docs: https://docs.sideshift.ai
import "server-only";
import { createPrivateKey, createPublicKey, sign, type KeyObject } from "node:crypto";

const BASE = "https://sideshift.ai/api/v2";

/** Env values pasted into dashboards often carry quotes, spaces or newlines. */
function clean(v: string | undefined, opts: { noSpaces?: boolean } = {}): string {
  let s = (v ?? "").trim().replace(/^["'`]+|["'`]+$/g, "").trim();
  s = s.replace(/^x-sideshift-secret\s*[:=]\s*/i, "").replace(/^SIDESHIFT_[A-Z_]+\s*=\s*/, "");
  if (opts.noSpaces) s = s.replace(/\s+/g, "");
  return s;
}

export const SIDESHIFT_AFFILIATE_ID = clean(process.env.SIDESHIFT_AFFILIATE_ID, { noSpaces: true });
const RAW_SECRET = process.env.SIDESHIFT_SECRET ?? "";
const SECRET = clean(RAW_SECRET, { noSpaces: true });
/** 0–0.02. Default 0.5%. Higher values are paid by the user. */
const COMMISSION = clean(process.env.SIDESHIFT_COMMISSION_RATE, { noSpaces: true }).replace(",", ".");

/**
 * SideShift account keys: a 64-hex key is an Ed25519 secret → requests are signed
 * (x-sideshift-key / -timestamp / -signature over `timestamp + METHOD + path + body`).
 * A 32-char key is a legacy secret sent as x-sideshift-secret.
 */
const SIGNING = /^(0x)?[0-9a-f]{64}$/i.test(SECRET);
let signer: { key: KeyObject; pub: string } | null = null;
function getSigner() {
  if (!signer) {
    const seed = Buffer.from(SECRET.replace(/^0x/i, ""), "hex");
    const key = createPrivateKey({ key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), seed]), format: "der", type: "pkcs8" });
    const pub = Buffer.from(createPublicKey(key).export({ format: "jwk" }).x as string, "base64url").toString("hex");
    signer = { key, pub };
  }
  return signer;
}
function authHeaders(method: string, path: string, body: string): Record<string, string> {
  if (!SECRET) return {};
  if (!SIGNING) return { "x-sideshift-secret": SECRET };
  const { key, pub } = getSigner();
  const ts = String(Date.now());
  const signature = sign(null, Buffer.from(ts + method + path + body), key).toString("hex");
  return { "x-sideshift-key": pub, "x-sideshift-timestamp": ts, "x-sideshift-signature": signature };
}

/** Non-revealing shape of the configured secret, for debugging bad pastes. */
export function secretInfo() {
  return {
    set: SECRET !== "",
    length: SECRET.length,
    hex: /^[0-9a-f]+$/i.test(SECRET),
    cleaned: SECRET !== RAW_SECRET,
    affiliateIdLength: SIDESHIFT_AFFILIATE_ID.length,
    commission: COMMISSION || null,
    mode: !SECRET ? "none" : SIGNING ? "ed25519" : "legacy",
  };
}

/** Only these two routes are allowed through our proxy. */
export const ROUTES = {
  buy: { depositCoin: "eth", depositNetwork: "ethereum", settleCoin: "algo", settleNetwork: "algorand" },
  sell: { depositCoin: "algo", depositNetwork: "algorand", settleCoin: "eth", settleNetwork: "ethereum" },
} as const;
export type Direction = keyof typeof ROUTES;

export class SideShiftError extends Error {
  constructor(public status: number, public code: string, message: string, public extra?: Record<string, unknown>) {
    super(message);
  }
}

export function configured(): boolean {
  return SIDESHIFT_AFFILIATE_ID !== "";
}

async function call<T>(path: string, userIp: string | null, init?: { method?: string; body?: unknown; auth?: boolean }): Promise<T> {
  const method = (init?.method ?? "GET").toUpperCase();
  const body = init?.body ? JSON.stringify(init.body) : "";
  const headers: Record<string, string> = { accept: "application/json" };
  // Only endpoints that need the account are authenticated; public reads keep working regardless.
  if (init?.auth) Object.assign(headers, authHeaders(method, new URL(BASE + path).pathname + new URL(BASE + path).search, body));
  if (userIp) headers["x-user-ip"] = userIp;
  if (body) headers["content-type"] = "application/json";
  const res = await fetch(BASE + path, {
    method,
    headers,
    body: body || undefined,
    cache: "no-store",
  });
  const text = await res.text();
  let json: any = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    /* non-JSON */
  }
  if (!res.ok) {
    const e = json?.error ?? {};
    throw new SideShiftError(res.status, e.code ?? "UNKNOWN", e.message ?? `SideShift error ${res.status}`, e);
  }
  return json as T;
}

export type Pair = { min: string; max: string; rate: string; depositCoin: string; settleCoin: string; depositNetwork: string; settleNetwork: string };
export type Quote = { id: string; createdAt: string; expiresAt: string; depositAmount: string; settleAmount: string; rate: string };
export type Shift = {
  id: string;
  status: string;
  depositAddress: string;
  depositMemo?: string;
  depositAmount?: string;
  settleAmount?: string;
  settleAddress: string;
  refundAddress?: string;
  expiresAt: string;
  depositHash?: string;
  settleHash?: string;
  averageShiftSeconds?: string;
  issue?: string;
  depositCoin: string;
  settleCoin: string;
  depositNetwork: string;
  settleNetwork: string;
};

const coinId = (c: string, n: string) => `${c}-${n}`;

export function pair(dir: Direction, userIp: string | null, amount?: number) {
  const r = ROUTES[dir];
  const q = new URLSearchParams();
  if (SIDESHIFT_AFFILIATE_ID) q.set("affiliateId", SIDESHIFT_AFFILIATE_ID);
  if (amount && amount > 0) q.set("amount", String(amount));
  if (COMMISSION) q.set("commissionRate", COMMISSION);
  return call<Pair>(`/pair/${coinId(r.depositCoin, r.depositNetwork)}/${coinId(r.settleCoin, r.settleNetwork)}?${q}`, userIp);
}

export function quote(dir: Direction, depositAmount: string, userIp: string | null) {
  const body: Record<string, unknown> = { ...ROUTES[dir], depositAmount, affiliateId: SIDESHIFT_AFFILIATE_ID };
  if (COMMISSION) body.commissionRate = COMMISSION;
  return call<Quote>("/quotes", userIp, { method: "POST", body, auth: true });
}

export function createFixed(quoteId: string, settleAddress: string, refundAddress: string, userIp: string | null, externalId?: string) {
  const body: Record<string, unknown> = { quoteId, settleAddress, refundAddress, affiliateId: SIDESHIFT_AFFILIATE_ID };
  if (externalId) body.externalId = externalId;
  return call<Shift>("/shifts/fixed", userIp, { method: "POST", body, auth: true });
}

export function getShift(id: string) {
  return call<Shift>(`/shifts/${encodeURIComponent(id)}`, null);
}

export function permissions(userIp: string | null) {
  return call<{ createShift: boolean }>("/permissions", userIp, { auth: true });
}

/** Best-effort end-user IP behind Vercel / proxies. */
export function userIpFrom(headers: Headers): string | null {
  const xff = headers.get("x-forwarded-for");
  if (xff) return xff.split(",")[0].trim();
  return headers.get("x-real-ip");
}
