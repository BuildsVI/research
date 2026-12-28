---
title: RWA Protocol
tagline: "A two-tranche protocol on Robinhood Chain: a stable senior dollar and a junior token over tokenized equities."
section: crypto
status: Built and tested
order: 1
chain: Robinhood Chain (Arbitrum Orbit, chain id 4663)
stack: [Solidity, Foundry, Chainlink, ERC-4626, Spark Savings, Vanilla JS]
demo: https://www.rwaprotocol.tech
archive: /archive/rwa-protocol/
repos:
  - { label: "Contracts", name: "rwa-protocol" }
  - { label: "Website", name: "rwa-protocol-WEB" }
---
## Design

- **Senior: USDR.** A par-stable dollar backed by USDG. sUSDR is the ERC-4626 wrapper that captures the yield through linear, JIT-resistant vesting. Senior yield comes from Spark Savings USDG.
- **Junior: RWAX.** An equity-like NAV token backed by a basket of nine tokenized equities and ETFs (AAPL, TSLA, NVDA, MSFT, GOOGL, SPY, QQQ, SLV, SGOV), held through a StockBasketAdapter and priced by Chainlink.
- **Waterfall.** Senior holders are paid first. Junior absorbs NAV volatility in exchange for all the upside above what senior is owed.
- **ETH in, ETH out.** Buy, sell, deposit, redeem and stake all use native ETH. USDG is the internal accounting unit; the protocol converts through the deep WETH/USDG pool at roughly a basis point.

## Engineering

| | |
|---|---|
| Tests | 147/147 passing, plus 15 fork tests against live mainnet |
| External addresses | 49 automated checks against the live chain |
| Front-end | Dependency-free: hand-rolled Keccak-256 and ABI codec, reads batched through Multicall3, ABIs generated from compiled artifacts |
| Audit | Not audited |
