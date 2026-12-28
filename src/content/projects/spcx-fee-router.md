---
title: "$SPCX: Token Fees Routed to a Perp Position"
tagline: "A token whose trading tax funds a leveraged SPCX position on Hyperliquid."
section: crypto
status: Built and self-audited
order: 4
chain: Ethereum · Arbitrum · Hyperliquid
stack: [Solidity, Foundry, TypeScript, AWS KMS, Terraform, Gnosis Safe, CCTP]
repos:
  - { label: "Contracts, executor, infra", name: "spcx-meme" }
---
## Mechanism

- 8% buy / 8% sell tax on an Ethereum ERC-20, swept by a TreasuryRouter that swaps to USDC and burns it through Circle CCTP.
- An off-chain executor runs a 5x long on SPCX-PERP on Hyperliquid.
- Realised profits are distributed pro-rata to holders via weekly Merkle snapshots.

## Infrastructure

- **Key management:** three AWS KMS keys (master, agent, keeper). Private keys never leave the HSM; the executor signs through KMS.
- **Infra as code:** Terraform for KMS, IAM and ECS; CloudTrail alarms on sensitive key operations.
- **Ownership:** contracts handed to a 2-of-3 Gnosis Safe.

## Process

Architecture notes, a threat model and a staged deploy script with verification between stages. All in docs/.

**Disclosed risks:** the token is not SpaceX stock and confers no rights; the perp can be liquidated; ~16% round-trip cost.
