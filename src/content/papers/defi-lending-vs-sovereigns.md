---
title: "DeFi Lending vs Government Bonds: Is There a Risk Premium?"
date: 2026-12-16
section: markets
summary: "Aave, Morpho and tokenized Treasuries against T-bills and Bunds. Most of the year, DeFi paid less than a one-year Treasury."
tags: [Aave, Morpho, Stablecoins, Treasuries, Bunds, Fixed income]
---

## The question

Stablecoin lending is often sold as "a savings account that pays more than the bank". In a year when the Fed went back to hiking (September and December) and the 10-year Treasury spent weeks near 5%, I wanted a simple answer: after you account for the risks, is on-chain lending actually paying a premium over government paper, or is it paying less for more risk?

## 1. The benchmarks moved a lot this year

**United States.** The Fed raised the funds rate to **4.00-4.25%** on 9 December, its second hike in three meetings, and the median dot now sits at 4.6% for end-2027. On 8 December the 3-month bill yielded 4.37%, the 2-year 4.83% and the 10-year 5.01%. By 11 December the 10-year had eased to 4.88% and the 2-year to 4.74%.

**Euro area.** The 10-year Bund traded above 3.6% around the turn of September and October, near its highest level since June 2009, on an energy shock and ECB hike expectations. By mid-November the ECB deposit rate was 2.50%, with markets pricing an 80% chance of a 25bp hike in December and two hikes fully priced by mid-2027.

That is the bar. Any dollar yield on-chain should be compared with a \~4.4% bill, not with a 0.5% bank deposit.

## 2. What DeFi lending actually paid

| Venue (USDC) | 2026 result vs 1-year Treasury | Comment |
|---|---|---|
| Aave v3 | **-31bp on average**; below the Treasury **78%** of the year | Shared pool, rate set by utilisation |
| Morpho (median vault) | **+65bp on average** | About 3.3x the annualised volatility of the Aave figure |
| Aave vs Morpho | 159bp average spread since January | Same asset, different risk design |

Two data points from December make the point sharper. On 7 December the Aave v3 USDC supply rate on Ethereum was **3.39%**, below the **3.66%** seven-day APY on tokenized Treasuries, because borrowers cut leverage during the selloff and utilisation fell. Meanwhile the 3-month bill was above 4.3%.

Scale: Aave v3 and Morpho together held more than **$8.6bn** of stablecoin deposits. After the KelpDAO hack in April 2026 a number of analysts argued that lenders were not being paid for the risks they carried. The numbers above support that view for the largest pool.

## 3. Why the comparison is not like-for-like

The headline rates hide differences that matter more than the level:

- **Floating vs fixed.** A DeFi supply rate is an overnight, utilisation-driven rate. It can swing within hours. A bill locks a yield to maturity. The right comparison for Aave is the overnight or 1-month rate, not the 10-year.
- **The rate falls when you need it.** Utilisation drops in risk-off episodes, so supply rates fall exactly when risk is highest. December showed that. A bill does not do this.
- **Tokenized Treasuries lag.** The tokenized Treasury figure (3.66%) was well below the bill rate after fees and with the lag between hikes and fund yields. Wrapping a bill on-chain costs real yield.
- **Currency.** For a euro investor a USD stablecoin is a dollar position. Hedge the FX and the carry converges toward euro rates; leave it unhedged and the yield comparison is meaningless next to EUR/USD moves.

## 4. A framework: what a stablecoin yield has to clear

I break any stablecoin yield into the risk-free rate plus explicit premia, and ask whether each one is being paid:

```
required yield = T-bill rate (same tenor)
               + smart-contract risk premium
               + collateral / liquidation risk premium (bad debt)
               + oracle risk premium
               + stablecoin depeg risk premium
               + liquidity / exit premium (cooldowns, withdrawal queues)
               + operational premium (governance, admin keys, upgrades)
```

A rough way to size the smart-contract term: if you think a given pool has, say, a 1% annual probability of a loss event with a 30% loss given default, that alone costs 30bp a year. Stack an oracle and depeg term on top and a blue-chip pool needs to pay something like 75-150bp over bills to be worth it, and long-tail vaults a lot more. On that basis:

- **Aave v3 USDC in 2026 did not clear the bar.** It paid below the one-year Treasury most of the year.
- **Curated Morpho vaults roughly cleared it on average**, but with much higher variance, and the premium depends entirely on the curator's choice of markets.
- **Tokenized Treasuries are a different product**: no credit risk on the underlying, but fees and lag mean you are paying for 24/7 transferability and composability, not earning a premium.

## 5. When DeFi lending does make sense

- **When you need on-chain liquidity anyway** (a treasury, a protocol, a market maker): the comparison is with holding idle stablecoins at 0%, not with bills.
- **In euphoric phases**, when leverage demand pushes utilisation and supply rates far above bills. Historically those are the periods when Aave clearly outperformed. They are also the periods when the risks are highest, so size accordingly.
- **Through risk-scored allocation.** This is the logic behind StableOpt (see Builds): score each venue on maturity, TVL stability, audits, oracle design, governance and incident history, and only allocate where the spread over bills pays for the score.

## Conclusion

In 2026 the largest DeFi lending market paid less than the US government most of the time while carrying more kinds of risk. That is not an argument against on-chain lending. It is an argument for pricing it like fixed income: start from the bill, add a premium for each risk, and only lend where the market pays for it.

## Sources

- Federal Reserve, FOMC statement and implementation note, 9 December 2026; StockAnalysis (Summary of Economic Projections).
- InsiderFinance (US Treasury par yields, 8 Dec 2026); Advisor Perspectives (Treasury snapshot, 11 Dec 2026).
- Trading Economics (Bund yields and ECB pricing, Sept-Nov 2026).
- Coin Metrics / Talos, "Stablecoins capturing on-chain yield", and coverage in CryptoSlate and TechFlow (Aave and Morpho vs 1-year Treasury, 2026).
- The Block, Tokenization Briefing, 10 December 2026 (Aave v3 USDC vs tokenized Treasury APY).
- Blockworks, "What drives the Aave-Morpho rate spread".

*Personal research. Not investment advice.*
