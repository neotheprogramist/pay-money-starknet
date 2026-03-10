#[starknet::contract(account)]
pub mod PaymasterAccount {
    use core::num::traits::Zero;
    use openzeppelin_account::AccountComponent;
    use openzeppelin_account::extensions::SRC9Component;
    use openzeppelin_introspection::src5::SRC5Component;
    use starknet::ContractAddress;
    use starknet::storage::{Map, StorageMapReadAccess, StorageMapWriteAccess};

    component!(path: AccountComponent, storage: account, event: AccountEvent);
    component!(path: SRC5Component, storage: src5, event: SRC5Event);
    component!(path: SRC9Component, storage: src9, event: SRC9Event);

    #[abi(embed_v0)]
    impl AccountMixinImpl = AccountComponent::AccountMixinImpl<ContractState>;

    #[abi(embed_v0)]
    impl OutsideExecutionV2Impl =
        SRC9Component::OutsideExecutionV2Impl<ContractState>;

    impl AccountInternalImpl = AccountComponent::InternalImpl<ContractState>;
    impl SRC9InternalImpl = SRC9Component::InternalImpl<ContractState>;

    #[storage]
    struct Storage {
        #[substorage(v0)]
        account: AccountComponent::Storage,
        #[substorage(v0)]
        src5: SRC5Component::Storage,
        #[substorage(v0)]
        src9: SRC9Component::Storage,
        fee_token_rates_q128: Map<ContractAddress, u256>,
    }

    #[event]
    #[derive(Drop, starknet::Event)]
    enum Event {
        #[flat]
        AccountEvent: AccountComponent::Event,
        #[flat]
        SRC5Event: SRC5Component::Event,
        #[flat]
        SRC9Event: SRC9Component::Event,
        FeeTokenConfigured: FeeTokenConfigured,
        FeeTokenRemoved: FeeTokenRemoved,
    }

    #[derive(Drop, starknet::Event)]
    struct FeeTokenConfigured {
        token: ContractAddress,
        rate_q128: u256,
    }

    #[derive(Drop, starknet::Event)]
    struct FeeTokenRemoved {
        token: ContractAddress,
    }

    #[constructor]
    fn constructor(ref self: ContractState, public_key: felt252) {
        self.account.initializer(public_key);
        self.src9.initializer();
    }

    fn assert_self_call() {
        let caller = starknet::get_caller_address();
        let self_address = starknet::get_contract_address();
        assert(caller == self_address, 'Account: invalid caller');
    }

    #[external(v0)]
    fn configure_fee_token_rate_q128(
        ref self: ContractState, token: ContractAddress, rate_q128: u256,
    ) {
        assert_self_call();
        assert(!token.is_zero(), 'Paymaster: invalid token');
        let is_zero_rate = rate_q128.low == 0_u128 && rate_q128.high == 0_u128;
        assert(!is_zero_rate, 'Paymaster: invalid rate');
        self.fee_token_rates_q128.write(token, rate_q128);
        self.emit(FeeTokenConfigured { token, rate_q128 });
    }

    #[external(v0)]
    fn remove_fee_token(ref self: ContractState, token: ContractAddress) {
        assert_self_call();
        assert(!token.is_zero(), 'Paymaster: invalid token');
        self.fee_token_rates_q128.write(token, 0_u256);
        self.emit(FeeTokenRemoved { token });
    }

    #[external(v0)]
    fn get_fee_token_rate_q128(self: @ContractState, token: ContractAddress) -> u256 {
        self.fee_token_rates_q128.read(token)
    }
}
