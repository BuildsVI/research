---
title: "Launchpad: From Idea to Live Token, With Full Control of the Liquidity"
tagline: "A private studio that designs the token's website with AI, ships it, launches the token and manages its liquidity from one screen."
section: crypto
status: Built
order: 0
chain: "Ethereum · Base · BNB Chain · Arbitrum"
stack: [Next.js, TypeScript, wagmi, viem, Solidity, Hardhat, Uniswap V2, PancakeSwap V2, GitHub API, Vercel API]
archive: /archive/launchpad/
repos:
  - { label: "Repo", name: "Launchpad-priv" }
---
## What it does

A single-user studio that takes a token from an idea to a live market. It runs on the owner's own accounts: an AI model (Anthropic, OpenAI or any compatible endpoint), GitHub, Vercel and a browser wallet. The server never holds a private key; every on-chain action is signed in the wallet.

| Step | What happens |
|---|---|
| **Design** | Describe the token and its website in a chat. The model proposes three visual directions, builds the chosen one and applies edits, with a live desktop and mobile preview. |
| **Ship** | One click creates or reuses a GitHub repo, pushes the site, deploys it on Vercel and searches, buys and attaches a domain. |
| **Contracts** | The three launch contracts are deployed once per chain from the wallet. Test on Sepolia first, then mainnet. |
| **Launch** | Name, supply, allocations, taxes, max wallet and the LP plan are set in one form, with a live preview of start price, market cap and price impact. |
| **Manage** | A token page with price, market cap, liquidity, holders, 24h volume, candles from on-chain swaps, recent trades and the liquidity controls. |

## The liquidity controls

Most launchpads hand you an LP token and stop there; locking or burning it means going to a third-party locker afterwards, in separate transactions. Here the liquidity is managed in the same place the token is launched:

- **At launch, in the same transaction.** The factory creates the token, creates the pool, adds liquidity and can **lock** and/or **burn** any share of the LP before anyone can trade. Nobody can pre-create the pair or snipe the gap between token creation and first liquidity.
- **Lock.** Any share of the free LP, for 7 days to 2 years or a custom date. Locks can only be **extended**, never shortened. The owner can withdraw only after the unlock date, and can transfer a lock to another wallet.
- **Burn.** Any share of the LP is sent to the dead address. That liquidity stays in the pool permanently.
- **Remove.** Takes back a share of the free LP, with slippage protection. Destructive actions need a second click to confirm.
- **Add.** Tops up the pool from the same screen.
- **Transparent split.** The token page shows, on-chain, how much of the LP is free, locked (with each unlock date) and burned.

## The contracts

The liquidity logic is not generated per token. Three fixed contracts are deployed once per chain and shared by every launch:

- **LaunchFactory.** Stateless and ownerless. Creates token and pool in one transaction, distributes allocations, and locks or burns LP at launch. It never keeps tokens, ETH or LP after the call.
- **LpLocker.** A minimal time-lock with no admin, no fees and no upgrade path.
- **LaunchToken.** Fixed supply, no mint, no pause, no blacklist. Optional buy and sell tax (capped at 5%) and max wallet. The owner can only **lower** taxes, remove limits, change the fee wallet or renounce; nobody can raise taxes or stop transfers.

Add, remove, lock and burn always go through the same standard calls against the Uniswap V2 (or PancakeSwap V2) router, the pair and the locker. The contracts have a Hardhat test suite, and an end-to-end script drives every connector against local mocks and a local chain.

The interface preview uses demo data on a local test network.
