---
title: "Can Strategy's STRC Perpetual Preferred Work On-Chain?"
date: 2026-06-22
section: crypto
summary: "How Strategy turns demand for yield into Bitcoin buying through STRC, and whether a native on-chain version could survive."
tags: [MSTR, STRC, Preferred equity, Tranching, DeFi]
---

## The short version

STRC is not a token. It is a Nasdaq-listed perpetual preferred issued by Strategy (formerly MicroStrategy). What crypto has built so far does not replicate it; it wraps it as collateral. I wanted to understand the mechanism well enough to decide whether a native on-chain version could work, and what would kill it.

My conclusion: the mechanism is sound when the junior side trades at a premium, and fragile when that premium disappears. Any on-chain copy has to be designed around the second case, not the first.

## 1. What STRC actually is

STRC ("Stretch") launched in July 2025. It is a perpetual preferred with a $100 par value and a variable cash dividend. There is no legal peg. The peg is behavioural, held in place by three levers:

1. **The dividend rate.** If the monthly VWAP sits below par, Strategy raises the rate (guidance was +25bp between $95 and $99, +50bp below $95). It launched at 9% and was around 11 to 11.5% annualised in June 2026.
2. **The ATM.** At or above $100, Strategy sells new shares at par. Below par, it does not sell. That creates a ceiling.
3. **Redemption at $101.** A practical cap on the upside.

It never matures, it cannot default in the debt sense because it is equity, and it ranks above common MSTR.

## 2. Why it works: the flywheel

When STRC trades at par with volume, Strategy issues it through the ATM and buys Bitcoin with the proceeds. Issuing preferred raises leverage, so it also runs the common ATM (when mNAV is above 1x) to keep the leverage ratio around 33%. In round numbers, each $1 of STRC ends up as roughly $3 of Bitcoin added to the treasury.

Structurally this is tranching. STRC holders get a relatively stable yield with low volatility. MSTR holders take everything else. The yield is funded by Saylor's bet that Bitcoin compounds at 20 to 30% a year: paying 11.5% for capital to buy an asset you expect to grow at 25% is rational inside that thesis.

**Why it is not UST/Anchor.** A fall in STRC does not force issuance, redemptions or dilution anywhere else in the system, and it does not touch Bitcoin. There is no death-spiral link like LUNA to UST. A lower STRC price also raises the effective yield, which attracts buyers instead of triggering panic.

## 3. The numbers (June 2026)

| | |
|---|---|
| BTC held | \~818,334 (\~$62bn+) |
| Debt + preferred par | under $18bn, i.e. >3x reserve coverage |
| STRC outstanding | \~$8.5bn, the largest preferred in the world by market value |
| Average daily volume | \~$375m (record day $1.6bn) |
| Price volatility | \~3% |
| Dividend buffer | \~28 months of payments in USD reserve |
| Annual dividends vs operating income | \~$1bn vs \~$480m |

The last line matters. The model never depended on paying dividends from operating cash. It depends on access to capital markets plus Bitcoin appreciation.

Two recent changes: in March 2026 Strategy announced a $21bn ATM on STRC and another $21bn on MSTR, and on 8 June shareholders approved moving STRC to semi-monthly dividends from 30 June, with the first payment on 15 July. The stated aim is lower volatility and a better Sharpe ratio.

## 4. How it is already tokenized on Ethereum

Three patterns are live:

- **Apyx (apxUSD / apyUSD).** The closest to what I had in mind. apxUSD is an overcollateralised (\~104%) synthetic dollar; apyUSD is an ERC-4626 vault that accrues the dividend yield, vested linearly over about 20 days. Users deposit USDC, an off-chain treasury buys STRC and T-bills, and dividends come back on-chain. Mint and redeem are whitelisted. Apyx was the largest STRC holder (\~$280m in May 2026).
- **Saturn Credit (USDat / sUSDat).** A T-bill-backed base with an opt-in tranche that adds STRC.
- **xStocks (STRC-x).** Straight 1:1 tokenization of the share.

On top of that, Pendle splits the yield, Morpho enables looping and Royco tranches apyUSD again. Only about 2.7% of STRC was tokenized on-chain.

**The failure mode has already happened.** On 4 June 2026 apxUSD fell to about $0.91 during a Bitcoin selloff to \~$63k. The collateral is preferred equity that moves with the market, not cash. That single data point tells you most of what you need to know.

## 5. A native version: what I would build

Wrapping the real STRC is unambiguously a security and needs custody, KYC and a legal wrapper. The alternative is to rebuild the mechanism natively, with ETH instead of BTC:

- **Senior token ($PAR)**: a par-targeting dollar, with a savings vault (ERC-4626) that receives the yield through linear vesting.
- **Junior token ($CORE)**: absorbs volatility, captures fees and acts as the registry under which every other contract is deployed.
- **Treasury**: holds ETH and deploys it to Aave, Morpho or liquid staking for a real base yield of roughly 3 to 5%.
- **Junior ATM**: when $CORE trades above its NAV, the protocol mints and sells a rate-limited amount and routes the proceeds to the treasury and to the senior dividend. This is the on-chain equivalent of Saylor's mNAV issuance.
- **Peg controller**: the same three levers as STRC (rate, issuance at par, redemption at par plus a small spread).

## 6. What would kill it

The variable part of the yield switches off exactly when $CORE's premium disappears, which is also when ETH is falling and the senior is under pressure. That is the Apyx event in a different costume. Three constraints are therefore non-negotiable:

1. **A dynamic cap on the dividend**, tied to what the treasury can actually pay.
2. **A real cash buffer**, sized in months of dividend obligations, not a percentage picked for marketing.
3. **A floating redemption value** instead of a hard peg: if the treasury is underwater, the senior takes a pro-rata loss after the junior is wiped out.

The line between STRC and Anchor is the source of the yield. With a real reserve and a documented appreciation bet, you have STRC. Without a reserve, promising a high yield, you have Anchor. The difference is in the design, not the marketing.

I later built this design as the ETHR/ETHX protocol (see Builds).

*Personal research, not investment advice. Regulatory note: a yield-bearing synthetic dollar has securities-law exposure in the EU/EEA, which is why some issuers exclude it.*
