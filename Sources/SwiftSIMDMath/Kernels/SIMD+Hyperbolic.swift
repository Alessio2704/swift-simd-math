// MARK: - SIMD Hyperbolic & Inverse Hyperbolic Math: sinh, cosh, tanh, asinh, acosh, atanh (<= 2 ULP, Pure Swift IEEE-754)

/// Even degree-12 Taylor coefficients for `cosh(r) - 1` on `r in [-ln(2)/2, ln(2)/2]`.
///
/// Used by `cosh` and `sinh` after `ln(2)` range reduction (`|r| <= 0.3466`). Because `cosh(r)`
/// is even, only even powers appear, keeping truncation error `< 0.02 ULP`:
///
///     cosh(r) - 1 = r^2 * (c2 + c4*r^2 + c6*r^4 + c8*r^6 + c10*r^8 + c12*r^10)
///
/// where `c_{2k} = 1 / (2k)!`.
@usableFromInline
enum CoshTaylorPoly {
    /// `1 / 2!` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { 0.5 }
    /// `1 / 4!` (`r^4` term).
    @inlinable @inline(__always) static var c4: Double { 4.16666666666666644e-02 }
    /// `1 / 6!` (`r^6` term).
    @inlinable @inline(__always) static var c6: Double { 1.38888888888888894e-03 }
    /// `1 / 8!` (`r^8` term).
    @inlinable @inline(__always) static var c8: Double { 2.48015873015873016e-05 }
    /// `1 / 10!` (`r^10` term).
    @inlinable @inline(__always) static var c10: Double { 2.75573192239858925e-07 }
    /// `1 / 12!` (`r^12` term).
    @inlinable @inline(__always) static var c12: Double { 2.08767569878680990e-09 }
}

/// Odd degree-13 Taylor coefficients for `sinh(r) - r` on `r in [-ln(2)/2, ln(2)/2]`.
///
/// Used alongside `CoshTaylorPoly` after `ln(2)` range reduction (`|r| <= 0.3466`), achieving
/// `< 0.002 ULP` truncation error before exponent scaling:
///
///     sinh(r) - r = r^3 * (c3 + c5*r^2 + c7*r^4 + c9*r^6 + c11*r^8 + c13*r^10)
///
/// where `c_{2k+1} = 1 / (2k + 1)!`.
@usableFromInline
enum SinhTaylorPoly {
    /// `1 / 3!` (`r^3` term).
    @inlinable @inline(__always) static var c3: Double { 1.66666666666666657e-01 }
    /// `1 / 5!` (`r^5` term).
    @inlinable @inline(__always) static var c5: Double { 8.33333333333333322e-03 }
    /// `1 / 7!` (`r^7` term).
    @inlinable @inline(__always) static var c7: Double { 1.98412698412698413e-04 }
    /// `1 / 9!` (`r^9` term).
    @inlinable @inline(__always) static var c9: Double { 2.75573192239858925e-06 }
    /// `1 / 11!` (`r^11` term).
    @inlinable @inline(__always) static var c11: Double { 2.50521083854417188e-08 }
    /// `1 / 13!` (`r^13` term).
    @inlinable @inline(__always) static var c13: Double { 1.60590438368216146e-10 }
}

/// Degree-13 odd Minimax coefficients for `asinh(x)` on `|x| < 0.125`.
///
/// Used by `asinhFinite` for tiny `|x|` where `ln(x + sqrt(1 + x^2))` would suffer cancellation:
///
///     asinh(x) = x + x^3 * (c3 + c5*t + c7*t^2 + c9*t^3 + c11*t^4 + c13*t^5),   t = x^2
@usableFromInline
enum AsinhPoly {
    /// `x^3` minimax coefficient (`~-1 / 6`).
    @inlinable @inline(__always) static var c3: Double { -1.66666666666666574e-01 }
    /// `x^5` minimax coefficient (`~+3 / 40`).
    @inlinable @inline(__always) static var c5: Double { 7.49999999995599881e-02 }
    /// `x^7` minimax coefficient (`~-15 / 336`).
    @inlinable @inline(__always) static var c7: Double { -4.46428568140086329e-02 }
    /// `x^9` minimax coefficient.
    @inlinable @inline(__always) static var c9: Double { 3.03818544743809718e-02 }
    /// `x^11` minimax coefficient.
    @inlinable @inline(__always) static var c11: Double { -2.23610133962920017e-02 }
    /// `x^13` minimax coefficient.
    @inlinable @inline(__always) static var c13: Double { 1.67137154220973749e-02 }
}

/// Domain-threshold and exponent-bias constants for hyperbolic and inverse hyperbolic functions.
///
/// Controls fast-path bounds (`|x| < 708` for `sinh`/`cosh`, `|x| < 20` for `tanh`,
/// `|x| < 2^28` for `asinh`/`acosh`), polynomial/asymptotic crossovers, and the `2^(±k - 1)`
/// half-exponent bias (`1022`) used by `sinhPositiveFast`.
/// Degree-15 odd Taylor polynomial coefficients for `tanh(x)` on `|x| < 0.125` (`<= 0.51 ULP`).
@usableFromInline
enum TanhTinyPoly {
    @inlinable @inline(__always) static var c3: Double { -1.0 / 3.0 }
    @inlinable @inline(__always) static var c5: Double { 2.0 / 15.0 }
    @inlinable @inline(__always) static var c7: Double { -17.0 / 315.0 }
    @inlinable @inline(__always) static var c9: Double { 62.0 / 2835.0 }
    @inlinable @inline(__always) static var c11: Double { -1382.0 / 155_925.0 }
    @inlinable @inline(__always) static var c13: Double { 21_844.0 / 6_081_075.0 }
    @inlinable @inline(__always) static var c15: Double { -929_569.0 / 638_512_875.0 }
}

@usableFromInline
package enum HyperbolicConstants {
    /// Large-argument regime start (`708.0`) where `sinh(x) ≈ cosh(x) ≈ exp(x)/2` uses split scaling.
    @inlinable @inline(__always) package static var sinhCoshFastBound: SIMDThreshold { SIMDThreshold(708.0) }
    /// Overflow bound (`711.0 > ln(2 * DBL_MAX)`) where `sinh`/`cosh` saturate to `Infinity`.
    @inlinable @inline(__always) package static var sinhCoshOverflowLimit: SIMDThreshold { SIMDThreshold(711.0) }
    /// Half-exponent bias (`1022 = exponentBias - 1`) forming `2^(±k - 1)` in `sinhPositiveFast`.
    @inlinable @inline(__always) static var halfExpBias: Int64 { 1022 }
    /// Safe clamp value (`20.0`) where `tanh(|x|)` saturates to `1.0`.
    @inlinable @inline(__always) package static var tanhMaxClamp: SIMDThreshold { SIMDThreshold(20.0) }
    /// Small-argument threshold (`0.125`) below which `tanh` blends branchless degree-15 Taylor `TanhTinyPoly`.
    @inlinable @inline(__always) package static var tanhPolyBound: SIMDThreshold { SIMDThreshold(0.125) }
    /// Tiny-argument threshold (`0.125`) below which `asinh` uses `AsinhPoly`.
    @inlinable @inline(__always) package static var asinhPolyBound: SIMDThreshold { SIMDThreshold(0.125) }
    /// Asymptotic threshold `2^28` (`0x1.0p28`) where `asinh`/`acosh` simplify to `ln(2 * |x|)`.
    @inlinable @inline(__always) package static var invHypFastBound: SIMDThreshold { SIMDThreshold(0x1.0p28) }
}

extension SIMDMath {
    // MARK: - Public API: sinh, cosh, tanh

    /// Evaluates IEEE-754 `sinh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & IEEE754.absMask
        if _slowPath(any(absBits .>= HyperbolicConstants.sinhCoshFastBound.bitsSplat)) {
            return sinhCold(x)
        }
        let signBit = bits & IEEE754.signMask
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let mag = sinhPositiveFast(ax)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `sinh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: sinh(x.lowHalf), highHalf: sinh(x.highHalf))
    }

    /// Evaluates IEEE-754 `sinh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: sinh(x.lowHalf), highHalf: sinh(x.highHalf))
    }

    /// Evaluates IEEE-754 `cosh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cosh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        if _slowPath(any(absBits .>= HyperbolicConstants.sinhCoshFastBound.bitsSplat)) {
            return coshCold(x)
        }
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let e = expFast(ax, table: table)
        return SIMD2<Double>(repeating: 0.5) * (e + SIMD2<Double>(repeating: 1.0) / e)
    }

    /// Evaluates IEEE-754 `cosh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cosh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: cosh(x.lowHalf), highHalf: cosh(x.highHalf))
    }

    /// Evaluates IEEE-754 `cosh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cosh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: cosh(x.lowHalf), highHalf: cosh(x.highHalf))
    }

    /// Evaluates IEEE-754 `tanh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let absBits = bits & IEEE754.absMask
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let isLarge = absBits .>= HyperbolicConstants.tanhMaxClamp.bitsSplat
        let safeAx = ax.replacing(
            with: HyperbolicConstants.tanhMaxClamp.splat,
            where: isLarge
        )
        let q = expm1Fast(safeAx + safeAx, table: table)
        let denom = q + SIMD2<Double>(repeating: 2.0)
        let isSmall = q .< SIMD2<Double>(repeating: 2.0)
        let num = SIMD2<Double>(repeating: -2.0).replacing(with: q, where: isSmall)
        let base = SIMD2<Double>(repeating: 1.0).replacing(with: 0.0, where: isSmall)
        let raw = base + num / denom
        let ax2 = ax * ax
        let ax4 = ax2 * ax2
        let tp01 = SIMD2<Double>(repeating: TanhTinyPoly.c3)
            .addingProduct(ax2, SIMD2<Double>(repeating: TanhTinyPoly.c5))
        let tp23 = SIMD2<Double>(repeating: TanhTinyPoly.c7)
            .addingProduct(ax2, SIMD2<Double>(repeating: TanhTinyPoly.c9))
        let tp45 = SIMD2<Double>(repeating: TanhTinyPoly.c11)
            .addingProduct(ax2, SIMD2<Double>(repeating: TanhTinyPoly.c13))
            .addingProduct(ax4, SIMD2<Double>(repeating: TanhTinyPoly.c15))
        let tinyPoly = ax.addingProduct(ax * ax2, tp01.addingProduct(ax4, tp23.addingProduct(ax4, tp45)))
        let isTiny = ax .< HyperbolicConstants.tanhPolyBound.splat
        let rawWithTiny = raw.replacing(with: tinyPoly, where: isTiny)
        let mag = rawWithTiny.replacing(with: SIMD2<Double>(repeating: 1.0), where: isLarge)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `tanh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: tanh(x.lowHalf), highHalf: tanh(x.highHalf))
    }

    /// Evaluates IEEE-754 `tanh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: tanh(x.lowHalf), highHalf: tanh(x.highHalf))
    }

    // MARK: - Fast Positive Kernels

    @inlinable
    @inline(__always)
    static func sinhPositiveFast(_ ax: SIMD2<Double>) -> SIMD2<Double> {
        let invLn2 = SIMD2<Double>(repeating: MathConstants.log2EHi)
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2Hi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2Lo)

        let k = (ax * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = ax.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let r2 = r * r
        let r4 = r2 * r2

        // Even degree-12 Taylor polynomial for cosh(r) - 1 on |r| <= ln(2)/2 (< 0.02 ULP).
        let pc01 = SIMD2<Double>(repeating: CoshTaylorPoly.c2)
            .addingProduct(r2, SIMD2<Double>(repeating: CoshTaylorPoly.c4))
        let pc23 = SIMD2<Double>(repeating: CoshTaylorPoly.c6)
            .addingProduct(r2, SIMD2<Double>(repeating: CoshTaylorPoly.c8))
        let pc45 = SIMD2<Double>(repeating: CoshTaylorPoly.c10)
            .addingProduct(r2, SIMD2<Double>(repeating: CoshTaylorPoly.c12))
        let coshM1 = r2 * pc01.addingProduct(r4, pc23.addingProduct(r4, pc45))

        // Odd degree-13 Taylor polynomial for sinh(r) - r on |r| <= ln(2)/2 (< 0.002 ULP).
        let ps01 = SIMD2<Double>(repeating: SinhTaylorPoly.c3)
            .addingProduct(r2, SIMD2<Double>(repeating: SinhTaylorPoly.c5))
        let ps23 = SIMD2<Double>(repeating: SinhTaylorPoly.c7)
            .addingProduct(r2, SIMD2<Double>(repeating: SinhTaylorPoly.c9))
        let ps45 = SIMD2<Double>(repeating: SinhTaylorPoly.c11)
            .addingProduct(r2, SIMD2<Double>(repeating: SinhTaylorPoly.c13))
        let sinhTail = (r * r2) * ps01.addingProduct(r4, ps23.addingProduct(r4, ps45))

        // sPos = 2^(k-1), sNeg = 2^(-k-1); valid normal powers of 2 for all 0 <= k <= 1021 (|x| < 708).
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let kShift = unsafeBitCast(k + magic, to: SIMD2<Int64>.self) &<< Int64(IEEE754.mantissaBits)
        let bias = SIMD2<Int64>(repeating: HyperbolicConstants.halfExpBias << IEEE754.mantissaBits)
        let sPos = unsafeBitCast(bias &+ kShift, to: SIMD2<Double>.self)
        let sNeg = unsafeBitCast(bias &- kShift, to: SIMD2<Double>.self)
        let a = sPos - sNeg
        let b = sPos + sNeg
        return a.addingProduct(b, r) + (a * coshM1).addingProduct(b, sinhTail)
    }

    @usableFromInline
    @inline(never)
    static func sinhCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let ax = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isOverflow = ax .> HyperbolicConstants.sinhCoshOverflowLimit.splat
        let isLarge =
            (ax .>= HyperbolicConstants.sinhCoshFastBound.splat) .& .!isOverflow .& .!isNaN
        let skipSmall = isNaN .| isOverflow .| isLarge
        var mag = SIMD2<Double>.zero
        if !all(skipSmall) {
            mag = sinhPositiveFast(ax.replacing(with: 0.0, where: skipSmall))
        }
        if any(isLarge) {
            let safeLarge = ax.replacing(
                with: HyperbolicConstants.sinhCoshFastBound.splat,
                where: .!isLarge
            )
            mag = mag.replacing(with: halfExpLarge(safeLarge), where: isLarge)
        }
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: isNaN)
    }

    @usableFromInline
    @inline(never)
    static func coshCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let ax = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isOverflow = ax .> HyperbolicConstants.sinhCoshOverflowLimit.splat
        let isLarge =
            (ax .>= HyperbolicConstants.sinhCoshFastBound.splat) .& .!isOverflow .& .!isNaN
        let safeSmall = ax.replacing(with: 0.0, where: isNaN .| isOverflow .| isLarge)

        let e = expFast(safeSmall, table: Self.expTablePointer.pointer)
        var mag = SIMD2<Double>(repeating: 0.5) * (e + SIMD2<Double>(repeating: 1.0) / e)
        if any(isLarge) {
            let safeLarge = ax.replacing(
                with: HyperbolicConstants.sinhCoshFastBound.splat,
                where: .!isLarge
            )
            mag = mag.replacing(with: halfExpLarge(safeLarge), where: isLarge)
        }
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        return mag.replacing(with: x + x, where: isNaN)
    }

    @inline(__always)
    private static func halfExpLarge(_ a: SIMD2<Double>) -> SIMD2<Double> {
        let invLn2 = SIMD2<Double>(repeating: MathConstants.log2EHi)
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2Hi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2Lo)
        let k = (a * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = a.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        return splitScalePow2(expPoly(r), k: k - SIMD2<Double>(repeating: 1.0))
    }

    // MARK: - Inverse Hyperbolic: asinh, acosh, atanh

    /// Evaluates IEEE-754 `asinh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asinh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & IEEE754.absMask
        // Inf or NaN -> cold path; all finite |x| (including |x| >= 2^28) run inline via a single mantissaLog.
        if _slowPath(any(absBits .>= SIMD2<UInt64>(repeating: IEEE754.infBits))) {
            return asinhCold(x)
        }
        let signBit = bits & IEEE754.signMask
        let mag = asinhFinite(absBits: absBits)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `asinh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asinh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: asinh(x.lowHalf), highHalf: asinh(x.highHalf))
    }

    @inlinable
    @inline(__always)
    static func asinhFinite(absBits: SIMD2<UInt64>) -> SIMD2<Double> {
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let one = SIMD2<Double>(repeating: 1.0)
        let isHuge = absBits .>= HyperbolicConstants.invHypFastBound.bitsSplat
        let safeAx = ax.replacing(with: one, where: isHuge)
        let a2 = safeAx * safeAx
        let arg = safeAx + a2 / (one + (one + a2).squareRoot())
        let (uMid, cMid) = twoSum(one, arg)

        let u = uMid.replacing(with: ax, where: isHuge)
        let c = cMid.replacing(with: 0.0, where: isHuge)
        let expBias = SIMD2<Int64>(repeating: Int64(IEEE754.exponentBias))
            .replacing(with: SIMD2<Int64>(repeating: Int64(IEEE754.exponentBias - 1)), where: isHuge)
        let (lnM, expInt) = mantissaLog(u, expBias: expBias)
        var mag = combineNaturalLog(lnM: lnM + c / u, expInt: expInt)

        let isTiny = safeAx .< HyperbolicConstants.asinhPolyBound.splat
        if any(isTiny) {
            let safeT = safeAx.replacing(with: 0.0, where: .!isTiny)
            let t = safeT * safeT
            let t2 = t * t
            let p01 = SIMD2<Double>(repeating: AsinhPoly.c3)
                .addingProduct(t, SIMD2<Double>(repeating: AsinhPoly.c5))
            let p23 = SIMD2<Double>(repeating: AsinhPoly.c7)
                .addingProduct(t, SIMD2<Double>(repeating: AsinhPoly.c9))
            let p45 = SIMD2<Double>(repeating: AsinhPoly.c11)
                .addingProduct(t, SIMD2<Double>(repeating: AsinhPoly.c13))
            let q = p01.addingProduct(t2, p23).addingProduct(t2 * t2, p45)
            mag = mag.replacing(with: safeT.addingProduct(safeT * t, q), where: isTiny)
        }
        return mag
    }

    /// Evaluates IEEE-754 `asinh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asinh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: asinh(x.lowHalf), highHalf: asinh(x.highHalf))
    }

    /// Evaluates IEEE-754 `acosh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acosh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let valid =
            (x .>= SIMD2<Double>(repeating: 1.0))
            .& (x .< SIMD2<Double>(repeating: .infinity))
        if _slowPath(any(.!valid)) {
            return acoshCold(x)
        }
        return acoshFinite(x)
    }

    /// Evaluates IEEE-754 `acosh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acosh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: acosh(x.lowHalf), highHalf: acosh(x.highHalf))
    }

    @inlinable
    @inline(__always)
    static func acoshFinite(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let isHuge = x .>= HyperbolicConstants.invHypFastBound.splat
        let safeX = x.replacing(with: one, where: isHuge)
        let t = safeX - one
        let t2 = t + t
        let (tSq, tSqErr) = twoProd(t, t)
        let (rad, radErr) = twoSum(t2, tSq)
        let radLo = radErr + tSqErr
        let sq = rad.squareRoot()
        let sqDen = (sq + sq).replacing(with: one, where: sq .== .zero)
        let sqErr = (rad.addingProduct(-sq, sq) + radLo) / sqDen
        let (arg, argBaseErr) = fastTwoSum(sq, t)
        let argErr = argBaseErr + sqErr

        let (uMid, cMid) = twoSum(one, arg)
        let u = uMid.replacing(with: x, where: isHuge)
        let c = cMid.replacing(with: 0.0, where: isHuge)
        let err = argErr.replacing(with: 0.0, where: isHuge)
        let expBias = SIMD2<Int64>(repeating: Int64(IEEE754.exponentBias))
            .replacing(with: SIMD2<Int64>(repeating: Int64(IEEE754.exponentBias - 1)), where: isHuge)
        let (lnM, expInt) = mantissaLog(u, expBias: expBias)
        return combineNaturalLog(lnM: lnM + (c + err) / u, expInt: expInt)
    }

    /// Evaluates IEEE-754 `acosh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acosh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: acosh(x.lowHalf), highHalf: acosh(x.highHalf))
    }

    /// Evaluates IEEE-754 `atanh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atanh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & IEEE754.absMask
        // Threshold |x| >= 1.0 (0x3FF0_0000_0000_0000) or NaN -> cold path
        if _slowPath(any(absBits .>= SIMD2<UInt64>(repeating: IEEE754.oneBits))) {
            return atanhCold(x)
        }
        let signBit = bits & IEEE754.signMask
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let mag = SIMD2<Double>(repeating: 0.5) * log1pFast((ax + ax) / (SIMD2<Double>(repeating: 1.0) - ax))
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `atanh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atanh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: atanh(x.lowHalf), highHalf: atanh(x.highHalf))
    }

    /// Evaluates IEEE-754 `atanh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atanh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: atanh(x.lowHalf), highHalf: atanh(x.highHalf))
    }

    // MARK: - Cold Paths (Domain Boundaries, Inf, NaN)

    @usableFromInline
    @inline(never)
    static func asinhCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let absBits = bits & IEEE754.absMask
        let isNaN = x .!= x
        let isInf = absBits .== SIMD2<UInt64>(repeating: IEEE754.infBits)
        let safeAbsBits = absBits.replacing(with: IEEE754.oneBits, where: isNaN .| isInf)

        var mag = asinhFinite(absBits: safeAbsBits)
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isInf)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: isNaN)
    }

    @usableFromInline
    @inline(never)
    static func acoshCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let isNaN = x .!= x
        let isDomainErr = x .< one
        let isInf = x .== SIMD2<Double>(repeating: .infinity)
        let safeFinite = x.replacing(with: one, where: isNaN .| isDomainErr .| isInf)

        var result = acoshFinite(safeFinite)
        result = result.replacing(with: SIMD2<Double>(repeating: .nan), where: isDomainErr)
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isInf)
        return result.replacing(with: x + x, where: isNaN)
    }

    @usableFromInline
    @inline(never)
    static func atanhCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let ax = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)
        let one = SIMD2<Double>(repeating: 1.0)
        let isNaN = x .!= x
        let isOne = ax .== one
        let isDomainErr = ax .> one
        let safe = ax.replacing(with: 0.0, where: isNaN .| isOne .| isDomainErr)

        var mag = SIMD2<Double>(repeating: 0.5) * log1pFast((safe + safe) / (one - safe))
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOne)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: SIMD2<Double>(repeating: .nan), where: isDomainErr)
            .replacing(with: x + x, where: isNaN)
    }
}
