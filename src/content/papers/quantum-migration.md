---
title: "Post-Quantum Cryptography: Why Companies Need to Migrate Now"
date: 2026-12-16
section: tech
summary: "The cost of breaking today's cryptography has collapsed. The real deadline is how long it takes to replace it."
tags: [Quantum computing, Post-quantum cryptography, NIST, Cybersecurity, Bitcoin]
---

## The short version

Almost everything secure that a company or a person does online rests on two kinds of public-key cryptography: RSA and elliptic curves. A large enough quantum computer running Shor's algorithm breaks both. The machine does not exist yet. But the estimated size of that machine has collapsed, regulators have published retirement dates, and the replacement has to reach every server, card, car, router, firmware image and wallet. That migration, not the physics, is the binding constraint.

## 1. The estimate moved faster than the hardware

| Date | Estimate to break RSA-2048 | Source |
|---|---|---|
| 2019 | \~20 million noisy qubits, \~8 hours | Gidney and Ekerå |
| May 2025 | **under 1 million** noisy qubits, under a week | Gidney (Google Quantum AI) |
| Feb 2026 | under 100,000 physical qubits (qLDPC codes) | Iceberg Quantum, "Pinnacle" architecture |
| Mar 2026 | \~10,000 reconfigurable neutral atoms, much longer runtime | Cain et al. |
| Oct 2026 | **22,593 cat qubits, 3.14 days** | Alice & Bob (IACR ePrint) |

The same Alice & Bob paper puts the elliptic-curve problem behind most signatures (ECDLP-256) at **29,588 qubits and 61.8 minutes**. In November, two groups using AI-assisted circuit search pushed the RSA-2048 gate count below a billion Toffoli gates.

Two caveats keep this honest. These are resource estimates under specific error-rate assumptions, and nobody can build those qubits yet. And estimates are not timelines. But a twentyfold reduction from algorithm and error-correction work alone, before any hardware breakthrough, is the clearest signal that waiting for "the year it happens" is the wrong plan.

## 2. Why it matters before Q-Day: harvest now, decrypt later

Encrypted traffic recorded today can be decrypted later. Anything that has to stay confidential for ten years or more (health records, M&A files, state secrets, source code, private keys, genome data) is already exposed if it travels over classical key exchange. Signatures are different: a forged signature only matters once a machine exists, but the systems that verify signatures (firmware, certificates, payment cards, cars) live for decades and are the slowest to replace.

## 3. The deadlines are now written down

- **United States.** NIST published the final IR 8547 on 27 October 2026: quantum-vulnerable public-key algorithms are **deprecated after 2030 and disallowed after 2035**. The final version also pulls RSA-3072, P-256 and Ed25519 into the 2030 deprecation, which the 2024 draft had left alone. Under Executive Order 14412, federal high-value systems need post-quantum key establishment by **31 December 2030** and post-quantum signatures by 31 December 2031. Gartner advises treating 2029 as the operational deadline.
- **European Union.** The coordinated roadmap adopted in June 2025 asks every member state to **start the transition by the end of 2026** and to move high-risk use cases and critical infrastructure **by the end of 2030 at the latest**.
- **The replacements exist.** FIPS 203 (ML-KEM) for key establishment and FIPS 204/205 (ML-DSA, SLH-DSA) for signatures.

Because NIST algorithms are used worldwide, a US federal deadline becomes a global supplier requirement. A Spanish bank, a German carmaker or a Japanese chip supplier selling into a US federal supply chain inherits the date.

## 4. Where the migration is easy, and where it is not

**The easy part is mostly done.** Key exchange in TLS can be upgraded in hybrid mode (classical plus ML-KEM) without breaking anything. Cloudflare reports that post-quantum client support grew from under 3% at the start of 2024 to over 60% by February 2026, and that about 70% of browser traffic reaching its network now uses hybrid ML-KEM.

**The hard part is everything behind it.** Only about **15%** of the origin servers Cloudflare connects to support hybrid ML-KEM. The browser is protected; the company's own server often is not. And beyond TLS:

| Layer | Why it is slow |
|---|---|
| PKI and certificates | Post-quantum signatures are much larger; chains, handshakes and constrained devices feel it |
| HSMs, smart cards, payment cards | Hardware has to be replaced or re-certified |
| Firmware and code signing | The root of trust is burned into devices that live 10-20 years |
| Industrial / IoT / automotive | Long lifecycles, no remote update path |
| VPN / IPsec | Possible now (vendors are shipping hybrid ML-KEM) but must be enabled |
| Legacy core systems (banking, insurance, government) | Cryptography is hard-coded and undocumented |

The biggest practical problem is not choosing an algorithm. It is that most organisations do not know where their cryptography is.

## 5. What it means for businesses

1. **Inventory first.** Build a cryptographic bill of materials: every protocol, library, certificate, key, HSM and vendor dependency. You cannot migrate what you cannot see.
2. **Classify data by shelf life.** Anything that must stay secret past \~2035 is a harvest-now target today and goes first.
3. **Turn on hybrid key exchange everywhere it is already supported** (TLS, VPN, internal service mesh). It is cheap and immediately cuts harvest-now exposure.
4. **Demand crypto-agility from vendors.** Put PQC support and a roadmap into procurement contracts now. Every new device bought with a classical-only root of trust is a device you will replace early.
5. **Budget it as a multi-year programme**, like Y2K or the move to the cloud, not as a patch.

There is also a cost-of-capital angle. Insurers, auditors and regulators will start asking for PQC readiness the same way they ask about ransomware controls. Companies that cannot answer will pay for it in premiums and in procurement.

## 6. What it means for people

For most individuals, most of the migration will be invisible: browsers, phones and messaging apps update themselves, and the largest of them already use hybrid post-quantum key exchange. The exceptions are the things that do not update on their own:

- **Old devices and routers** that no longer receive updates.
- **Long-lived secrets** you control yourself: encrypted archives, password-manager exports, backup keys.
- **Self-custodied crypto assets.** This is the one area where individuals have to act personally.

## 7. A case study in migration difficulty: Bitcoin

Bitcoin shows the problem in its purest form, because there is no central party that can rotate keys for users.

- Glassnode estimated in May 2026 that **6.04 million BTC (30.2% of supply)** sat in addresses with exposed public keys: 1.92M structurally (early P2PK outputs, legacy multisig, Taproot key paths) and 4.12M operationally, mostly through address reuse. About 1.66M of the exposed coins were exchange-related.
- Binance Research, using Glassnode data as of 10 November, put the figure at **7.12 million BTC (35.4%)**, still concluding that the threat is not imminent.
- The proposed fixes (BIP-360's Pay-to-Merkle-Root output and BIP-361) are being prepared as drafts targeted for the end of January 2027. Even after a soft fork, every holder has to move their coins to new outputs, and coins whose owners are gone (including an estimated \~1.1M attributed to Satoshi) cannot move at all. That leaves a governance problem no cryptographer can solve: freeze them, or let the first quantum attacker take them.

The market already reacted to the theme once: a wallet-security scare tied to post-quantum concerns was one of the drivers of Bitcoin's selloff in the first week of December 2026.

For an individual holder the practical rule today is simple: do not reuse addresses, prefer output types that do not expose the public key before spending, and plan to move funds once a post-quantum output type is activated.

## Conclusion

Quantum computing is usually discussed as a physics race. For businesses and households it is an infrastructure replacement project with a regulatory deadline, a long tail of hardware that does not update, and data that is already being collected. The organisations that will handle it well are the ones that start with an inventory in 2027, not the ones waiting for a headline that a machine has been built.

## Sources

- Gidney, "How to factor 2048 bit RSA integers with less than a million noisy qubits", arXiv:2505.15917 (May 2025).
- PostQuantum.com coverage of the 2026 resource estimates (Pinnacle, neutral atoms, AI-assisted circuits); Alice & Bob, "Shor's algorithm compiled on cat qubits" (IACR ePrint, Oct 2026), via The Quantum Insider and HPCwire.
- NIST IR 8547 (final, 27 Oct 2026), via Help Net Security, PostQuantum.com and Encryption Consulting; Sectigo (Gartner guidance).
- European Commission, Coordinated Implementation Roadmap for the transition to PQC (June 2025).
- Cloudflare blog and Radar (post-quantum adoption, Feb 2026).
- Glassnode, "Measuring Bitcoin's Quantum-Exposed Supply" (May 2026); Binance Research via Crypto Briefing (Nov 2026); Cointelegraph and Decrypt on BIP-360.
- AlphaMaven / Bitcoin Foundation and Mudrex (December 2026 selloff drivers).

*Personal research. Not investment or security advice.*
