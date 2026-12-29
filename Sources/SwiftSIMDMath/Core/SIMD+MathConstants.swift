/// Shared IEEE-754 `binary64` (`Double`) bitmasks, layout constants, and power-of-two scales.
@usableFromInline
enum IEEE754 {
    // MARK: - Bitmasks

    /// Clears the sign bit (bit 63) to compute `abs(x)` on raw `UInt64` bits.
    @inlinable @inline(__always) static var absMask: UInt64 { 0x7FFF_FFFF_FFFF_FFFF }
    /// Isolates or flips the sign bit (bit 63).
    @inlinable @inline(__always) static var signMask: UInt64 { 0x8000_0000_0000_0000 }
    /// `+Infinity` bit pattern / 11-bit exponent mask (`E = 2047`).
    @inlinable @inline(__always) static var infBits: UInt64 { 0x7FF0_0000_0000_0000 }
    /// `Double.greatestFiniteMagnitude` (`DBL_MAX`) bit pattern (`E = 2046`, all mantissa bits set).
    @inlinable @inline(__always) static var maxFiniteBits: UInt64 { 0x7FEF_FFFF_FFFF_FFFF }
    /// `Double.leastNormalMagnitude` (`DBL_MIN`) bit pattern (`E = 1`, `F = 0`).
    @inlinable @inline(__always) static var minNormalBits: UInt64 { 0x0010_0000_0000_0000 }
    /// Normal-positive bit-pattern span (`infBits - minNormalBits`).
    @inlinable @inline(__always) static var normalRangeSpan: UInt64 { 0x7FE0_0000_0000_0000 }
    /// 52-bit fractional significand mask / largest subnormal bit pattern.
    @inlinable @inline(__always) static var mantissaMask: UInt64 { 0x000F_FFFF_FFFF_FFFF }
    /// Bit pattern of `1.0` (`E = 1023`, exponent bias shifted by 52).
    @inlinable @inline(__always) static var oneBits: UInt64 { 0x3FF0_0000_0000_0000 }
    /// Bit pattern of `0.5` (`E = 1022`).
    @inlinable @inline(__always) static var halfBits: UInt64 { 0x3FE0_0000_0000_0000 }
    /// Sign + 11-bit exponent mask (bits `52..63`).
    @inlinable @inline(__always) static var expSignMask: UInt64 { 0xFFF0_0000_0000_0000 }
    /// Quiet-NaN payload bit (bit 51).
    @inlinable @inline(__always) static var qNaNBit: UInt64 { 0x0008_0000_0000_0000 }
    /// Raw bit pattern of `1.5 * 2^52` (`magicRound`) as signed `Int64`.
    @inlinable @inline(__always) static var magicRoundBits: Int64 { 0x4338_0000_0000_0000 }
    /// Raw bit pattern of `2^52` (`twoPow52`).
    @inlinable @inline(__always) static var twoPow52Bits: UInt64 { 0x4330_0000_0000_0000 }
    /// 11-bit biased exponent mask (`0x7FF`) after shifting right by 52.
    @inlinable @inline(__always) static var biasedExpMask: UInt64 { 0x7FF }

    // MARK: - Bit Layout & Shifts

    /// Number of explicit significand (mantissa) bits in `binary64` (`52`).
    @inlinable @inline(__always) static var mantissaBits: Int { 52 }
    /// Total `binary64` significand precision including the implicit leading 1 (`53`).
    @inlinable @inline(__always) static var significandBits: Int { 53 }
    /// Exponent bias adjustment (`54`) matching `subnormalScale` (`2^54`).
    @inlinable @inline(__always) static var subnormalExpAdjust: Int { 54 }
    /// Bit position of the IEEE-754 sign bit (`63`).
    @inlinable @inline(__always) static var signBitShift: Int { 63 }
    /// Biased exponent offset in `binary64` (`1023`).
    @inlinable @inline(__always) static var exponentBias: Int { 1023 }

    // MARK: - Powers of Two & Rounding

    /// Magic rounding constant `1.5 * 2^52` (`0x1.8p52`) — rounds to integer and parks two's complement at bit 0.
    @inlinable @inline(__always) static var magicRound: Double { 0x1.8p52 }
    /// `2^52` (`0x1.0p52`) — threshold where ULP reaches `1.0`.
    @inlinable @inline(__always) static var twoPow52: Double { 0x1.0p52 }
    /// `2^53` (`0x1.0p53`) — threshold above which every finite `Double` is an even integer.
    @inlinable @inline(__always) static var twoPow53: Double { 0x1.0p53 }
    /// `2^54` (`0x1.0p54`) — normalizes any subnormal `Double` into the normal range.
    @inlinable @inline(__always) static var subnormalScale: Double { 0x1.0p54 }
    /// `2^512` (`0x1.0p512`) — overflow-safe power-of-two scale factor.
    @inlinable @inline(__always) static var scaleUp512: Double { 0x1.0p512 }
    /// `2^-512` (`0x1.0p-512`) — underflow-safe power-of-two scale factor.
    @inlinable @inline(__always) static var scaleDown512: Double { 0x1.0p-512 }
    /// Largest `Double` strictly less than `1.0` (`1.0.nextDown = 1 - 2^-53`).
    @inlinable @inline(__always) static var oneMinusUlp: Double { 0x1.FFFF_FFFF_FFFF_Fp-1 }
}

/// Zero-overhead typed kernel threshold pairing a `binary64` cutoff with its exact IEEE-754 `UInt64`
/// bit pattern so kernels and test specs share a single compile-time-enforced source of truth.
@frozen
@usableFromInline
package struct SIMDThreshold: Sendable, Equatable {
    @usableFromInline
    package let value: Double

    @inlinable @inline(__always)
    package init(_ value: Double) {
        self.value = value
    }

    @inlinable @inline(__always)
    package init(bitPattern: UInt64) {
        self.value = Double(bitPattern: bitPattern)
    }

    @inlinable @inline(__always)
    package static var zero: Self { Self(0.0) }

    @inlinable @inline(__always)
    package static var one: Self { Self(1.0) }

    @inlinable @inline(__always)
    package var bits: UInt64 { value.bitPattern }

    @inlinable @inline(__always)
    package var splat: SIMD2<Double> { SIMD2<Double>(repeating: value) }

    @inlinable @inline(__always)
    package var bitsSplat: SIMD2<UInt64> { SIMD2<UInt64>(repeating: value.bitPattern) }

    @inlinable @inline(__always)
    package static prefix func - (rhs: Self) -> Self { Self(-rhs.value) }
}

/// Shared high-precision mathematical constants reused across `SwiftSIMDMath` kernels.
@usableFromInline
enum MathConstants {
    // MARK: - Pi & Angles

    /// `pi` high 53 bits.
    @inlinable @inline(__always) static var piHi: Double { 3.14159265358979312e+00 }
    /// `pi` low 53 bits.
    @inlinable @inline(__always) static var piLo: Double { 1.22464679914735321e-16 }
    /// `pi / 2` high 53 bits.
    @inlinable @inline(__always) static var halfPiHi: Double { 1.57079632679489656e+00 }
    /// `pi / 2` low 53 bits.
    @inlinable @inline(__always) static var halfPiLo: Double { 6.12323399573676604e-17 }
    /// `pi / 2` third Cody-Waite tail term.
    @inlinable @inline(__always) static var halfPi3: Double { -1.49738490485916983e-33 }
    /// `pi / 4` high 53 bits.
    @inlinable @inline(__always) static var quarterPiHi: Double { 7.85398163397448279e-01 }
    /// `pi / 4` low 53 bits.
    @inlinable @inline(__always) static var quarterPiLo: Double { 3.06161699786838302e-17 }
    /// `1 / pi`.
    @inlinable @inline(__always) static var invPi: Double { 3.183098861837906715e-01 }
    /// `2 / pi` (Cody-Waite quadrant multiplier).
    @inlinable @inline(__always) static var twoOverPi: Double { 6.36619772367581382e-01 }
    /// `tan(pi / 8) = sqrt(2) - 1`.
    @inlinable @inline(__always) static var tanPiOver8: Double { 4.14213562373095049e-01 }
    /// `tan(3 * pi / 8) = sqrt(2) + 1`.
    @inlinable @inline(__always) static var tan3PiOver8: Double { 2.41421356237309505e+00 }

    // MARK: - Logarithms

    /// `ln(2)` Cody-Waite high part with 11 trailing zero bits so `k * ln2SplitHi` is exact without FMA.
    @inlinable @inline(__always) static var ln2SplitHi: Double { 0x1.62e42fefa3800p-1 }
    /// `ln(2)` Cody-Waite low tail paired with `ln2SplitHi`.
    @inlinable @inline(__always) static var ln2SplitLo: Double { 0x1.ef35793c76730p-45 }
    /// Full 53-bit `ln(2)` high part paired with `ln2Lo` for FMA `addingProduct`.
    @inlinable @inline(__always) static var ln2Hi: Double { 6.93147180559945286e-01 }
    /// Full 53-bit `ln(2)` low tail paired with `ln2Hi` for FMA `addingProduct`.
    @inlinable @inline(__always) static var ln2Lo: Double { 2.31904681384629956e-17 }

    /// `1 / ln(2) = log2(e)` high 53 bits.
    @inlinable @inline(__always) static var log2EHi: Double { 0x1.71547652b82fep+0 }
    /// `1 / ln(2) = log2(e)` low 53 bits.
    @inlinable @inline(__always) static var log2ELo: Double { 0x1.777d0ffda0d24p-56 }

    /// `ln(10)` (53 bits).
    @inlinable @inline(__always) static var ln10: Double { 0x1.26bb1bbb55516p+1 }
    /// `1 / ln(10) = log10(e)` high 53 bits.
    @inlinable @inline(__always) static var invLn10Hi: Double { 4.34294481903251817e-01 }
    /// `1 / ln(10) = log10(e)` low 53 bits.
    @inlinable @inline(__always) static var invLn10Lo: Double { 1.09831965021676507e-17 }
    /// `log10(2)` high bits (Cody-Waite split).
    @inlinable @inline(__always) static var log10Of2Hi: Double { 0x1.34413509f7800p-2 }
    /// `log10(2)` low tail (Cody-Waite split).
    @inlinable @inline(__always) static var log10Of2Lo: Double { 0x1.fef311f12b358p-46 }

    /// `ln(pi)` high 53 bits.
    @inlinable @inline(__always) static var lnPiHi: Double { 0x1.250d048e7a1bdp+0 }
    /// `ln(pi)` low 53 bits (negative signed tail).
    @inlinable @inline(__always) static var lnPiLo: Double { -0x1.2da597517f09bp-56 }
    /// `0.5 * ln(2 * pi)` (53-bit nearest-rounded).
    @inlinable @inline(__always) static var halfLn2Pi: Double { 9.18938533204672742e-01 }
    /// `0.5 * ln(2 * pi)` high 53 bits.
    @inlinable @inline(__always) static var halfLn2PiHi: Double { 0x1.d67f1c864beb5p-1 }
    /// `0.5 * ln(2 * pi)` low 53 bits (negative signed tail).
    @inlinable @inline(__always) static var halfLn2PiLo: Double { -0x1.65b5a1b7ff5dfp-55 }
    /// `0.5 * log2(2 * pi)` high 53 bits.
    @inlinable @inline(__always) static var halfLog2TwoPiHi: Double { 0x1.536439a4c6efcp+0 }
    /// `0.5 * log2(2 * pi)` low 53 bits.
    @inlinable @inline(__always) static var halfLog2TwoPiLo: Double { -0x1.49e49a361efebp-54 }

    // MARK: - Roots

    /// `sqrt(2)`.
    @inlinable @inline(__always) static var sqrt2: Double { 1.4142135623730950488 }
    /// `2^(1/3)`.
    @inlinable @inline(__always) static var cbrt2: Double { 1.25992104989487319e+00 }
    /// `4^(1/3)`.
    @inlinable @inline(__always) static var cbrt4: Double { 1.58740105196819958e+00 }
}
