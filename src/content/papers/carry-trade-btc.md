---
title: "Yen Carry Unwinds, Not US Yields, Are the Real Risk for Bitcoin"
date: 2026-09-10
section: macro
summary: "Why high US yields were not a reason to short Bitcoin, why a crowded yen carry book was, and what happened next."
tags: [BoJ, Yen carry, Fed, Bitcoin, Positioning]
---

## 1. The idea I wanted to test

US yields were at their highest in years: 30Y at 5.34%, 10Y at 4.90%, 2Y at 4.52%. The obvious trade was "rates are high, short Bitcoin". Before taking it I wanted to know if the data supported it.

It does not. Over the previous 90 days the correlation between the 10Y and BTC was **-0.017**. Gold, by contrast, ran at -0.41 against real rates. Rates had risen all year and Bitcoin had risen with them: BTC closed its first positive August since 2021 (+15%) and was up about 23% on the quarter.

**Conclusion:** the level of rates is a structural headwind, not a directional catalyst. Shorting BTC because yields are high had been a losing trade for nine months.

## 2. The real transmission channel

Bitcoin is not very sensitive to the discount rate. It is very sensitive to liquidity events. Tightening reaches BTC through forced deleveraging, not valuation:

```
BoJ hawkish
  → JGB yields up, US-Japan spread compresses
    → yen appreciates
      → yen-funded carry stops working
        → leveraged books cut gross exposure
          → the most liquid assets are sold first
            → BTC liquidations cascade
```

When a leveraged book needs cash, it does not sell what it wants to sell. It sells what it can sell: 24/7, deep, instant. **August 2024** is the template. The BoJ hiked from 0.10% to 0.25% into a crowded carry position, the Nikkei fell about 12% in one session, the S&P 500 drew down about 8% from its highs and BTC went from \~$68k to \~$50k. The size of the move had nothing to do with the size of the hike.

## 3. Where the carry trade stood

The funding leg had repriced. The position leg had not.

| Metric | Reading |
|---|---|
| USD/JPY, 2 Sep | \~160.00 |
| USD/JPY, 8-10 Sep | 152.89 low, \~153.4 spot |
| Move | \~7 yen in six sessions, strongest yen in \~7 months |
| CFTC spec net JPY shorts (w/e 1 Sep) | 92,200 contracts, **up** 28,900 |
| JGB 10Y | 3.00%, first time since 1996 |
| BoJ policy rate | 1.00% (hiked June 2026) |

Speculators were still adding yen shorts into the top of the move. That book was underwater and still open.

## 4. The calendar

| Date | Event | Pricing |
|---|---|---|
| 11 Sep | US CPI (August) | Core 0.2% m/m favoured |
| 15-16 Sep | FOMC | \~58% probability of a 25bp hike |
| 17-18 Sep | BoJ | Hike to 1.25% near fully priced |

Three binary events in six sessions on top of a crowded, already bleeding funding trade.

## 5. The case against (and it was strong)

- **No leverage to flush in BTC.** Open interest fell 7.5% ($57.7bn to $53.4bn) between 3 and 7 September and funding dropped to \~0.0008%. Spot fell only \~2%. A short needs crowded longs as fuel; there were none.
- **Price-insensitive bid.** Spot ETFs took in \~$3.8bn in three weeks, the best stretch of 2026.
- **Shorts had been the losing side.** About 95% of liquidations in the August rally were shorts.
- **No cross-asset deleveraging yet.** AUD near May highs, gold holding \~$4,400. A yen story that had not spread.
- **The hike itself was priced.** The shock, if any, would be the signalled pace of the next hikes.
- **The fiscal argument cuts the other way.** US debt above $40tn (\~126% of GDP) with policy favouring growth over consolidation is the debasement case for owning BTC, not shorting it.

## 6. The thesis

A positioning trade on a stale carry book into an event cluster. Not a macro view on the level of rates. The bet: \~92k contracts of short yen are forced to close across the FOMC/BoJ window, and the deleveraging reaches BTC as the marginal liquidity valve, as in August 2024.

Because it was anticipatory, structure mattered more than direction:

- **No entry into CPI.** That is a coin flip, not a trade.
- **Two acceptable entries:** a rejection at $82,000-82,500, or a daily close below $77,000 entered on the retest.
- **Options over perps.** Volatility was compressed, so buy convexity (e.g. a one-month 76k/70k put spread) instead of selling delta with leverage.
- **Cleaner expressions:** long BTC / short high-beta alts, or USD/JPY downside directly.
- **Targets** 74-75k and 72.3k (200 EMA); **invalidation** above 82.5k.

**Written invalidation conditions:** USD/JPY stabilising above 155-156; the BoJ hiking but signalling a slow path; a soft CPI; any Treasury or Fed liquidity announcement.

---

## Post-mortem (21 September 2026)

**The thesis worked for about four days: BTC went from \~78k to \~75-76k.**

- **16 Sep, FOMC.** The Fed hiked 12-0 to 3.75-4.00%, its first hike since July 2023, and signalled another. The 10Y traded above 5.04%. Everything a bear wanted.
- **18 Sep, BoJ. This is where it died.** The BoJ hiked to 1.25%, but with two dissents and no commitment to further moves. The yen fell instead of rising. USD/JPY went back above 157.
- **Weekend.** BTC reclaimed 80k with more than 110,000 traders liquidated. A dense band of short liquidations between 83k and 86k acted as fuel. By the 21st BTC was above 84k.

**Why it failed.** The thesis was never "the BoJ hikes". It was "the BoJ hikes with a hawkish tone, the yen rallies and the 92k-contract short is forced out". The signalled pace was dovish and the yen gave the shorts room instead of squeezing them. Two of my written invalidation conditions were met: a slow path, and USD/JPY back above 155-156.

**Premature or wrong?** A thesis is premature if the mechanism is intact and simply has not fired. It is wrong if the trigger fired in the opposite direction. This one was wrong.

**What I got right:** the rates leg was refuted again (higher yields, a hiking Fed, and BTC up 9%), the carry mechanism and the calendar were correct, and the execution rules did their job. There was no rejection at 82-82.5k, and any short taken below 77k was stopped at 82.5k.

**What I got wrong:** I turned a 50/50 conditional (the BoJ's tone) into a directional view. The note said it was anticipatory; the sizing should have said it louder.

*Personal market view for research purposes. Not investment advice. Data sources at the time: CME FedWatch, CFTC COT, BLS, US Treasury TIC, SoSoValue/Farside, Coinglass, BIS.*
