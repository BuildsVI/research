---
title: The Big Short ($SHORT)
tagline: "Token swap fees funding one leveraged S&P 500 short on Hyperliquid. Testnet experiment."
section: crypto
status: Testnet · research build
order: 8
chain: Robinhood Chain (testnet)
stack: [Solidity, Uniswap v4, Hyperliquid, Cross-chain bridging]
---
## What it is

A learning build designed to understand, as realistically as possible, how on-chain fee flows can fund an off-chain derivatives position. It was deliberately kept on testnet.

## Mechanism

- Swap fees from a Uniswap v4 pool are routed to a vault.
- **70%** funds one growing S&P 500 short on Hyperliquid; **30%** goes to a treasury for margin top-ups and discretionary holder rewards.
- Leverage band of **4x to 10x**, profits taken in chunks; the position is never fully closed.
- Fees are bridged automatically from Robinhood Chain to the Hyperliquid trading address; tracking via Hypurrscan plus an entries/closes chart.

## Design notes

An earlier long/short regime vault was dropped in favour of this simpler design, because the extra complexity added exploit surface without improving the economics.
