#[starknet::contract(account)]
pub mod FROSTAccount {
    use core::num::traits::Zero;
    use openzeppelin_account::extensions::SRC9Component;
    use openzeppelin_interfaces::account::accounts::{ISRC6, ISRC6_ID};
    use openzeppelin_introspection::src5::SRC5Component;
    use openzeppelin_introspection::src5::SRC5Component::InternalTrait as SRC5InternalTrait;
    use openzeppelin_utils::execution::execute_single_call;
    use crate::components::frost_signer::FROSTSignerComponent;
    use starknet::account::Call;

    component!(path: SRC5Component, storage: src5, event: SRC5Event);
    component!(path: FROSTSignerComponent, storage: frost_signer, event: FROSTSignerEvent);
    component!(path: SRC9Component, storage: src9, event: SRC9Event);

    #[abi(embed_v0)]
    impl SRC5Impl = SRC5Component::SRC5Impl<ContractState>;

    #[abi(embed_v0)]
    impl OutsideExecutionV2Impl =
        SRC9Component::OutsideExecutionV2Impl<ContractState>;

    impl FROSTSignerInternalImpl = FROSTSignerComponent::InternalImpl<ContractState>;
    impl SRC9InternalImpl = SRC9Component::InternalImpl<ContractState>;

    #[storage]
    struct Storage {
        #[substorage(v0)]
        src5: SRC5Component::Storage,
        #[substorage(v0)]
        frost_signer: FROSTSignerComponent::Storage,
        #[substorage(v0)]
        src9: SRC9Component::Storage,
    }

    #[event]
    #[derive(Drop, starknet::Event)]
    enum Event {
        #[flat]
        SRC5Event: SRC5Component::Event,
        #[flat]
        FROSTSignerEvent: FROSTSignerComponent::Event,
        #[flat]
        SRC9Event: SRC9Component::Event,
    }

    #[constructor]
    fn constructor(ref self: ContractState, pubkey_x: u256, pubkey_y: u256) {
        self.frost_signer.set_signer(pubkey_x, pubkey_y);
        self.src5.register_interface(ISRC6_ID);
        self.src9.initializer();
    }

    fn validated_or_zero(valid: bool) -> felt252 {
        if valid {
            starknet::VALIDATED
        } else {
            0
        }
    }

    fn validate_tx_signature(self: @ContractState) -> felt252 {
        let tx_info = starknet::get_tx_info().unbox();
        validated_or_zero(
            self.frost_signer.verify_signature(tx_info.transaction_hash, tx_info.signature),
        )
    }

    #[abi(embed_v0)]
    impl SRC6Impl of ISRC6<ContractState> {
        fn __execute__(self: @ContractState, calls: Array<Call>) {
            let sender = starknet::get_caller_address();
            assert(sender.is_zero(), 'Account: invalid caller');
            for call in calls.span() {
                execute_single_call(call);
            }
        }

        fn __validate__(self: @ContractState, calls: Array<Call>) -> felt252 {
            validate_tx_signature(self)
        }

        fn is_valid_signature(
            self: @ContractState, hash: felt252, signature: Array<felt252>,
        ) -> felt252 {
            validated_or_zero(self.frost_signer.verify_signature(hash, signature.span()))
        }
    }

    /// Rotate the FROST signer public key.
    ///
    /// Authorization model: only the account itself may call this entrypoint.
    /// In practice this means a signed account transaction must execute a
    /// self-call to `rotate_signer`.
    #[external(v0)]
    fn rotate_signer(ref self: ContractState, pubkey_x: u256, pubkey_y: u256) {
        let caller = starknet::get_caller_address();
        let self_address = starknet::get_contract_address();
        assert(caller == self_address, 'Account: invalid caller');
        self.frost_signer.set_signer(pubkey_x, pubkey_y);
    }

    #[external(v0)]
    fn __validate_declare__(self: @ContractState, class_hash: felt252) -> felt252 {
        validate_tx_signature(self)
    }

    #[external(v0)]
    fn __validate_deploy__(
        self: @ContractState, class_hash: felt252, salt: felt252, pubkey_x: u256, pubkey_y: u256,
    ) -> felt252 {
        validate_tx_signature(self)
    }
}
