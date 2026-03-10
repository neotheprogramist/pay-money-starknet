use openzeppelin_interfaces::introspection::{ISRC5Dispatcher, ISRC5DispatcherTrait};
use openzeppelin_interfaces::src9::{
    ISRC9_V2Dispatcher, ISRC9_V2DispatcherTrait, ISRC9_V2_ID, OutsideExecution,
};
use snforge_std::start_cheat_block_timestamp_global;
use super::test_helpers::deploy_account;

/// 'ANY_CALLER' as felt252 -- bypasses the caller check in SRC9.
fn any_caller() -> starknet::ContractAddress {
    'ANY_CALLER'.try_into().unwrap()
}

fn dummy_signature() -> Span<felt252> {
    array![0, 0, 0, 0, 0, 0].span()
}

#[test]
fn test_supports_src9_v2_interface() {
    let address = deploy_account();
    let dispatcher = ISRC5Dispatcher { contract_address: address };

    assert!(dispatcher.supports_interface(ISRC9_V2_ID), "Should support ISRC9_V2 interface");
}

#[test]
fn test_fresh_nonce_is_valid() {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    let is_valid = dispatcher.is_valid_outside_execution_nonce(42);
    assert!(is_valid, "Fresh nonce should be valid");
}

#[test]
fn test_multiple_fresh_nonces_are_valid() {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    assert!(dispatcher.is_valid_outside_execution_nonce(0), "Nonce 0 should be valid");
    assert!(dispatcher.is_valid_outside_execution_nonce(1), "Nonce 1 should be valid");
    assert!(
        dispatcher.is_valid_outside_execution_nonce(0xDEADBEEF), "Nonce 0xDEADBEEF should be valid",
    );
}

// Timestamp validation tests:
// OZ SRC9Component checks `execute_after < now` and `now < execute_before` BEFORE
// signature validation (src9.cairo lines 92-94). This lets us test timestamp rejection
// without generating valid FROST signatures.

#[test]
#[should_panic(expected: 'SRC9: now >= execute_before')]
fn test_rejects_expired_timestamp() {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    start_cheat_block_timestamp_global(1000);

    // execute_before = 500 (in the past) -> fails at timestamp check
    let sig = dummy_signature();
    let outside_execution = OutsideExecution {
        caller: any_caller(),
        nonce: 1,
        execute_after: 0,
        execute_before: 500,
        calls: array![].span(),
    };

    dispatcher.execute_from_outside_v2(outside_execution, sig);
}

#[test]
#[should_panic(expected: 'SRC9: now <= execute_after')]
fn test_rejects_too_early_timestamp() {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    start_cheat_block_timestamp_global(1000);

    // execute_after = 2000 (in the future) -> fails at timestamp check
    let sig = dummy_signature();
    let outside_execution = OutsideExecution {
        caller: any_caller(),
        nonce: 1,
        execute_after: 2000,
        execute_before: 3000,
        calls: array![].span(),
    };

    dispatcher.execute_from_outside_v2(outside_execution, sig);
}

#[test]
#[should_panic(expected: 'SRC9: now >= execute_before')]
fn test_rejects_execute_before_equals_now() {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    start_cheat_block_timestamp_global(1000);

    // execute_before = now (boundary: not strictly greater) -> fails
    let sig = dummy_signature();
    let outside_execution = OutsideExecution {
        caller: any_caller(),
        nonce: 1,
        execute_after: 0,
        execute_before: 1000,
        calls: array![].span(),
    };

    dispatcher.execute_from_outside_v2(outside_execution, sig);
}

#[test]
#[should_panic(expected: 'SRC9: now <= execute_after')]
fn test_rejects_execute_after_equals_now() {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    start_cheat_block_timestamp_global(1000);

    // execute_after = now (boundary: not strictly less) -> fails
    let sig = dummy_signature();
    let outside_execution = OutsideExecution {
        caller: any_caller(),
        nonce: 1,
        execute_after: 1000,
        execute_before: 2000,
        calls: array![].span(),
    };

    dispatcher.execute_from_outside_v2(outside_execution, sig);
}

// Property: any nonce is valid on a fresh (never-executed) account
#[test]
#[fuzzer(runs: 256)]
fn fuzz_any_fresh_nonce_is_valid(nonce: felt252) {
    let address = deploy_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    let is_valid = dispatcher.is_valid_outside_execution_nonce(nonce);
    assert!(is_valid, "Any fresh nonce must be valid on a new account");
}
// Note: Nonce replay testing requires valid FROST signatures for the OutsideExecution hash.
// Starknet reverts all storage changes on panic, so a failed signature validation does NOT
// consume the nonce. Full nonce replay tests live in the Rust integration test suite where
// cross-language FROST signing is available.


