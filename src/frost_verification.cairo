use crate::frost_challenge::SECP256K1_ORDER;
use crate::secp256k1_constants::{GX, GY};
use starknet::SyscallResultTrait;
use starknet::secp256_trait::{Secp256PointTrait, Secp256Trait};
use starknet::secp256k1::Secp256k1Point;

/// Verify the FROST EC equation: z*G == R + c*PK
///
/// Shared by both `verify_with_challenge` (off-chain challenge, PoC) and the
/// on-chain `FROSTSignerComponent` (challenge computed via `compute_frost_challenge`).
///
/// Returns `false` if R or PK are not valid secp256k1 points.
pub fn verify_ec_equation(
    pubkey_x: u256, pubkey_y: u256, sig_rx: u256, sig_ry: u256, sig_z: u256, challenge: u256,
) -> bool {
    verify_ec_equation_inner(pubkey_x, pubkey_y, sig_rx, sig_ry, sig_z, challenge).unwrap_or(false)
}

fn verify_ec_equation_inner(
    pubkey_x: u256, pubkey_y: u256, sig_rx: u256, sig_ry: u256, sig_z: u256, challenge: u256,
) -> Option<bool> {
    // Reject sig_z outside the valid scalar range [1, n-1]
    if sig_z == 0 || sig_z >= SECP256K1_ORDER {
        return Option::Some(false);
    }

    let r_point = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(sig_rx, sig_ry)
        .unwrap_syscall()?;

    let pk_point = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(pubkey_x, pubkey_y)
        .unwrap_syscall()?;

    // PROOF: GX, GY are the well-known secp256k1 generator point coordinates —
    // a compile-time constant that is always a valid curve point.
    let g_point = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(GX, GY)
        .unwrap_syscall()
        .unwrap();

    // LHS: z*G
    let z_g = g_point.mul(sig_z).unwrap_syscall();

    // RHS: R + c*PK
    let c_pk = pk_point.mul(challenge).unwrap_syscall();
    let r_plus_c_pk = r_point.add(c_pk).unwrap_syscall();

    // Compare coordinates
    let (lhs_x, lhs_y) = z_g.get_coordinates().unwrap_syscall();
    let (rhs_x, rhs_y) = r_plus_c_pk.get_coordinates().unwrap_syscall();

    Option::Some(lhs_x == rhs_x && lhs_y == rhs_y)
}

/// Verify a FROST signature given a pre-computed challenge.
///
/// Verification equation: z*G == R + c*PK
///
/// The challenge `c` is computed off-chain via FROST's H2 (expand_message_xmd).
/// The full account contract will compute `c` on-chain; this function validates
/// the EC arithmetic with a known challenge for proof-of-concept.
pub fn verify_with_challenge(
    pubkey_x: u256, pubkey_y: u256, sig_rx: u256, sig_ry: u256, sig_z: u256, challenge: u256,
) -> bool {
    verify_ec_equation(pubkey_x, pubkey_y, sig_rx, sig_ry, sig_z, challenge)
}
