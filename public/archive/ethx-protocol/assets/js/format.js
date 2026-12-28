/* ============================================================
 * STRC on-chain — Formatters
 * Pure functions for displaying numbers, addresses, durations.
 * ========================================================= */

(function () {
  const E18 = 10n ** 18n;

  /** Convert a BigInt with 18 decimals to a float (lossy, display-only). */
  function bigintToFloat(value, decimals = 18) {
    if (value == null) return 0;
    try {
      if (typeof value === 'string') value = BigInt(value);
      if (typeof value === 'number') return value / 10 ** decimals;
      const denom = 10n ** BigInt(decimals);
      const whole = value / denom;
      const frac  = value % denom;
      return Number(whole) + Number(frac) / Number(denom);
    } catch { return 0; }
  }

  /** Format a token amount (BigInt or number) with controlled precision. */
  function fmtToken(value, opts = {}) {
    const { decimals = 18, precision = 4, suffix = '', minPrecision = 0 } = opts;
    if (value == null) return '—';
    const f = typeof value === 'bigint' ? bigintToFloat(value, decimals) : Number(value);
    if (!isFinite(f)) return '—';
    if (f === 0) return '0' + (suffix ? ' ' + suffix : '');
    let p = precision;
    if (Math.abs(f) >= 1000)   p = Math.max(minPrecision, 2);
    if (Math.abs(f) >= 1e6)    p = Math.max(minPrecision, 0);
    if (Math.abs(f) < 0.0001 && Math.abs(f) > 0) p = 6;
    const fixed = f.toFixed(p);
    return formatWithCommas(fixed) + (suffix ? ' ' + suffix : '');
  }

  function fmtUSD(value, opts = {}) {
    const { decimals = 18, precision = 2 } = opts;
    if (value == null) return '—';
    const f = typeof value === 'bigint' ? bigintToFloat(value, decimals) : Number(value);
    if (!isFinite(f)) return '—';
    if (Math.abs(f) >= 1e9) return '$' + (f/1e9).toFixed(2) + 'B';
    if (Math.abs(f) >= 1e6) return '$' + (f/1e6).toFixed(2) + 'M';
    if (Math.abs(f) >= 1e3) return '$' + (f/1e3).toFixed(2) + 'K';
    return '$' + formatWithCommas(f.toFixed(precision));
  }

  function fmtPct(value, opts = {}) {
    const { precision = 2 } = opts;
    if (value == null) return '—';
    const n = Number(value);
    if (!isFinite(n)) return '—';
    return n.toFixed(precision) + '%';
  }

  /** value is a fraction (0.05 = 5%) */
  function fmtPctFromFrac(value, opts = {}) {
    if (value == null) return '—';
    return fmtPct(Number(value) * 100, opts);
  }

  function fmtAddr(addr, head = 6, tail = 4) {
    if (!addr || typeof addr !== 'string') return '—';
    if (addr.length <= head + tail + 2) return addr;
    return `${addr.slice(0, head)}…${addr.slice(-tail)}`;
  }

  /** secs -> "Xd HH:MM:SS" or "HH:MM:SS" depending on length */
  function fmtCountdown(secs) {
    if (!secs || secs <= 0) return 'Ready';
    secs = Math.floor(secs);
    const d = Math.floor(secs / 86400);
    const h = Math.floor((secs % 86400) / 3600);
    const m = Math.floor((secs % 3600) / 60);
    const s = secs % 60;
    const pad = (n) => String(n).padStart(2, '0');
    if (d > 0) return `${d}d ${pad(h)}:${pad(m)}:${pad(s)}`;
    return `${pad(h)}:${pad(m)}:${pad(s)}`;
  }

  function fmtDuration(secs) {
    if (!secs) return '—';
    secs = Number(secs);
    if (secs >= 86400) return Math.round(secs/86400) + 'd';
    if (secs >= 3600)  return Math.round(secs/3600)  + 'h';
    if (secs >= 60)    return Math.round(secs/60)    + 'm';
    return secs + 's';
  }

  function formatWithCommas(numStr) {
    const [whole, frac] = numStr.split('.');
    const w = whole.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    return frac ? `${w}.${frac}` : w;
  }

  /** Parse a user-typed decimal string to BigInt in 18-decimal fixed. */
  function parseUnits(value, decimals = 18) {
    if (value == null) return 0n;
    const s = String(value).trim();
    if (s === '' || s === '-' || s === '.') return 0n;
    const neg = s.startsWith('-');
    const abs = neg ? s.slice(1) : s;
    const [whole = '0', frac = ''] = abs.split('.');
    if (!/^\d*$/.test(whole) || !/^\d*$/.test(frac)) return 0n;
    const padded = (frac + '0'.repeat(decimals)).slice(0, decimals);
    const big = BigInt(whole) * (10n ** BigInt(decimals)) + BigInt(padded || '0');
    return neg ? -big : big;
  }

  window.STRC_FMT = {
    fmtToken,
    fmtUSD,
    fmtPct,
    fmtPctFromFrac,
    fmtAddr,
    fmtCountdown,
    fmtDuration,
    bigintToFloat,
    parseUnits,
    E18,
  };
})();
