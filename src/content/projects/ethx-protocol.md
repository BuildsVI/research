---
title: "ETHR / ETHX: An On-Chain Perpetual Preferred"
tagline: "The STRC mechanism rebuilt natively on Ethereum, with ETH as collateral."
section: crypto
status: Built and tested
order: 2
chain: Ethereum
stack: [Solidity, Foundry, Hardhat, ERC-4626, ERC20Votes, Factory pattern]
demo: https://ethx-protocol.vercel.app
archive: /archive/ethx-protocol/
repos:
  - { label: "Contracts + web", name: "ethx-protocol" }
---
This is the build that came out of my research note on Strategy's STRC (see Papers).

## Architecture

- **ETHR (senior):** par-targeting, not par-guaranteed. If the treasury is ever underwater, redemption value floats down pro-rata and seniors share the loss only after the junior is wiped out.
- **sETHR:** ERC-4626 savings vault that receives a dynamic, on-chain dividend.
- **ETHX (junior + hub):** ERC20Votes token and the canonical registry under which every module is deployed through a ProtocolFactory and per-module deployers.
- **Engine:** JuniorATM (issues junior when it trades above NAV and routes proceeds to the treasury and the senior dividend), PegController (rate, issuance at par, redemption levers) and YieldDistributor (capped dividend with linear vesting).
- **Treasury + StrategicReserve:** WETH collateral deployed to yield venues through adapters, with a cash Buffer sized in months of dividend obligations.
- **Periphery:** staking, zappers, fee splitter, issuer and liquidity manager.

## Design constraints I enforced

1. A dynamic cap on the dividend tied to what the treasury can pay.
2. A real buffer, not a marketing percentage.
3. A floating redemption value instead of a hard peg.

Docs in the repo cover architecture, yield design, governance and emergency procedures.
