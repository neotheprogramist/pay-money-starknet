use snforge_std::{ContractClassTrait, DeclareResultTrait, declare};
use starknet::{ContractAddress, SyscallResultTrait};

// Test vectors from: cargo run -p schnorr --example generate_test_vectors
// Vector 2: felt252 tx_hash (32 bytes BE)
// message = 0x049d36570d4e46f48e99674bd3fcc84644ddd6b96f7c741b1562b82f9e004dc7

pub const TEST_PUBKEY_X: u256 = 0xbca132f47285f1614d4e7f838f256894454073e375fa2003eade49c8fe587410;
pub const TEST_PUBKEY_Y: u256 = 0x73bbd820b4dfd6803da38258d8e700b5e20c0da3c2212bdbfef92720f338adb7;
pub const TEST_SIG_RX: u256 = 0x6a101271d4329ddbd822a828380b863d965063b5636f2d7b7f5641cb56a93fa4;
pub const TEST_SIG_RY: u256 = 0x0b831a6edeb314a3835a12296ceb787d3f143a72dcfd429c3ecf2f390ea3865e;
pub const TEST_SIG_Z: u256 = 0x66cb2dc53c9b3ebe620a7655e55837d73143da21eccea196c4306cedc825d303;
pub const TEST_MESSAGE_HASH: felt252 =
    0x049d36570d4e46f48e99674bd3fcc84644ddd6b96f7c741b1562b82f9e004dc7;
pub const TEST_PAYMASTER_PUBLIC_KEY: felt252 = 0x123456789;

pub fn deploy_account() -> ContractAddress {
    let contract = declare("FROSTAccount").unwrap_syscall().contract_class();
    let constructor_calldata = array![
        TEST_PUBKEY_X.low.into(), TEST_PUBKEY_X.high.into(), TEST_PUBKEY_Y.low.into(),
        TEST_PUBKEY_Y.high.into(),
    ];
    let (address, _) = contract.deploy(@constructor_calldata).unwrap_syscall();
    address
}

pub fn deploy_paymaster_account() -> ContractAddress {
    let contract = declare("PaymasterAccount").unwrap_syscall().contract_class();
    let constructor_calldata = array![TEST_PAYMASTER_PUBLIC_KEY];
    let (address, _) = contract.deploy(@constructor_calldata).unwrap_syscall();
    address
}

pub fn make_signature() -> Array<felt252> {
    array![
        TEST_SIG_RX.low.into(), TEST_SIG_RX.high.into(), TEST_SIG_RY.low.into(),
        TEST_SIG_RY.high.into(), TEST_SIG_Z.low.into(), TEST_SIG_Z.high.into(),
    ]
}
