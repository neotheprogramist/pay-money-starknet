# PayMoney Starknet

Open-source Starknet account abstraction and sponsorship layer for PayMoney.

## What PayMoney Is

PayMoney is a self-custodial payments product built around two ideas:

- modern smart-account wallets with gas sponsorship and stronger signing models
- trust-minimized crypto and fiat payment flows backed by cryptography instead of platform custody

In the broader product, PayMoney combines smart accounts, sponsored transactions, multi-network wallet support, private offer discovery, and privacy-preserving settlement.

The networking layer uses `libp2p` and `OpenMLS` for secure peer-to-peer coordination. That includes the offers gossip protocol and FROST signer groups, where multiple devices coordinate to produce signatures together instead of depending on a central relay.

The goal is to remove a relay server as a single point of failure and use `libp2p` to let devices establish direct QUIC connections whenever possible.

As a concrete example of prior `libp2p` networking work, we also built [Punchgate](https://github.com/neotheprogramist/punchgate), a project that enables SSH access to peers behind NAT.

The on-chain privacy direction is based on [Aletheia](https://github.com/neotheprogramist/aletheia).

## Where Starknet Fits

This repository covers the Starknet wallet and sponsorship layer of PayMoney.

- `FROSTAccount` is the user smart account on Starknet.
- `PaymasterAccount` is the sponsor account that can price fee-token reimbursement for sponsored flows.
- The FROST verification modules let the account validate secp256k1-based threshold signatures on-chain.
- The app and Rust bridge use these contracts for account deployment, sponsored transfers, nonce handling, token balance reads, and fee quoting.

These contracts are part of PayMoney's blockchain and security layers. They are not the TLSN proof system or the P2P escrow/marketplace layer themselves.

## Quick Start

```bash
scarb build
snforge test
```
