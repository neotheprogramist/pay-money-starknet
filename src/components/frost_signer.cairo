#[starknet::component]
pub mod FROSTSignerComponent {
    use crate::frost_challenge::compute_frost_challenge;
    use crate::frost_verification::verify_ec_equation;
    use starknet::SyscallResultTrait;
    use starknet::secp256_trait::Secp256Trait;
    use starknet::secp256k1::Secp256k1Point;
    use starknet::storage::{StoragePointerReadAccess, StoragePointerWriteAccess};

    #[storage]
    pub struct Storage {
        pub pubkey_x: u256,
        pub pubkey_y: u256,
    }

    #[event]
    #[derive(Drop, starknet::Event)]
    pub enum Event {}

    #[generate_trait]
    pub impl InternalImpl<
        TContractState, +HasComponent<TContractState>,
    > of InternalTrait<TContractState> {
        fn set_signer(ref self: ComponentState<TContractState>, pubkey_x: u256, pubkey_y: u256) {
            let point = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(pubkey_x, pubkey_y)
                .unwrap_syscall();
            assert(point.is_some(), 'Invalid secp256k1 point');
            self.pubkey_x.write(pubkey_x);
            self.pubkey_y.write(pubkey_y);
        }

        fn verify_signature(
            self: @ComponentState<TContractState>, message_hash: felt252, signature: Span<felt252>,
        ) -> bool {
            // Signature format: [rx_low, rx_high, ry_low, ry_high, z_low, z_high]
            if signature.len() != 6 {
                false
            } else {
                let rx_low_opt: Option<u128> = (*signature[0]).try_into();
                let rx_high_opt: Option<u128> = (*signature[1]).try_into();
                let ry_low_opt: Option<u128> = (*signature[2]).try_into();
                let ry_high_opt: Option<u128> = (*signature[3]).try_into();
                let z_low_opt: Option<u128> = (*signature[4]).try_into();
                let z_high_opt: Option<u128> = (*signature[5]).try_into();

                match (
                    rx_low_opt, rx_high_opt, ry_low_opt, ry_high_opt, z_low_opt, z_high_opt,
                ) {
                    (
                        Option::Some(rx_low),
                        Option::Some(rx_high),
                        Option::Some(ry_low),
                        Option::Some(ry_high),
                        Option::Some(z_low),
                        Option::Some(z_high),
                    ) => {
                        let rx = u256 { low: rx_low, high: rx_high };
                        let ry = u256 { low: ry_low, high: ry_high };
                        let z = u256 { low: z_low, high: z_high };

                        let pubkey_x = self.pubkey_x.read();
                        let pubkey_y = self.pubkey_y.read();

                        // Compute challenge on-chain, then delegate to shared EC verification
                        let challenge =
                            compute_frost_challenge(rx, ry, pubkey_x, pubkey_y, message_hash);

                        verify_ec_equation(pubkey_x, pubkey_y, rx, ry, z, challenge)
                    },
                    _ => false,
                }
            }
        }
    }
}
