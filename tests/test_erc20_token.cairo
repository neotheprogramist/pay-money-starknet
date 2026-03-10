use openzeppelin_interfaces::erc20::{
    IERC20Dispatcher, IERC20DispatcherTrait, IERC20MetadataDispatcher,
    IERC20MetadataDispatcherTrait,
};
use snforge_std::{
    ContractClassTrait, DeclareResultTrait, declare, start_cheat_caller_address_global,
};
use starknet::{ContractAddress, SyscallResultTrait};

const INITIAL_SUPPLY: u256 = 1_000_000_000_000_000_000_000; // 1000 * 10^18
const RECIPIENT: felt252 = 0x123;
const OTHER: felt252 = 0x456;

fn deploy_token() -> ContractAddress {
    let contract = declare("TestERC20").unwrap_syscall().contract_class();
    let mut constructor_calldata = array![];
    // name: ByteArray serialization — "Test Token"
    let name: ByteArray = "Test Token";
    name.serialize(ref constructor_calldata);
    // symbol: ByteArray serialization — "TST"
    let symbol: ByteArray = "TST";
    symbol.serialize(ref constructor_calldata);
    // initial_supply: u256
    constructor_calldata.append(INITIAL_SUPPLY.low.into());
    constructor_calldata.append(INITIAL_SUPPLY.high.into());
    // recipient: ContractAddress
    constructor_calldata.append(RECIPIENT);

    let (address, _) = contract.deploy(@constructor_calldata).unwrap_syscall();
    address
}

#[test]
fn test_initial_supply_minted_to_recipient() {
    let address = deploy_token();
    let dispatcher = IERC20Dispatcher { contract_address: address };
    let recipient: ContractAddress = RECIPIENT.try_into().unwrap();

    let balance = dispatcher.balance_of(recipient);
    assert!(balance == INITIAL_SUPPLY, "Recipient should have initial supply");

    let total = dispatcher.total_supply();
    assert!(total == INITIAL_SUPPLY, "Total supply should equal initial supply");
}

#[test]
fn test_metadata() {
    let address = deploy_token();
    let dispatcher = IERC20MetadataDispatcher { contract_address: address };

    let name = dispatcher.name();
    assert!(name == "Test Token", "Name should be 'Test Token'");

    let symbol = dispatcher.symbol();
    assert!(symbol == "TST", "Symbol should be 'TST'");

    let decimals = dispatcher.decimals();
    assert!(decimals == 18, "Decimals should be 18");
}

#[test]
fn test_additional_minting() {
    let address = deploy_token();
    let dispatcher = IERC20Dispatcher { contract_address: address };
    let other: ContractAddress = OTHER.try_into().unwrap();

    let mint_amount: u256 = 500_000_000_000_000_000_000; // 500 * 10^18

    // Cheat caller to the owner (RECIPIENT) to pass access control
    let owner: ContractAddress = RECIPIENT.try_into().unwrap();
    start_cheat_caller_address_global(owner);

    // Call mint via the external function
    let mint_dispatcher = IMintDispatcher { contract_address: address };
    mint_dispatcher.mint(other, mint_amount);

    let balance = dispatcher.balance_of(other);
    assert!(balance == mint_amount, "Other should have minted amount");

    let total = dispatcher.total_supply();
    assert!(total == INITIAL_SUPPLY + mint_amount, "Total supply should include minted amount");
}

#[test]
fn test_zero_balance_for_unknown_address() {
    let address = deploy_token();
    let dispatcher = IERC20Dispatcher { contract_address: address };
    let unknown: ContractAddress = 0x999.try_into().unwrap();

    let balance = dispatcher.balance_of(unknown);
    assert!(balance == 0, "Unknown address should have zero balance");
}

// Property: minting any amount preserves the total_supply == sum(balances) invariant
#[test]
#[fuzzer(runs: 256)]
fn fuzz_mint_preserves_total_supply_invariant(mint_amount: u128) {
    let address = deploy_token();
    let dispatcher = IERC20Dispatcher { contract_address: address };
    let other: ContractAddress = OTHER.try_into().unwrap();

    let total_before = dispatcher.total_supply();

    let owner: ContractAddress = RECIPIENT.try_into().unwrap();
    start_cheat_caller_address_global(owner);

    let amount: u256 = mint_amount.into();
    let mint_dispatcher = IMintDispatcher { contract_address: address };
    mint_dispatcher.mint(other, amount);

    let total_after = dispatcher.total_supply();
    let recipient_balance = dispatcher.balance_of(other);

    // Invariant: total supply increased by exactly the minted amount
    assert!(total_after == total_before + amount, "total_supply delta must equal minted amount");
    // Invariant: recipient received exactly the minted amount
    assert!(recipient_balance == amount, "recipient balance must equal minted amount");
}

// Property: any random address that was never funded has zero balance
#[test]
#[fuzzer(runs: 256)]
fn fuzz_unfunded_address_has_zero_balance(addr_felt: felt252) {
    if addr_felt == RECIPIENT || addr_felt == OTHER || addr_felt == 0 {
        return;
    }
    let address = deploy_token();
    let dispatcher = IERC20Dispatcher { contract_address: address };
    let random_addr: ContractAddress = addr_felt.try_into().unwrap();

    let balance = dispatcher.balance_of(random_addr);
    assert!(balance == 0, "Unfunded address must have zero balance");
}

#[starknet::interface]
trait IMint<TContractState> {
    fn mint(ref self: TContractState, recipient: ContractAddress, amount: u256);
}
