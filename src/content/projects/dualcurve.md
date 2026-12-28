---
title: DualCurve
tagline: "A Uniswap v4 hook that pays a share of every trade back to long-term holders."
section: crypto
status: Front-end built
order: 5
chain: Robinhood Chain · Uniswap v4
demo: https://www.dualcurve.tech
archive: /archive/dualcurve/
stack: [Uniswap v4 hooks, Next.js, TypeScript, wagmi, viem, RainbowKit, Tailwind]
repos:
  - { label: "App (Next.js)", name: "dualcurve-frontend" }
  - { label: "Protocol site", name: "dualcurve-robinhood" }
---
## Mechanism

A Uniswap v4 hook takes 5% of the ETH leg of every trade and routes it into two curves:

- **SmallCurve:** pays the top 100 holders each time 5 ETH accumulates (push distribution).
- **LargeCurve:** opens a Merkle claim round for the top 20 holders each time 500 ETH accumulates (pull distribution).

No treasury, no emissions and no governance token: the only flow is from traders to the holders who stay.

## Front-end

The Next.js app exposes the buy flow, both curve panels, rounds, holder rankings, system parameters and each wallet's position, with a network guard and transaction states. A separate static protocol site presents the design.
