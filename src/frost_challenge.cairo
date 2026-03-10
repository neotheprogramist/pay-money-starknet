use core::integer::{u512, u512_safe_div_rem_by_u256};
use core::num::traits::{OverflowingAdd, WideMul};
use core::sha256::compute_sha256_byte_array;

pub const SECP256K1_ORDER: u256 =
    0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;
const TWO_192: u256 = 0x1000000000000000000000000000000000000000000000000;

/// Compute the FROST-secp256k1-SHA256 challenge scalar.
///
/// Encoding convention: all multi-byte integers are serialized as big-endian.
/// Points use SEC1 compressed encoding (0x02/0x03 prefix byte + 32 x-coordinate bytes).
/// The challenge hash uses SHA-256-based expand_message_xmd (RFC 9380 Section 5.3.1)
/// with DST "FROST-secp256k1-SHA256-v1chal".
/// The 48-byte uniform output is reduced modulo the secp256k1 group order.
///
/// challenge_input = R_compressed (33) || PK_compressed (33) || msg_bytes (32)
/// c = H2(challenge_input) using RFC 9380 expand_message_xmd with SHA-256
pub fn compute_frost_challenge(
    sig_rx: u256, sig_ry: u256, pubkey_x: u256, pubkey_y: u256, message_hash: felt252,
) -> u256 {
    let mut challenge_input: ByteArray = "";

    append_sec1_compressed(ref challenge_input, sig_rx, sig_ry);
    append_sec1_compressed(ref challenge_input, pubkey_x, pubkey_y);
    append_u256_be(ref challenge_input, message_hash.into());

    let dst: ByteArray = "FROST-secp256k1-SHA256-v1chal";
    let uniform_bytes = expand_message_xmd(@challenge_input, @dst, 48);

    reduce_48_bytes_mod_n(@uniform_bytes)
}

/// SEC1 compressed: 0x02 if y even, 0x03 if y odd, then x as 32 bytes BE
fn append_sec1_compressed(ref out: ByteArray, x: u256, y: u256) {
    let prefix: u8 = if y.low % 2 == 0 {
        0x02
    } else {
        0x03
    };
    out.append_byte(prefix);
    append_u256_be(ref out, x);
}

/// Append u256 as 32 bytes big-endian
fn append_u256_be(ref out: ByteArray, value: u256) {
    append_u128_be(ref out, value.high);
    append_u128_be(ref out, value.low);
}

/// Append u128 as 16 bytes big-endian
fn append_u128_be(ref out: ByteArray, value: u128) {
    let mut temp: Array<u8> = array![];
    let mut remaining = value;
    let mut i: u32 = 0;
    while i < 16 {
        // PROOF: remaining % 256 is in [0, 255], always fits in u8
        let byte: u8 = (remaining % 256).try_into().unwrap();
        temp.append(byte);
        remaining = remaining / 256;
        i += 1;
    }

    // Reverse to big-endian
    i = 16;
    while i > 0 {
        i -= 1;
        // PROOF: temp has exactly 16 elements (appended in the loop above with
        // i in [0, 16)). Here i decrements from 15 to 0, so .at(i) is always in bounds.
        out.append_byte(*temp.at(i));
    };
}

/// RFC 9380 Section 5.3.1: expand_message_xmd with SHA-256
fn expand_message_xmd(msg: @ByteArray, dst: @ByteArray, len_in_bytes: u32) -> ByteArray {
    let s_in_bytes: u32 = 64; // SHA-256 block size
    let b_in_bytes: u32 = 32; // SHA-256 output
    let ell: u32 = (len_in_bytes + b_in_bytes - 1) / b_in_bytes;
    // PROOF: DST = "FROST-secp256k1-SHA256-v1chal" is 29 bytes, always < 256
    let dst_len: u8 = dst.len().try_into().unwrap();

    // msg_prime = Z_pad(64) || msg || I2OSP(len_in_bytes, 2) || I2OSP(0, 1) || DST_prime
    let mut msg_prime: ByteArray = "";
    let mut i: u32 = 0;
    while i < s_in_bytes {
        msg_prime.append_byte(0);
        i += 1;
    }
    msg_prime.append(msg);
    // PROOF: len_in_bytes = 48; 48/256 = 0 and 48%256 = 48, both fit in u8
    msg_prime.append_byte((len_in_bytes / 256).try_into().unwrap());
    msg_prime.append_byte((len_in_bytes % 256).try_into().unwrap());
    msg_prime.append_byte(0);
    msg_prime.append(dst);
    msg_prime.append_byte(dst_len);

    // b_0 = SHA-256(msg_prime)
    let b_0 = compute_sha256_byte_array(@msg_prime);

    // b_1 = SHA-256(b_0 || 0x01 || DST_prime)
    let mut input_1: ByteArray = "";
    append_sha256_hash(ref input_1, @b_0);
    input_1.append_byte(0x01);
    input_1.append(dst);
    input_1.append_byte(dst_len);
    let b_1 = compute_sha256_byte_array(@input_1);

    // Collect: uniform_bytes starts with b_1
    let mut uniform_bytes: ByteArray = "";
    append_sha256_hash(ref uniform_bytes, @b_1);

    let mut prev = b_1;
    let mut j: u32 = 2;
    while j <= ell {
        let xored = xor_sha256_hashes(@b_0, @prev);
        let mut input_j: ByteArray = "";
        append_sha256_hash(ref input_j, @xored);
        // PROOF: j ∈ {2} since ell = (48+32-1)/32 = 2; fits in u8
        input_j.append_byte(j.try_into().unwrap());
        input_j.append(dst);
        input_j.append_byte(dst_len);
        let b_j = compute_sha256_byte_array(@input_j);
        append_sha256_hash(ref uniform_bytes, @b_j);
        prev = b_j;
        j += 1;
    }

    // Truncate to len_in_bytes
    let mut result: ByteArray = "";
    i = 0;
    while i < len_in_bytes {
        // PROOF: uniform_bytes contains ell * 32 bytes (ell SHA-256 hashes of 32 bytes each).
        // ell = ceil(len_in_bytes / 32), so ell * 32 >= len_in_bytes.
        // i iterates from 0 to len_in_bytes - 1, always in bounds.
        result.append_byte(uniform_bytes[i]);
        i += 1;
    }
    result
}

/// XOR two SHA-256 hashes
fn xor_sha256_hashes(a: @[u32; 8], b: @[u32; 8]) -> [u32; 8] {
    let [a0, a1, a2, a3, a4, a5, a6, a7] = a;
    let [b0, b1, b2, b3, b4, b5, b6, b7] = b;
    [*a0 ^ *b0, *a1 ^ *b1, *a2 ^ *b2, *a3 ^ *b3, *a4 ^ *b4, *a5 ^ *b5, *a6 ^ *b6, *a7 ^ *b7]
}

/// Append SHA-256 hash ([u32; 8]) as 32 bytes big-endian
fn append_sha256_hash(ref out: ByteArray, hash: @[u32; 8]) {
    let [h0, h1, h2, h3, h4, h5, h6, h7] = hash;
    append_u32_be(ref out, *h0);
    append_u32_be(ref out, *h1);
    append_u32_be(ref out, *h2);
    append_u32_be(ref out, *h3);
    append_u32_be(ref out, *h4);
    append_u32_be(ref out, *h5);
    append_u32_be(ref out, *h6);
    append_u32_be(ref out, *h7);
}

/// Append u32 as 4 bytes big-endian
fn append_u32_be(ref out: ByteArray, value: u32) {
    // PROOF: (x / power_of_256) & 0xFF is always in [0, 255], fits in u8
    out.append_byte(((value / 0x1000000) & 0xFF).try_into().unwrap());
    out.append_byte(((value / 0x10000) & 0xFF).try_into().unwrap());
    out.append_byte(((value / 0x100) & 0xFF).try_into().unwrap());
    out.append_byte((value & 0xFF).try_into().unwrap());
}

/// Reduce 48 bytes (big-endian) modulo secp256k1 group order.
/// result = (high_24_bytes * 2^192 + low_24_bytes) mod n
fn reduce_48_bytes_mod_n(bytes: @ByteArray) -> u256 {
    let high = bytes_to_u256(bytes, 0, 24);
    let low = bytes_to_u256(bytes, 24, 24);

    // (high * 2^192) as u512
    let wide_product: u512 = high.wide_mul(TWO_192);

    // Add low
    let low_u512 = u512 { limb0: low.low, limb1: low.high, limb2: 0, limb3: 0 };
    let sum = u512_add(wide_product, low_u512);

    // mod n
    // PROOF: SECP256K1_ORDER is a compile-time non-zero constant
    let n_nz: NonZero<u256> = SECP256K1_ORDER.try_into().unwrap();
    let (_, remainder) = u512_safe_div_rem_by_u256(sum, n_nz);
    remainder
}

/// Read `len` bytes from ByteArray at `offset` as u256 big-endian (left-padded)
fn bytes_to_u256(bytes: @ByteArray, offset: u32, len: u32) -> u256 {
    let mut result: u256 = 0;
    let mut i: u32 = 0;
    while i < len {
        result = result * 256 + bytes[offset + i].into();
        i += 1;
    }
    result
}

/// u512 addition with carry propagation
fn u512_add(a: u512, b: u512) -> u512 {
    let (limb0, carry0) = a.limb0.overflowing_add(b.limb0);
    let carry0_val: u128 = if carry0 {
        1
    } else {
        0
    };

    let (limb1_partial, c1a) = a.limb1.overflowing_add(b.limb1);
    let (limb1, c1b) = limb1_partial.overflowing_add(carry0_val);
    let carry1_val: u128 = if c1a {
        1
    } else {
        0
    } + if c1b {
        1
    } else {
        0
    };

    let (limb2_partial, c2a) = a.limb2.overflowing_add(b.limb2);
    let (limb2, c2b) = limb2_partial.overflowing_add(carry1_val);
    let carry2_val: u128 = if c2a {
        1
    } else {
        0
    } + if c2b {
        1
    } else {
        0
    };

    // PROOF: Only called from reduce_48_bytes_mod_n where inputs are at most 384 bits
    // (high_24 * 2^192 ≤ (2^192-1)*2^192 < 2^384) + low_u512 (≤ 2^192-1).
    // Sum < 2^384 + 2^192 < 2^512, so limb3 carry is always 0.
    let (limb3_partial, _) = a.limb3.overflowing_add(b.limb3);
    let (limb3, _) = limb3_partial.overflowing_add(carry2_val);

    u512 { limb0, limb1, limb2, limb3 }
}
