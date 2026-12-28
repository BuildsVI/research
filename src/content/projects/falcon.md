---
title: "Falcon: EVM Wallets Trading on Algorand"
tagline: "A swap site to trade an Algorand asset from MetaMask with a single signature."
section: crypto
status: Built
order: 6
chain: Algorand
stack: [Next.js, TypeScript, Algorand xChain Accounts, use-wallet, Haystack Router, Tinyman v2]
demo: https://www.post-quantum.systems
archive: /archive/falcon/
repos:
  - { label: "Website", name: "Falcon-Launch" }
---
## The interesting part

Most Algorand dApps only talk to Algorand wallets. This site also accepts **any EVM wallet** through Algorand **xChain Accounts**: the EVM address controls a deterministic Algorand account, and each Algorand transaction is approved with a single EIP-712 signature.

| Flow | Path | Signatures |
|---|---|---|
| Swap | ALGO/USDC ⇄ FALCON via Haystack Router → Tinyman v2, opt-in included | 1 |
| ETH → Buy | ETH → SideShift → ALGO on the user's xChain account → FALCON | 2 |
| ETH → Sell | FALCON → ALGO → SideShift → ETH back to the EVM wallet | 2 |

ETH orders persist per EVM address and resume after a reload. A stats endpoint reads price, FDV, liquidity, holders, LP-burn status and asset roles on-chain, cached for 15 seconds. Verification scripts check the cross-chain signing, swap path, LP lock and burn.
