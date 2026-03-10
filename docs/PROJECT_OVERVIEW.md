# PayMoney Overview

This document adapts the broader PayMoney product framing to explain the larger system and where this Starknet repository fits.

## Product Summary

PayMoney is a privacy-preserving, self-custodial payments product that combines:

- smart-account wallets
- sponsored transactions
- multi-network asset management
- private offer discovery and negotiation
- peer-to-peer FROST signing groups
- cryptographic proof systems for fiat payment verification
- on-chain privacy primitives

The broader goal is to let users move between crypto and fiat without handing custody to a centralized exchange and without exposing more payment data than necessary.

## Core Principles

### Privacy by design

The product is built around selective disclosure. In the full PayMoney design, a user proves that a fiat payment happened while revealing only the fields required to settle the trade, not their entire banking history.

For on-chain privacy, the direction is based on [Aletheia](https://github.com/neotheprogramist/aletheia).

### Trust-minimized settlement

PayMoney is designed so users rely on smart contracts, signature verification, and cryptographic proofs instead of support staff or manual arbitration.

### Self-custody

Users hold their own keys. Smart accounts add recovery, batching, and gas sponsorship without giving a company direct control over user funds.

The signing model is also designed to avoid central coordination bottlenecks. Devices form FROST groups and generate signatures together over peer-to-peer connections rather than relying on a relay server as a permanent control point.

## System Layers

The wider project spans five layers:

- user interface: Flutter app for wallet, offers, transfers, and settings
- application logic: state management, trade flows, network management, validation
- networking: peer-to-peer offer discovery and transport
- security: FROST signing, key material handling, secure storage, account abstraction
- cryptography: proof generation and verification, signature schemes, calldata building
- blockchain execution: EVM and Starknet smart contracts plus supporting infrastructure

The networking stack uses `libp2p` and `OpenMLS` so offers can propagate across peers with authenticated group messaging.

The same `libp2p` layer is used to form FROST signer groups and coordinate multi-device signing ceremonies.

The design goal is to remove a relay server as a single point of failure and let devices establish direct QUIC connections whenever possible.

As a concrete example of related `libp2p` work, we also built [Punchgate](https://github.com/neotheprogramist/punchgate), which enables SSH access to peers behind NAT.

## Broad PayMoney Flow

At the product level, the intended trade flow is:

1. a maker locks crypto into on-chain settlement logic
2. a taker sends fiat through a supported rail such as Revolut
3. the taker generates a privacy-preserving proof of payment
4. on-chain logic verifies the proof and releases funds automatically, or refunds on timeout

That trust-minimized trade flow is the product vision described in the original PayMoney documentation.

## Where Starknet Contracts Fit

This repository does not currently implement the entire marketplace or fiat-proof settlement layer. It implements the Starknet wallet infrastructure that the larger product depends on.

The Starknet contracts in this repo provide:

- the user's Starknet smart account via `FROSTAccount`
- on-chain verification of aggregate FROST signatures
- sponsor-friendly outside execution via SRC9
- a Starknet paymaster-style sponsor account with fee-token pricing
- local test tokens and developer deployment configuration

In practical terms, these contracts support the parts of PayMoney that need:

- wallet creation and counterfactual address derivation
- transaction validation on Starknet
- sponsored transfers where a dedicated sponsor pays STRK and collects fee tokens
- integration with the mobile app and Rust bridge for balances, nonces, fee estimation, deployment, and transfer submission

## Relationship To The Main PayMoney Repository

The broader PayMoney project includes:

- Flutter mobile application code
- Rust FFI and Starknet/EVM client logic
- EVM smart contracts for the same wallet/paymaster model
- deployment and recovery automation
- integration tests that exercise local EVM and Starknet environments together

This repository isolates the Starknet contracts so they can be audited, shared, and iterated on independently for open-source and hackathon work.

## Scope Notes

To keep the open-source repo accurate:

- this repo is best described as the Starknet account-abstraction and sponsorship layer of PayMoney
- the privacy-preserving fiat proof, private offer gossip layer, and escrow marketplace story belong to the whole PayMoney product, not just this contract package
- any public presentation should make that distinction explicit
