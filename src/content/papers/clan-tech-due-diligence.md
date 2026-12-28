---
title: "clan.tech Due Diligence: Reading the Contracts Behind a New Launch"
date: 2026-08-27
section: crypto
summary: "Reading a new SocialFi protocol from its code, API and contracts instead of its marketing."
tags: [Due diligence, On-chain analysis, SocialFi, Robinhood Chain]
---

## Why this note

New launches on new chains get priced on narrative before anyone reads the code. I wanted a repeatable way to check what a protocol actually does, using only public sources: the site's own static files, its API and the chain.

## Method

1. **Front-end bundle.** Downloaded the Next.js static chunks and searched them for configuration, copy and contract references.
2. **The protocol's own API.** The leaderboard endpoint returns the clans, territory, claims, keys and, importantly, a dataSource and scrapedAt field.
3. **Direct contract reads.** eth_call against the main market contract through the site's RPC proxy, decoding fee constants and reserves with keccak-derived selectors. quoteBuy returns base price, protocol fee, clan fee and total cost.
4. **Market data.** DexScreener and CoinGecko for the token.

## What it is

A friend.tech-style clone on Robinhood Chain. It tokenises "trading clan" leaderboards scraped from third-party sources (FOMO / pump.fun) into keys priced on a bonding curve, with a territorial world map as the game layer.

## What the chain and the API said

| Item | Observation (27 Aug 2026) |
|---|---|
| Fees per trade | 3.5% protocol + 3.5% clan = **7%** (PROTOCOL_FEE_BIPS=350, CLAN_FEE_BIPS=350) |
| Round-trip cost | **\~14%** before price impact |
| Leaderboard data | Frozen for close to six days (dataSource showed the bootstrap state) |
| Clans claimed | 6 of 101 |
| Protocol TVL | \~**$15,000** |
| Token market cap | \~**$2.7m** |
| Token utility found in the code | None identified |

Market cap over protocol value was roughly **180x**.

## Assessment

- **Fee friction.** A 14% round trip makes this zero-sum minus fees. Early key buyers profit only if enough later buyers arrive, which is the friend.tech dynamic. Its history is the base case.
- **Third-party data dependency.** The core product is someone else's leaderboard. When the scraper stops, the product stops, and it had stopped.
- **Thin liquidity and single-chain concentration** on a new L2.
- **The token is priced on the narrative, not the protocol.** Nothing in the code connected token holders to protocol revenue.

## What I took from it

Reading a project from its bundle, API and contracts takes an afternoon and answers most of the questions that matter: where the fees go, whether the data is live, how much value is actually locked, and whether the token is wired to any of it. I now do this before looking at a chart.

*Personal research based on public data at the time of writing. Not investment advice and not a statement about anyone's intent.*
