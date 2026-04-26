<img width="1500" height="500" alt="baseguard_banner" src="https://github.com/user-attachments/assets/03cb256b-d8ae-447e-9a9e-673cb4e30e0d" />

# 🛡️ BaseGuard VPN

**Don't trust. Verify on Base.**

BaseGuard is the first VPN protocol with **verifiable privacy** native to the Base ecosystem: pay-as-you-go, fully open source, and cryptographically proven on-chain to keep no logs.

---

## 🧾 What is "BaseGuard"?

BaseGuard is a **Base-native Verifiable Encrypted Internet Layer**: a trustless VPN protocol where privacy isn't promised, it's proven on the Base L2.

Every VPN claims "no logs." None of them prove it. The server side is a black box. Even open-source VPNs can't prove they're actually running the published code. BaseGuard solves this by running VPN nodes inside hardware-sealed enclaves (TEEs) and verifying their integrity directly on Base.

Whether you're:

- Tired of trusting VPN marketing claims
- Looking for verifiable, cryptographic privacy guarantees on Base
- Wanting to pay only for what you use: no subscriptions, no accounts

→ BaseGuard runs your VPN inside hardware-sealed enclaves, generates an attestation of the exact running code, and verifies it on Base.

No trust required. No logs possible. Just internet privacy the way it should be: **verifiable, permissionless, and native to Base.**

---

## ⚙️ How It Works

### 🔐 Trustless VPN with TEE Attestation

We forked WireGuard and extended it to be Base-native:

- **Zero-state server**: runs in Rust inside a TEE enclave, holding no logs, no IPs, nothing on disk
- **Hardware Attestation**: the TEE measures the exact code and signs a hardware quote
- **On-chain Verification**: A verifier contract on Base validates the hardware quote, ensuring the node is running the untampered protocol

### 💸 Pay-Per-Use with Base USDC

No subscriptions. No accounts. Use your **Coinbase Smart Wallet**:

- **Off-chain payment authorizations**: users sign via EIP-3009 (USDC TransferWithAuthorization)
- **Native Base USDC**: pay-as-you-go with the most liquid stablecoin on Base
- **Zero friction**: no gas required for users, just connect and pay for the bandwidth you consume

### 🌐 Discovery with Basenames

Every attested VPN node registers using **Basenames** (Base ENS) with on-chain metadata:

- **Endpoint & WireGuard Key**: packed into the BaseGuard Registry on Base
- **Client resolution**: resolve the Basename and connect directly
- **Decentralized Node List**: fully on-chain discovery, anyone can deploy a node

### 🧬 Human-Only Servers with World ID

Dedicated IPs where every connected user is verified as human via World ID:

- ✅ Zero-knowledge proof of personhood
- ✅ Whitelisted IPs to eliminate captchas and rate limits
- ✅ Integrated directly into the BaseGuard connection flow

---

Privacy shouldn't be a promise. It should be a **proof on Base.**

**Built for Base Ecosystem 2026**
