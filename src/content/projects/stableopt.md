---
title: StableOpt
tagline: "Risk-scored yield optimisation for stablecoins across Ethereum, Base and Arbitrum."
section: crypto
status: Built and tested
order: 3
chain: Ethereum · Base · Arbitrum
stack: [Solidity, Hardhat, Node.js, Python, Flask, scipy]
repos:
  - { label: "Contracts + engine", name: "stableopt-contracts" }
  - { label: "API + optimiser", name: "stableopt-api" }
---
## What it does

StableOpt scans DeFi lending and savings markets, scores each venue's risk, and reallocates stablecoins across three vault profiles (Conservative, Balanced, Aggressive) for a better risk-adjusted yield. It is non-custodial: users hold vault shares, and every rebalance is an on-chain transaction.

## Venues integrated

Aave V3, Morpho Blue, Moonwell, Sky sUSDS, Pendle PT, Apyx apyUSD, mStable mPT-sUSDe, Morpho mTBILL, YO yoUSD, Upshift upUSDC and GAIB sAID, through dedicated wrappers and adapters (MorphoLenderWrapper, PendlePTWrapper, ApyxWrapper, SkySavingsAdapter, …) and a LockedSleeveManager for venues with exit cooldowns.

## The optimiser

- **Risk model:** a weighted 0-100 score per protocol: maturity (20%), TVL stability (20%), audit status, oracle reliability, governance/admin-key risk and incident history (15% each). Vault profiles require minimum scores of 85, 70 and 55.
- **Allocation:** constrained optimisation with scipy, maximising yield subject to risk budget, per-venue caps and liquidity.
- **Operations:** multichain engine, rebalance execution and logging, health checks, guardrails and a Telegram alert bot.

Before every integration I verified pools on-chain (for example the Curve apxUSD/USDC pool, ~$25.5m TVL at the time) and documented the findings in the repo.
