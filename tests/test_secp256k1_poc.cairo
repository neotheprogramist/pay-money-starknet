use pay_money_starknet::secp256k1_constants::{GX, GY};
use starknet::SyscallResultTrait;
use starknet::secp256_trait::{Secp256PointTrait, Secp256Trait};
use starknet::secp256k1::Secp256k1Point;

#[test]
fn test_secp256k1_generator_point() {
    let g = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(GX, GY).unwrap_syscall();
    assert!(g.is_some(), "Generator point should be valid");
}

#[test]
fn test_secp256k1_scalar_mul() {
    let g = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(GX, GY)
        .unwrap_syscall()
        .unwrap();
    let result = g.mul(1).unwrap_syscall();
    let (result_x, result_y) = result.get_coordinates().unwrap_syscall();

    assert!(result_x == GX, "G * 1 should have same x");
    assert!(result_y == GY, "G * 1 should have same y");
}

#[test]
fn test_secp256k1_point_addition() {
    let g = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(GX, GY)
        .unwrap_syscall()
        .unwrap();
    let two_g_via_add = g.add(g).unwrap_syscall();
    let two_g_via_mul = g.mul(2).unwrap_syscall();

    let (add_x, add_y) = two_g_via_add.get_coordinates().unwrap_syscall();
    let (mul_x, mul_y) = two_g_via_mul.get_coordinates().unwrap_syscall();

    assert!(add_x == mul_x, "2G via add and mul should match x");
    assert!(add_y == mul_y, "2G via add and mul should match y");
}

// Property: scalar multiplication is deterministic — same scalar always gives same point
#[test]
#[fuzzer(runs: 256)]
fn fuzz_scalar_mul_is_deterministic(scalar: u256) {
    if scalar == 0 {
        return;
    }
    let g = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(GX, GY)
        .unwrap_syscall()
        .unwrap();

    let r1 = g.mul(scalar).unwrap_syscall();
    let r2 = g.mul(scalar).unwrap_syscall();

    let (x1, y1) = r1.get_coordinates().unwrap_syscall();
    let (x2, y2) = r2.get_coordinates().unwrap_syscall();

    assert!(x1 == x2, "Deterministic: same scalar must give same x");
    assert!(y1 == y2, "Deterministic: same scalar must give same y");
}

// Property: k*G + G = (k+1)*G for any scalar k (group law consistency)
#[test]
#[fuzzer(runs: 256)]
fn fuzz_scalar_mul_group_law(k: u128) {
    if k == 0 {
        return;
    }
    let g = Secp256Trait::<Secp256k1Point>::secp256_ec_new_syscall(GX, GY)
        .unwrap_syscall()
        .unwrap();

    let k_u256: u256 = k.into();
    let kg = g.mul(k_u256).unwrap_syscall();
    let kg_plus_g = kg.add(g).unwrap_syscall();
    let k_plus_1_g = g.mul(k_u256 + 1).unwrap_syscall();

    let (add_x, add_y) = kg_plus_g.get_coordinates().unwrap_syscall();
    let (mul_x, mul_y) = k_plus_1_g.get_coordinates().unwrap_syscall();

    assert!(add_x == mul_x, "k*G + G must equal (k+1)*G x-coordinate");
    assert!(add_y == mul_y, "k*G + G must equal (k+1)*G y-coordinate");
}
