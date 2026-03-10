use openzeppelin_interfaces::account::accounts::{ISRC6Dispatcher, ISRC6DispatcherTrait};
use openzeppelin_interfaces::introspection::{ISRC5Dispatcher, ISRC5DispatcherTrait, ISRC5_ID};
use snforge_std::start_cheat_caller_address_global;
use super::test_helpers::{TEST_MESSAGE_HASH, deploy_account, make_signature};

const ROTATED_PUBKEY_X: u256 = 0x79be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798;
const ROTATED_PUBKEY_Y: u256 = 0x483ada7726a3c4655da4fbfc0e1108a8fd17b448a68554199c47d08ffb10d4b8;

#[test]
fn test_deploy_stores_pubkey() {
    let address = deploy_account();
    let dispatcher = ISRC6Dispatcher { contract_address: address };

    // Valid signature should return VALIDATED
    let result = dispatcher.is_valid_signature(TEST_MESSAGE_HASH, make_signature());
    assert!(result == starknet::VALIDATED, "Valid FROST signature should return VALIDATED");
}

#[test]
fn test_is_valid_signature_rejects_wrong_message() {
    let address = deploy_account();
    let dispatcher = ISRC6Dispatcher { contract_address: address };

    let result = dispatcher.is_valid_signature(0xDEADBEEF, make_signature());
    assert!(result == 0, "Wrong message should return 0");
}

#[test]
fn test_is_valid_signature_rejects_wrong_signature() {
    let address = deploy_account();
    let dispatcher = ISRC6Dispatcher { contract_address: address };

    let bad_sig = array![0, 0, 0, 0, 0, 0];
    let result = dispatcher.is_valid_signature(TEST_MESSAGE_HASH, bad_sig);
    assert!(result == 0, "Wrong signature should return 0");
}

#[test]
fn test_is_valid_signature_rejects_bad_length() {
    let address = deploy_account();
    let dispatcher = ISRC6Dispatcher { contract_address: address };

    let short_sig = array![1, 2, 3];
    let result = dispatcher.is_valid_signature(TEST_MESSAGE_HASH, short_sig);
    assert!(result == 0, "Short signature should return 0");
}

// Property: any random message hash (different from the signed one) must be rejected
#[test]
#[fuzzer(runs: 256)]
fn fuzz_wrong_message_always_rejects(random_msg: felt252) {
    if random_msg == TEST_MESSAGE_HASH {
        return;
    }
    let address = deploy_account();
    let dispatcher = ISRC6Dispatcher { contract_address: address };

    let result = dispatcher.is_valid_signature(random_msg, make_signature());
    assert!(result == 0, "Random message must be rejected");
}

// Property: any random 6-element signature (different from valid) must be rejected
#[test]
#[fuzzer(runs: 256)]
fn fuzz_random_signature_always_rejects(
    s0: felt252, s1: felt252, s2: felt252, s3: felt252, s4: felt252, s5: felt252,
) {
    let address = deploy_account();
    let dispatcher = ISRC6Dispatcher { contract_address: address };

    let sig = array![s0, s1, s2, s3, s4, s5];
    let result = dispatcher.is_valid_signature(TEST_MESSAGE_HASH, sig);
    // The probability of randomly hitting the valid signature is negligible (~2^-1536)
    assert!(result == 0, "Random signature must be rejected");
}

#[test]
#[should_panic(expected: 'Account: invalid caller')]
fn test_rotate_signer_rejects_non_self_caller() {
    let address = deploy_account();
    let dispatcher = IFROSTAccountManagementDispatcher { contract_address: address };
    dispatcher.rotate_signer(ROTATED_PUBKEY_X, ROTATED_PUBKEY_Y);
}

#[test]
fn test_rotate_signer_changes_verification_key() {
    let address = deploy_account();
    let src6 = ISRC6Dispatcher { contract_address: address };
    let manage = IFROSTAccountManagementDispatcher { contract_address: address };

    let before = src6.is_valid_signature(TEST_MESSAGE_HASH, make_signature());
    assert!(before == starknet::VALIDATED, "Fixture signature must be valid before rotation");

    start_cheat_caller_address_global(address);
    manage.rotate_signer(ROTATED_PUBKEY_X, ROTATED_PUBKEY_Y);

    let after = src6.is_valid_signature(TEST_MESSAGE_HASH, make_signature());
    assert!(after == 0, "Fixture signature must be invalid after rotation");
}

#[test]
fn test_supports_src6_interface() {
    let address = deploy_account();
    let dispatcher = ISRC5Dispatcher { contract_address: address };

    let src6_id: felt252 = 0x2ceccef7f994940b3962a6c67e0ba4fcd37df7d131417c604f91e03caecc1cd;
    assert!(dispatcher.supports_interface(src6_id), "Should support ISRC6 interface");
    assert!(dispatcher.supports_interface(ISRC5_ID), "Should support ISRC5 interface");
}

#[starknet::interface]
trait IFROSTAccountManagement<TContractState> {
    fn rotate_signer(ref self: TContractState, pubkey_x: u256, pubkey_y: u256);
}
