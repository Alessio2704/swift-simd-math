// MARK: - Shared Inline SIMD Math Helpers

/// Degree-5 Taylor coefficients for `exp(r) - 1` on `|r| <= ln(2) / 256` (`~0.00271`).
///
/// Used by `exp`, `expFast`, `expm1Fast`, `exp10`, and `expm1` after 128-entry table reduction.
/// Because `|r| <= 0.00271`, the dropped `r^6 / 6!` term is `< 2^-59` (`< 0.01 ULP`):
///
///     exp(r) - 1 = r + r^2 * (c2 + c3*r + c4*r^2 + c5*r^3)
@usableFromInline
enum ExpTailPoly {
    /// `1 / 2!` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { 0.5 }
    /// `1 / 3!` (`r^3` term).
    @inlinable @inline(__always) static var c3: Double { 0x1.5555555555555p-3 }
    /// `1 / 4!` (`r^4` term).
    @inlinable @inline(__always) static var c4: Double { 0x1.5555555555555p-5 }
    /// `1 / 5!` (`r^5` term).
    @inlinable @inline(__always) static var c5: Double { 0x1.1111111111111p-7 }
}

/// Degree-5 Taylor coefficients `(ln 2)^k / k!` for `(2^r - 1) / r` on `|r| <= 1 / 256`.
///
/// Shared by `exp2`, `pow` (`exp2TableFast` / `exp2SplitScale`), and `tgamma` after 128-entry
/// table reduction so `2^r - 1` preserves full precision before FMA recombination:
///
///     2^r - 1 = r * (c1 + c2*r + c3*r^2 + c4*r^3 + c5*r^4)
@usableFromInline
enum Exp2TailPoly {
    /// `ln(2)` (`r^1` term).
    @inlinable @inline(__always) static var c1: Double { 0x1.62e42fefa39efp-1 }
    /// `(ln 2)^2 / 2!` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { 0x1.ebfbdff82c58fp-3 }
    /// `(ln 2)^3 / 3!` (`r^3` term).
    @inlinable @inline(__always) static var c3: Double { 0x1.c6b08d704a0c0p-5 }
    /// `(ln 2)^4 / 4!` (`r^4` term).
    @inlinable @inline(__always) static var c4: Double { 0x1.3b2ab6fba4e77p-7 }
    /// `(ln 2)^5 / 5!` (`r^5` term).
    @inlinable @inline(__always) static var c5: Double { 0x1.5d87fe78a6731p-10 }
}

/// Degree 2..7 Taylor coefficients for `ln(1 + r) - r` on `|r| <= 1 / 256` (`~0.0039`).
///
/// Shared by `logGalPoly` (`SIMD+Logarithmic` and `SIMD+Gamma`) after 128-entry Gal table reduction
/// (`r = z * invC - 1`). Because `|r| <= 2^-8`, stopping at `r^7` keeps truncation error `< 2^-59` (`< 0.01 ULP`):
///
///     ln(1 + r) = r + r^2 * (c2 + c3*r + c4*r^2 + c5*r^3 + c6*r^4 + c7*r^5)
///
/// where `c_k = (-1)^(k - 1) / k`.
@usableFromInline
enum LogGalPoly {
    /// `-1 / 2` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { -0.5 }
    /// `+1 / 3` (`r^3` term).
    @inlinable @inline(__always) static var c3: Double { 0x1.5555555555555p-2 }
    /// `-1 / 4` (`r^4` term).
    @inlinable @inline(__always) static var c4: Double { -0.25 }
    /// `+1 / 5` (`r^5` term).
    @inlinable @inline(__always) static var c5: Double { 0x1.999999999999ap-3 }
    /// `-1 / 6` (`r^6` term).
    @inlinable @inline(__always) static var c6: Double { -0x1.5555555555555p-3 }
    /// `+1 / 7` (`r^7` term).
    @inlinable @inline(__always) static var c7: Double { 0x1.2492492492492p-3 }
}

/// Degree-17 odd Taylor/Minimax coefficients for `sin(pi * f)` on `f in [-0.5, 0.5]`.
///
/// Shared by `evalSinPiHalf` (`sinpi`, `cospi`, and `Gamma` reflection) and compensated `sin(pi * f)`.
/// Keeping `pi * f` split into `(piHi, piLo)` and evaluating `f^5 .. f^17` preserves `<= 2 ULP` across `[-0.5, 0.5]`:
///
///     sin(pi * f) = piHi*f + (piLo*f + c3*f^3 + f^5 * (c5 + c7*f^2 + ... + c17*f^12))
@usableFromInline
enum SinPiHalfPoly {
    /// `-pi^3 / 3!` (`f^3` term).
    @inlinable @inline(__always) static var c3: Double { -5.16771278004997026e+00 }
    /// Low 53 bits of `-pi^3 / 3!` paired with `c3` for compensated `sin(pi * f)` in `Gamma`.
    @inlinable @inline(__always) static var c3Lo: Double { 2.26656228257894474e-16 }
    /// `+pi^5 / 5!` (`f^5` term).
    @inlinable @inline(__always) static var c5: Double { 2.55016403987734508e+00 }
    /// `-pi^7 / 7!` (`f^7` term).
    @inlinable @inline(__always) static var c7: Double { -5.99264529320726380e-01 }
    /// `+pi^9 / 9!` (`f^9` term).
    @inlinable @inline(__always) static var c9: Double { 8.21458866069244426e-02 }
    /// `-pi^11 / 11!` (`f^11` term).
    @inlinable @inline(__always) static var c11: Double { -7.37043084476165806e-03 }
    /// `+pi^13 / 13!` (`f^13` term).
    @inlinable @inline(__always) static var c13: Double { 4.66301650775197856e-04 }
    /// `-pi^15 / 15!` (`f^15` term).
    @inlinable @inline(__always) static var c15: Double { -2.19085642294756898e-05 }
    /// `+pi^17 / 17!` (`f^17` term).
    @inlinable @inline(__always) static var c17: Double { 7.75374162400719320e-07 }
}

extension SIMDMath {
    /// Evaluates `exp(r) - 1` on `|r| <= ln(2) / 256` via degree-5 Taylor Estrin (`< 0.01 ULP`).
    ///
    /// Shared by `exp`, `expFast`, `expm1Fast`, `exp10`, and `expm1`.
    @inlinable
    @inline(__always)
    static func expTailPoly(_ r: SIMD2<Double>) -> SIMD2<Double> {
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: ExpTailPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpTailPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c5))
        return r.addingProduct(r2, p01.addingProduct(r2, p23))
    }

    /// Evaluates `2^f - 1` on `[-1/256, 1/256]` via degree-5 Taylor Estrin (`< 0.005 ULP`).
    ///
    /// Shared by `exp2` and `pow`.
    @inlinable
    @inline(__always)
    static func exp2PolyMinusOne(_ f: SIMD2<Double>) -> SIMD2<Double> {
        let f2 = f * f
        let p01 = SIMD2<Double>(repeating: Exp2TailPoly.c1)
            .addingProduct(f, SIMD2<Double>(repeating: Exp2TailPoly.c2))
        let p23 = SIMD2<Double>(repeating: Exp2TailPoly.c3)
            .addingProduct(f, SIMD2<Double>(repeating: Exp2TailPoly.c4))
        let high = p23.addingProduct(f2, SIMD2<Double>(repeating: Exp2TailPoly.c5))
        return f * p01.addingProduct(f2, high)
    }

    /// Evaluates `ln(1 + r) - r` on `|r| <= 1 / 256` via degree-7 Taylor Estrin (`< 0.01 ULP`).
    ///
    /// Shared by `mantissaLogGalReduced` (`SIMD+Logarithmic`) and `mantissaLogGalScalarHiLo` (`SIMD+Gamma`).
    @inlinable
    @inline(__always)
    static func logGalPoly(_ r: SIMD2<Double>) -> SIMD2<Double> {
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = SIMD2<Double>(repeating: LogGalPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: LogGalPoly.c3))
        let p23 = SIMD2<Double>(repeating: LogGalPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: LogGalPoly.c5))
        let p45 = SIMD2<Double>(repeating: LogGalPoly.c6)
            .addingProduct(r, SIMD2<Double>(repeating: LogGalPoly.c7))
        return r2 * p01.addingProduct(r2, p23).addingProduct(r4, p45)
    }

    /// Evaluates the degree-7 Gal logarithm polynomial `log(1 + r) - r` for scalar `Double`.
    @inlinable
    @inline(__always)
    static func logGalPoly(_ r: Double) -> Double {
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = LogGalPoly.c2.addingProduct(r, LogGalPoly.c3)
        let p23 = LogGalPoly.c4.addingProduct(r, LogGalPoly.c5)
        let p45 = LogGalPoly.c6.addingProduct(r, LogGalPoly.c7)
        return r2 * p01.addingProduct(r2, p23).addingProduct(r4, p45)
    }

    /// Evaluates `sin(pi * f)` for `f in [-0.5, 0.5]` using an FMA-fused Estrin polynomial (`<= 2 ULP`).
    ///
    /// Shared by `sinpi`, `cospi` (`SIMD+PiTrig`), and `Gamma` reflection (`SIMD+Gamma`).
    @inlinable
    @inline(__always)
    static func evalSinPiHalf(_ f: SIMD2<Double>) -> SIMD2<Double> {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4

        let r01 = SIMD2<Double>(repeating: SinPiHalfPoly.c5)
            .addingProduct(f2, SIMD2<Double>(repeating: SinPiHalfPoly.c7))
        let r23 = SIMD2<Double>(repeating: SinPiHalfPoly.c9)
            .addingProduct(f2, SIMD2<Double>(repeating: SinPiHalfPoly.c11))
        let r46 = SIMD2<Double>(repeating: SinPiHalfPoly.c13)
            .addingProduct(f2, SIMD2<Double>(repeating: SinPiHalfPoly.c15))
            .addingProduct(f4, SIMD2<Double>(repeating: SinPiHalfPoly.c17))
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let tail = (f * SIMD2<Double>(repeating: MathConstants.piLo))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD2<Double>(repeating: SinPiHalfPoly.c3))
        return mid.addingProduct(f, SIMD2<Double>(repeating: MathConstants.piHi))
    }
}
