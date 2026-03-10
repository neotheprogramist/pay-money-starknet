use openzeppelin_interfaces::account::accounts::ISRC6_ID;
use openzeppelin_interfaces::introspection::{ISRC5Dispatcher, ISRC5DispatcherTrait};
use openzeppelin_interfaces::src9::{ISRC9_V2Dispatcher, ISRC9_V2DispatcherTrait, ISRC9_V2_ID};
use snforge_std::start_cheat_caller_address_global;
use super::test_helpers::deploy_paymaster_account;

#[test]
fn test_supports_src6_and_src9_interfaces() {
    let address = deploy_paymaster_account();
    let dispatcher = ISRC5Dispatcher { contract_address: address };

    assert!(dispatcher.supports_interface(ISRC6_ID), "Should support ISRC6 interface");
    assert!(dispatcher.supports_interface(ISRC9_V2_ID), "Should support ISRC9 interface");
}

#[test]
fn test_fresh_outside_execution_nonce_is_valid() {
    let address = deploy_paymaster_account();
    let dispatcher = ISRC9_V2Dispatcher { contract_address: address };

    assert!(dispatcher.is_valid_outside_execution_nonce(0), "Nonce 0 should be valid");
    assert!(dispatcher.is_valid_outside_execution_nonce(42), "Nonce 42 should be valid");
}

#[starknet::interface]
trait IPaymasterAccountConfig<TContractState> {
    fn configure_fee_token_rate_q128(
        ref self: TContractState, token: starknet::ContractAddress, rate_q128: u256,
    );
    fn remove_fee_token(ref self: TContractState, token: starknet::ContractAddress);
    fn get_fee_token_rate_q128(self: @TContractState, token: starknet::ContractAddress) -> u256;
}

fn sample_token() -> starknet::ContractAddress {
    0x123.try_into().unwrap()
}

#[test]
#[should_panic(expected: 'Account: invalid caller')]
fn test_configure_fee_token_rate_rejects_non_self_caller() {
    let address = deploy_paymaster_account();
    let dispatcher = IPaymasterAccountConfigDispatcher { contract_address: address };
    dispatcher.configure_fee_token_rate_q128(sample_token(), 1_u256);
}

#[test]
fn test_configure_fee_token_rate_stores_quote() {
    let address = deploy_paymaster_account();
    let dispatcher = IPaymasterAccountConfigDispatcher { contract_address: address };
    let token = sample_token();
    let expected = 0x1234_u256;

    start_cheat_caller_address_global(address);
    dispatcher.configure_fee_token_rate_q128(token, expected);

    let stored = dispatcher.get_fee_token_rate_q128(token);
    assert!(stored == expected, "Configured fee-token quote should be readable");
}

#[test]
fn test_remove_fee_token_clears_quote() {
    let address = deploy_paymaster_account();
    let dispatcher = IPaymasterAccountConfigDispatcher { contract_address: address };
    let token = sample_token();

    start_cheat_caller_address_global(address);
    dispatcher.configure_fee_token_rate_q128(token, 99_u256);
    dispatcher.remove_fee_token(token);

    let cleared = dispatcher.get_fee_token_rate_q128(token);
    assert!(cleared == 0_u256, "Removing fee token should clear configured quote");
}
