# Starknet Contracts

## Contract Purpose

### `FROSTAccount`

Purpose:

- user smart account for Starknet
- validates secp256k1 FROST signatures instead of Stark-curve signatures
- exposes the standard account entrypoints required for Starknet account abstraction
- supports SRC9 outside execution so a sponsor can submit gas-paid flows on the user's behalf
- allows signer rotation through a self-call, which keeps key updates under account authorization

Role in PayMoney:

- represents the user's self-custodial wallet on Starknet
- enables batched and sponsored operations used by the wallet app
- gives PayMoney the same "smart account + delegated execution" model on Starknet that the app uses on EVM

### `PaymasterAccount`

Purpose:

- sponsor account built on OpenZeppelin account components
- stores Q128 fee-token exchange rates per accepted token
- supports SRC9 outside execution
- can be configured only by self-call, so rate updates stay under account control

Role in PayMoney:

- pays STRK for sponsored user transactions
- lets the broader PayMoney stack quote reimbursement in supported tokens such as USDC
- acts as the Starknet-side gas sponsorship primitive used by the Rust bridge and deployment scripts

### `FROSTSignerComponent`

Purpose:

- stores the aggregate FROST public key
- validates signature encoding
- computes the FROST challenge on-chain
- checks the secp256k1 verification equation

Role in PayMoney:

- is the cryptographic core behind `FROSTAccount`
- lets the mobile app and Rust signing stack use threshold signing off-chain while the account verifies the final aggregate signature on-chain

### FROST Challenge Module

Purpose:

- implements the FROST secp256k1 SHA-256 challenge derivation
- handles SEC1 compressed point encoding
- performs RFC 9380 `expand_message_xmd`
- reduces the resulting 48-byte value modulo the secp256k1 order

Role in PayMoney:

- guarantees the on-chain challenge matches the off-chain signing protocol
- keeps the signature scheme auditable instead of hiding challenge derivation off-chain

### FROST Verification Module

Purpose:

- verifies the core secp256k1 equation `z*G == R + c*PK`
- exposes both a generic verifier and a helper for tests that provide a pre-computed challenge

Role in PayMoney:

- gives Starknet-side final verification for the same FROST signatures the wallet produces off-chain

### Test ERC-20

Purpose:

- simple mintable ERC-20 used in tests and local dev flows

Role in PayMoney:

- supports local sponsored-transfer and token-flow testing
- not a production protocol contract

### Support Modules

Purpose:

- wire the package together
- expose generator constants and module boundaries

## Test Coverage

They cover:

- FROST signature verification with fixed vectors and fuzzing
- account signature validation behavior
- signer rotation rules
- SRC9 outside execution timestamp constraints
- paymaster fee-token configuration rules
- ERC-20 minting and supply invariants
- low-level secp256k1 point operations
