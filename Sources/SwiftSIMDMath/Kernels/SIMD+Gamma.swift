// MARK: - SIMD Gamma Functions: lgamma & tgamma (<= 2 ULP, Pure Swift IEEE-754)

/// Degree-6 Minimax coefficients in `w = 1 / x^2` for the asymptotic Stirling remainder `x * R(x)` on `x >= 8`.
///
/// Used by `stirlingPoly` (`w in [0, 1/64]`) for both `lgamma` and `tgamma` (`<= 2 ULP`):
///
///     ln(Gamma(x)) = (x - 0.5)*ln(x) - x + 0.5*ln(2*pi) + (1 / x) * (c0 + c1*w + ... + c6*w^6)
@usableFromInline
enum StirlingPoly {
    /// `w^0` coefficient (`1 / 12`, Bernoulli `B_2 / 2`).
    @inlinable @inline(__always) static var c0: Double { 8.33333333333333287e-02 }
    /// `w^1` minimax coefficient (`~-1 / 360`).
    @inlinable @inline(__always) static var c1: Double { -2.77777777777398795e-03 }
    /// `w^2` minimax coefficient (`~+1 / 1260`).
    @inlinable @inline(__always) static var c2: Double { 7.93650789752405853e-04 }
    /// `w^3` minimax coefficient (`~-1 / 1680`).
    @inlinable @inline(__always) static var c3: Double { -5.95236584505704869e-04 }
    /// `w^4` minimax coefficient.
    @inlinable @inline(__always) static var c4: Double { 8.41470085250314707e-04 }
    /// `w^5` minimax coefficient.
    @inlinable @inline(__always) static var c5: Double { -1.89038299388771510e-03 }
    /// `w^6` minimax coefficient.
    @inlinable @inline(__always) static var c6: Double { 5.06590536015613224e-03 }
}

/// Degree-17 Minimax coefficients for `1 / Gamma(1.5 + t)` on `t in [-0.5, 0.5]`.
///
/// Used by `rgamma12PolyHiLo` for small positive `tgamma(x)` (`x < 8`) via recurrence
/// reduction into `[1.0, 2.0]` (`1.5 + t`), returning a compensated `(hi, lo)` pair:
///
///     1 / Gamma(1.5 + t) = c0 + c1*t + c2*t^2 + ... + c17*t^17
@usableFromInline
enum RGamma12Poly {
    /// `t^0` coefficient (`2 / sqrt(pi) = 1 / Gamma(1.5)`).
    @inlinable @inline(__always) static var c0: Double { 1.12837916709551256e+00 }
    /// `t^1` coefficient.
    @inlinable @inline(__always) static var c1: Double { -4.11745264452830981e-02 }
    /// `t^2` coefficient.
    @inlinable @inline(__always) static var c2: Double { -5.26654435525544473e-01 }
    /// `t^3` coefficient.
    @inlinable @inline(__always) static var c3: Double { 1.75102026043934572e-01 }
    /// `t^4` coefficient.
    @inlinable @inline(__always) static var c4: Double { 5.09668602477062263e-02 }
    /// `t^5` coefficient.
    @inlinable @inline(__always) static var c5: Double { -4.21551693685356180e-02 }
    /// `t^6` coefficient.
    @inlinable @inline(__always) static var c6: Double { 6.61289782681797472e-03 }
    /// `t^7` coefficient.
    @inlinable @inline(__always) static var c7: Double { 2.12073144257358482e-03 }
    /// `t^8` coefficient.
    @inlinable @inline(__always) static var c8: Double { -1.11073025446831587e-03 }
    /// `t^9` coefficient.
    @inlinable @inline(__always) static var c9: Double { 1.52357620754171662e-04 }
    /// `t^10` coefficient.
    @inlinable @inline(__always) static var c10: Double { 2.53552034610862564e-05 }
    /// `t^11` coefficient.
    @inlinable @inline(__always) static var c11: Double { -1.38968055640370449e-05 }
    /// `t^12` coefficient.
    @inlinable @inline(__always) static var c12: Double { 2.15621322023480843e-06 }
    /// `t^13` coefficient.
    @inlinable @inline(__always) static var c13: Double { 5.79415946563359662e-08 }
    /// `t^14` coefficient.
    @inlinable @inline(__always) static var c14: Double { -8.91747996362538821e-08 }
    /// `t^15` coefficient.
    @inlinable @inline(__always) static var c15: Double { 1.71076164952394848e-08 }
    /// `t^16` coefficient.
    @inlinable @inline(__always) static var c16: Double { -8.47527852114779266e-10 }
    /// `t^17` coefficient.
    @inlinable @inline(__always) static var c17: Double { -2.76936022375561989e-10 }
}

/// Domain bounds, table geometry, Stirling constants, and overflow/underflow limits for `lgamma` & `tgamma`.
///
/// - Small regime (`|x| < 8.0`): `lgamma` indexes the 209-entry `1/32`-spaced degree-6 `Q(u)` LUT
///   centered around `1.5`, while `tgamma` shifts into `[1.0, 2.0)` (at most `6` recurrence steps)
///   and evaluates `1 / Gamma(1.5 + t)`.
/// - Asymptotic Stirling regime (`x >= 8.0`): `lgamma` uses `0.5*ln(2*pi)` and `tgamma` evaluates
///   base-2 Stirling with `0.5*log2(2*pi)` and `exp2` split-scaling at `>= 1020.0`.
/// - Reflection regime (`x < 0`): uses `sin(pi * frac)` with asymptotic/exact cancellation guards.
@usableFromInline
enum GammaConstants {
    /// Positive normal range span (`0x7E20_0000_0000_0000`, `2^-1022 .. 2^996`) for `lgamma` fast path.
    @inlinable @inline(__always) static var lgammaFastRangeSpan: UInt64 { 0x7E20_0000_0000_0000 }
    /// Crossover (`8.0`) between small-argument table/recurrence and Stirling's asymptotic series.
    @inlinable @inline(__always) static var stirlingThreshold: Double { 8.0 }
    /// Safe dummy input (`10.0 >= 8.0`) for inactive Stirling lanes in mixed `tgamma` vectors.
    @inlinable @inline(__always) static var stirlingSafeDummy: Double { 10.0 }
    /// Center (`1.5`) of `[1.0, 2.0)` for `RGamma12Poly` and `lgammaSmallCore` intervals.
    @inlinable @inline(__always) static var smallPolyCenter: Double { 1.5 }
    /// Uniform `lgamma` LUT grid scale (`32.0` intervals per unit).
    @inlinable @inline(__always) static var lgammaTableScale: Double { 32.0 }
    /// Uniform `lgamma` LUT grid spacing (`0.03125 = 1 / 32`).
    @inlinable @inline(__always) static var lgammaTableStep: Double { 0.03125 }
    /// 8-bit table index mask (`255`) for `lgammaTable`.
    @inlinable @inline(__always) static var lgammaTableIndexMask: UInt64 { 255 }
    /// Fast-path upper bound (`171.624`) for `tgamma(x)` before `Gamma(x) -> +Infinity`.
    @inlinable @inline(__always) static var tgammaFastBound: Double { 171.624 }
    /// Exact scalar overflow threshold (`171.62437695630272`) for `tgamma(x)`.
    @inlinable @inline(__always) static var tgammaOverflowLimit: Double { 171.62437695630272 }
    /// Negative underflow threshold (`-184.0`) below which `tgamma(x)` underflows to `±0.0`.
    @inlinable @inline(__always) static var tgammaNegUnderflowLimit: Double { -184.0 }
    /// Positive overflow threshold (`2.556348e305`) above which `lgamma(x)` saturates to `+Infinity`.
    @inlinable @inline(__always) static var lgammaOverflowLimit: Double { 2.556348e305 }
    /// Negative reflection split (`160.0`) switching from exact ratio to Stirling + `ln(sin(pi*f))`.
    @inlinable @inline(__always) static var lgammaReflectionSplit: Double { 160.0 }
    /// Tiny-distance pole threshold (`1.0e-100`) for `lgamma` / `tgamma` near `0` or negative integers.
    @inlinable @inline(__always) static var tinyPoleThreshold: Double { 1.0e-100 }
    /// Near-overflow/underflow `exp2` exponent bound (`1020.0`) triggering `±512` / `+1024` rescaling.
    @inlinable @inline(__always) static var exp2RescaleBound: Double { 1020.0 }
    /// Overflow `exp2` exponent bound (`1024.0`) where `2^eHi` overflows to `+Infinity`.
    @inlinable @inline(__always) static var exp2OverflowLimit: Double { 1024.0 }
    /// Underflow `exp2` exponent bound (`-1075.0`) where `2^eHi` flushes to `0.0`.
    @inlinable @inline(__always) static var exp2UnderflowLimit: Double { -1075.0 }
    /// Exponent shift (`512.0`) paired with `IEEE754.scaleUp512` / `scaleDown512`.
    @inlinable @inline(__always) static var exp2HalfScaleExponent: Double { 512.0 }
    /// Cancellation ratio (`0.30`) triggering exact reflection-ratio fallback in `lgammaNegLarge`.
    @inlinable @inline(__always) static var reflectionCancelRatio: Double { 0.30 }
    /// Maximum recurrence loop iterations (`6`) shifting `[2, 8)` down into `[1, 2)` in `tgammaSmall`.
    @inlinable @inline(__always) static var smallRecurrenceMaxSteps: Int { 6 }
}

extension SIMDMath {
    // MARK: - Public API: lgamma, tgamma

    /// Evaluates IEEE-754 `lgamma(x) = ln|Gamma(x)|` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: SIMD2<Double>) -> SIMD2<Double> {
        lgammaSIMD2(x, lgammaTable: Self.lgammaTablePointer.pointer, logTable: Self.logTablePointer.pointer)
    }

    /// Evaluates IEEE-754 `lgamma(x) = ln|Gamma(x)|` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let lgammaTable = Self.lgammaTablePointer.pointer
        let logTable = Self.logTablePointer.pointer
        return SIMD4<Double>(
            lowHalf: lgammaSIMD2(x.lowHalf, lgammaTable: lgammaTable, logTable: logTable),
            highHalf: lgammaSIMD2(x.highHalf, lgammaTable: lgammaTable, logTable: logTable)
        )
    }

    /// Evaluates IEEE-754 `lgamma(x) = ln|Gamma(x)|` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: SIMD8<Double>) -> SIMD8<Double> {
        let lgammaTable = Self.lgammaTablePointer.pointer
        let logTable = Self.logTablePointer.pointer
        return SIMD8<Double>(
            lowHalf: SIMD4<Double>(
                lowHalf: lgammaSIMD2(x.lowHalf.lowHalf, lgammaTable: lgammaTable, logTable: logTable),
                highHalf: lgammaSIMD2(x.lowHalf.highHalf, lgammaTable: lgammaTable, logTable: logTable)
            ),
            highHalf: SIMD4<Double>(
                lowHalf: lgammaSIMD2(x.highHalf.lowHalf, lgammaTable: lgammaTable, logTable: logTable),
                highHalf: lgammaSIMD2(x.highHalf.highHalf, lgammaTable: lgammaTable, logTable: logTable)
            )
        )
    }

    @inlinable
    @inline(__always)
    static func lgammaSIMD2(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(
            any(
                (bits &- SIMD2<UInt64>(repeating: IEEE754.minNormalBits))
                    .>= SIMD2<UInt64>(repeating: GammaConstants.lgammaFastRangeSpan)
            )
        ) {
            return lgammaCold(x, lgammaTable: lgammaTable, logTable: logTable)
        }
        return lgammaPositiveFast(x, lgammaTable: lgammaTable, logTable: logTable)
    }

    /// Evaluates IEEE-754 `tgamma(x) = Gamma(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tgamma(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let valid =
            (x .>= SIMD2<Double>(repeating: 0.5))
            .& (x .<= SIMD2<Double>(repeating: GammaConstants.tgammaFastBound))
        if _slowPath(any(.!valid)) {
            return tgammaCold(x)
        }
        return tgammaPositiveFast(x)
    }

    /// Evaluates IEEE-754 `tgamma(x) = Gamma(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tgamma(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: tgamma(x.lowHalf), highHalf: tgamma(x.highHalf))
    }

    /// Evaluates IEEE-754 `tgamma(x) = Gamma(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tgamma(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: tgamma(x.lowHalf), highHalf: tgamma(x.highHalf))
    }

    // MARK: - Positive Fast Kernels

    /// Vectorized `lgamma(x)` for `x in [2^-1022, 2^996)` on native 128-bit `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    static func lgammaPositiveFast(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let inSmall = x .< SIMD2<Double>(repeating: GammaConstants.stirlingThreshold)
        if all(inSmall) {
            return lgammaSmall(x, lgammaTable: lgammaTable, logTable: logTable)
        }
        if !any(inSmall) {
            return lgammaStirlingFast(x, logTable: logTable)
        }
        return lgammaPositiveMixed(x, lgammaTable: lgammaTable, logTable: logTable)
    }

    /// Out-of-line Stirling evaluation for `x >= 8.0` on `SIMD2<Double>`.
    @usableFromInline
    @inline(never)
    static func lgammaStirlingFast(
        _ x: SIMD2<Double>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        lgammaStirlingHiLo(x, table: logTable).hi
    }

    /// Out-of-line mixed-regime merge for `SIMD2<Double>` straddling `x = 8.0`.
    @usableFromInline
    @inline(never)
    static func lgammaPositiveMixed(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let sIsLane0 = x[0] < GammaConstants.stirlingThreshold
        let sX = sIsLane0 ? x[0] : x[1]
        let lX = sIsLane0 ? x[1] : x[0]
        let sOut = lgammaSmallScalar(sX, lgammaTable: lgammaTable, logTable: logTable)
        let lOut = lgammaStirlingScalar(lX, logTable: logTable)
        return sIsLane0 ? SIMD2<Double>(sOut, lOut) : SIMD2<Double>(lOut, sOut)
    }

    /// Core 209-entry degree-6 `Q(u)` LUT evaluation for `u in [0, 8.0)` without `log` calls.
    @inlinable
    @inline(__always)
    static func lgammaSmallCore(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>
    ) -> (
        valHi: SIMD2<Double>,
        valLo: SIMD2<Double>,
        isLt15: SIMDMask<SIMD2<Int64>>
    ) {
        let isLt15 = x .< SIMD2<Double>(repeating: GammaConstants.smallPolyCenter)
        let isR0 = x .< SIMD2<Double>(repeating: 0.5)
        let base = SIMD2<Double>(repeating: GammaConstants.smallPolyCenter)
            .replacing(with: SIMD2<Double>(repeating: 0.5), where: isLt15)
            .replacing(with: SIMD2<Double>(repeating: -0.5), where: isR0)
        let shift = SIMD2<Double>(repeating: 2.0)
            .replacing(with: SIMD2<Double>(repeating: 1.0), where: isLt15)
            .replacing(with: 0.0, where: isR0)
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let shifted = magic.addingProduct(x - base, SIMD2<Double>(repeating: GammaConstants.lgammaTableScale))
        let kD = shifted - magic
        let idx = unsafeBitCast(shifted, to: SIMD2<UInt64>.self) & GammaConstants.lgammaTableIndexMask
        let t = x - base.addingProduct(kD, SIMD2<Double>(repeating: GammaConstants.lgammaTableStep))
        let s = x - shift
        let e0 = lgammaTable[Int(truncatingIfNeeded: idx[0])]
        let e1 = lgammaTable[Int(truncatingIfNeeded: idx[1])]
        let c0 = SIMD2(e0.c0Hi, e1.c0Hi)
        let c0Lo = SIMD2(e0.c0Lo, e1.c0Lo)
        let c1 = SIMD2(e0.c1, e1.c1)
        let c2 = SIMD2(e0.c2, e1.c2)
        let c3 = SIMD2(e0.c3, e1.c3)
        let c4 = SIMD2(e0.c4, e1.c4)
        let c5 = SIMD2(e0.c5, e1.c5)
        let c6 = SIMD2(e0.c6, e1.c6)
        let t2 = t * t
        let p23 = c2.addingProduct(t, c3)
        let p45 = c4.addingProduct(t, c5)
        let qTail = c0Lo + t2 * p23.addingProduct(t2, p45.addingProduct(t2, c6))
        let p1 = t * c1
        let p1Err = (-p1).addingProduct(t, c1)
        let qHi = c0 + p1
        let vq = qHi - c0
        let qLo = ((c0 - (qHi - vq)) + (p1 - vq)) + p1Err + qTail
        let valHi = s * qHi
        let valLo = (-valHi).addingProduct(s, qHi).addingProduct(s, qLo)
        return (valHi, valLo, isLt15)
    }

    /// Unified vectorized `lgamma(x)` for `x in [2^-1022, 8.0)` via 209-entry degree-6 `Q(u)` LUT.
    @usableFromInline
    @inline(never)
    static func lgammaSmall(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let (valHi, valLo, isLt15) = lgammaSmallCore(x, lgammaTable: lgammaTable)
        var result = valHi + valLo
        if any(isLt15) {
            let isR0 = x .< SIMD2<Double>(repeating: 0.5)
            let valS = result
            let valE = (valHi - valS) + valLo
            let logArg = x.replacing(with: x.addingProduct(x, x), where: isR0)
            let safeArg = logArg.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isLt15)
            let (lnHi, lnLo) = mantissaLogGalHiLo(safeArg, table: logTable)
            let dHi = valS - lnHi
            let vd = dHi - valS
            let dErr = (valS - (dHi - vd)) - (lnHi + vd)
            result = result.replacing(with: dHi + (dErr + valE - lnLo), where: isLt15)
        }
        return result
    }

    /// Pure-SIMD zero-division double-double `ln(x)` for positive normal `x` via the 128-entry Gal LUT.
    @inlinable
    @inline(__always)
    static func mantissaLogGalHiLo(
        _ x: SIMD2<Double>,
        table: UnsafePointer<LogTableEntry>
    ) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let reduced = mantissaLogGalReduced(
            u: unsafeBitCast(x, to: SIMD2<UInt64>.self),
            expAdjust: .zero,
            table: table
        )
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2SplitHi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2SplitLo)
        let eHi = reduced.k * ln2Hi
        let lnTail = reduced.lo.addingProduct(reduced.k, ln2Lo)
        let s0 = eHi + reduced.hi
        let v0 = s0 - eHi
        let e0 = (eHi - (s0 - v0)) + (reduced.hi - v0)
        let loSum = e0 + lnTail
        let lnHi = s0 + loSum
        let lnLo = (s0 - lnHi) + loSum
        return (lnHi, lnLo)
    }

    /// Evaluates double-double `lgamma(x)` for `x >= 8.0` via Stirling's series on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    static func lgammaStirlingHiLo(
        _ x: SIMD2<Double>,
        table: UnsafePointer<LogTableEntry>
    ) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let invX = SIMD2<Double>(repeating: 1.0) / x
        let rem = stirlingPoly(invX * invX) * invX
        let (lnHi, lnLo) = mantissaLogGalHiLo(x, table: table)
        let h = x - SIMD2<Double>(repeating: 0.5)
        let pHi = h * lnHi
        let pLo = (-pHi).addingProduct(h, lnHi).addingProduct(h, lnLo)
        let sHi = pHi - x
        let v = sHi - pHi
        let sErr = (pHi - (sHi - v)) - (x + v)
        let halfLn2PiHi = SIMD2<Double>(repeating: MathConstants.halfLn2PiHi)
        let halfLn2PiLo = SIMD2<Double>(repeating: MathConstants.halfLn2PiLo)
        let loAll = sErr + pLo + (halfLn2PiHi + rem) + halfLn2PiLo
        let hi = sHi + loAll
        return (hi, (sHi - hi) + loAll)
    }

    /// Vectorized `tgamma(x)` for `x in [0.5, 171.624]`.
    @usableFromInline
    @inline(never)
    static func tgammaPositiveFast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let inSmall = x .< SIMD2<Double>(repeating: GammaConstants.stirlingThreshold)
        if all(inSmall) {
            return tgammaSmall(x)
        }
        let inStirling = .!inSmall
        if all(inStirling) {
            return tgammaStirling(x)
        }
        let safeS = x.replacing(with: SIMD2<Double>(repeating: GammaConstants.smallPolyCenter), where: .!inSmall)
        let safeL = x.replacing(with: SIMD2<Double>(repeating: GammaConstants.stirlingSafeDummy), where: .!inStirling)
        return tgammaStirling(safeL).replacing(with: tgammaSmall(safeS), where: inSmall)
    }

    /// Evaluates `tgamma(x)` on `[0.5, 8.0)` by shifting to `[1.0, 2.0)` with double-double accumulation.
    @inlinable
    @inline(__always)
    static func tgammaSmall(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        var u = x
        var multHi = one
        var multLo = SIMD2<Double>.zero
        var denom = one
        let ltOne = u .< one
        denom = denom.replacing(with: u, where: ltOne)
        u = u.replacing(with: u + one, where: ltOne)

        // Shift down from [2, 8) into [1, 2) (at most 6 steps) with exact double-double product accumulation
        for _ in 0..<GammaConstants.smallRecurrenceMaxSteps {
            let geTwo = u .>= SIMD2<Double>(repeating: 2.0)
            if !any(geTwo) { break }
            let nextU = u - one
            let prod = multHi * nextU
            let err = (-prod).addingProduct(multHi, nextU).addingProduct(multLo, nextU)
            let nextHi = prod + err
            let nextLo = (prod - nextHi) + err
            multHi = multHi.replacing(with: nextHi, where: geTwo)
            multLo = multLo.replacing(with: nextLo, where: geTwo)
            u = u.replacing(with: nextU, where: geTwo)
        }
        let (invGHi, invGLo) = rgamma12PolyHiLo(u - SIMD2<Double>(repeating: GammaConstants.smallPolyCenter))
        let denHi = denom * invGHi
        let denLo = (-denHi).addingProduct(denom, invGHi).addingProduct(denom, invGLo)
        let invDen = one / denHi
        let q = multHi * invDen
        return q + (multHi.addingProduct(-q, denHi) + multLo.addingProduct(-q, denLo)) * invDen
    }

    /// Evaluates ~70-bit double-double `log2(Gamma(x))` on `[8.0, 171.624]`.
    @inlinable
    @inline(__always)
    static func tgammaStirlingLog2HiLo(_ x: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let tables = powerTables
        let uX = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let (lHi, lLo) = log2HiLoTable(bits: uX, logTable: tables.log)
        let h = x - SIMD2<Double>(repeating: 0.5)
        let pHi = h * lHi
        let pLo = (-pHi).addingProduct(h, lHi).addingProduct(h, lLo)

        let log2EHi = SIMD2<Double>(repeating: MathConstants.log2EHi)
        let log2ELo = SIMD2<Double>(repeating: MathConstants.log2ELo)
        let qHi = x * log2EHi
        let qLo = (-qHi).addingProduct(x, log2EHi).addingProduct(x, log2ELo)

        // Exact TwoSum for pHi - qHi
        let sHi = pHi - qHi
        let v = sHi - pHi
        let sErr = (pHi - (sHi - v)) - (qHi + v)

        let invX = SIMD2<Double>(repeating: 1.0) / x
        let remLog2 = (stirlingPoly(invX * invX) * invX) * log2EHi
        let cHi = SIMD2<Double>(repeating: MathConstants.halfLog2TwoPiHi)
        let cLo = SIMD2<Double>(repeating: MathConstants.halfLog2TwoPiLo)

        let eHi = sHi + cHi
        let eErr = (sHi - eHi) + cHi
        let loAll = eErr + sErr + (pLo - qLo) + cLo + remLog2
        let finalHi = eHi + loAll
        return (finalHi, (eHi - finalHi) + loAll)
    }

    /// Evaluates `tgamma(x)` on `[8.0, 171.624]` via ~70-bit double-double log2 Stirling + `exp2TableFast`.
    @inlinable
    @inline(__always)
    static func tgammaStirling(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let tables = powerTables
        let (finalHi, finalLo) = tgammaStirlingLog2HiLo(x)

        // Per-lane overflow-safe scaling (strict lane isolation: SIMD2 == SIMD4 == SIMD8 bit-for-bit).
        let nearOverflow = finalHi .>= SIMD2<Double>(repeating: GammaConstants.exp2RescaleBound)
        let hiAdj = finalHi.replacing(
            with: finalHi - SIMD2<Double>(repeating: GammaConstants.exp2HalfScaleExponent),
            where: nearOverflow
        )
        let scale = SIMD2<Double>(repeating: 1.0).replacing(
            with: SIMD2<Double>(repeating: IEEE754.scaleUp512), where: nearOverflow
        )
        return exp2TableFast(hi: hiAdj, lo: finalLo, expTable: tables.exp) * scale
    }

    @usableFromInline
    @inline(never)
    static func lgammaCold(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        SIMD2<Double>(
            lgammaColdFastLane(x[0], lgammaTable: lgammaTable, logTable: logTable),
            lgammaColdFastLane(x[1], lgammaTable: lgammaTable, logTable: logTable)
        )
    }

    @inline(__always)
    private static func lgammaColdFastLane(
        _ x: Double,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> Double {
        if (x.bitPattern &- IEEE754.minNormalBits) < GammaConstants.lgammaFastRangeSpan {
            return x < GammaConstants.stirlingThreshold
                ? lgammaSmallScalar(x, lgammaTable: lgammaTable, logTable: logTable)
                : lgammaStirlingScalar(x, logTable: logTable)
        }
        if x < 0.0, x > -GammaConstants.stirlingThreshold {
            let frac = Swift.abs(x - x.rounded(.toNearestOrAwayFromZero))
            if frac >= GammaConstants.tinyPoleThreshold {
                return lgammaNegSmallScalar(x, frac: frac, lgammaTable: lgammaTable, logTable: logTable)
            }
        }
        return lgammaColdLane(x)
    }

    @usableFromInline
    @inline(never)
    static func tgammaCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        var out = SIMD2<Double>.zero
        for lane in 0..<2 {
            out[lane] = tgammaColdLane(x[lane])
        }
        return out
    }

    // MARK: - Exact Scalar Cold-Lane Implementations (Zero C-libm Dependency)

    private static func lgammaColdLane(_ x: Double) -> Double {
        if x.isNaN { return x + x }
        if x.isInfinite { return .infinity }
        if x >= GammaConstants.lgammaOverflowLimit { return .infinity }
        if (x.bitPattern &- IEEE754.minNormalBits) < GammaConstants.lgammaFastRangeSpan {
            return lgammaPositiveFast(
                SIMD2<Double>(repeating: x),
                lgammaTable: Self.lgammaTablePointer.pointer,
                logTable: Self.logTablePointer.pointer
            )[0]
        }
        if x >= 0.5 {
            let lnX = log(SIMD2<Double>(repeating: x))[0]
            return x * (lnX - 1.0) - 0.5 * lnX + MathConstants.halfLn2Pi
        }
        if x == 0.0 { return .infinity }
        if Swift.abs(x) < GammaConstants.tinyPoleThreshold {
            return -log(SIMD2<Double>(repeating: Swift.abs(x)))[0]
        }
        let rounded = x.rounded(.toNearestOrAwayFromZero)
        if x == rounded { return .infinity }

        let frac = Swift.abs(x - rounded)
        let absX = -x
        if absX < GammaConstants.lgammaReflectionSplit {
            if frac >= GammaConstants.tinyPoleThreshold {
                if absX < GammaConstants.stirlingThreshold {
                    return lgammaNegSmallScalar(
                        x,
                        frac: frac,
                        lgammaTable: Self.lgammaTablePointer.pointer,
                        logTable: Self.logTablePointer.pointer
                    )
                }
                return lgammaNegLarge(
                    SIMD2<Double>(repeating: x),
                    isNegLarge: SIMDMask(repeating: true),
                    frac: SIMD2<Double>(repeating: frac)
                )[0]
            }
            let (ratioHi, ratioLo) = gammaReflectionRatioHiLo(absX: absX, frac: frac)
            return log(SIMD2<Double>(repeating: ratioHi))[0] + ratioLo / ratioHi
        }
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        let logTable = Self.logTablePointer.pointer
        let (lgHi, lgLo) = lgammaStirlingHiLo(SIMD2<Double>(repeating: absX), table: logTable)
        let (lnSinHi, lnSinLoBase) = mantissaLogGalHiLo(SIMD2<Double>(repeating: sinHi), table: logTable)
        let (lnXHi, lnXLo) = mantissaLogGalHiLo(SIMD2<Double>(repeating: absX), table: logTable)
        let lnPiHi = MathConstants.lnPiHi
        let lnPiLo = MathConstants.lnPiLo
        let aHi = lnPiHi - lnSinHi[0]
        let v1 = aHi - lnPiHi
        let aErr = (lnPiHi - (aHi - v1)) - (lnSinHi[0] + v1)
        let dHi = aHi - lgHi[0]
        let v2 = dHi - aHi
        let dErr = (aHi - (dHi - v2)) - (lgHi[0] + v2)
        let eHi = dHi - lnXHi[0]
        let v3 = eHi - dHi
        let eErr = (dHi - (eHi - v3)) - (lnXHi[0] + v3)
        let lnSinLo = lnSinLoBase[0] + sinLo / sinHi
        return eHi + (eErr + dErr + aErr + lnPiLo - lnSinLo - lgLo[0] - lnXLo[0])
    }

    private static func tgammaColdLane(_ x: Double) -> Double {
        if x.isNaN { return x + x }
        if x == 0.0 { return x.sign == .minus ? -.infinity : .infinity }
        if Swift.abs(x) < GammaConstants.tinyPoleThreshold { return 1.0 / x }
        if x == .infinity { return .infinity }
        if x == -.infinity { return .nan }
        if x > GammaConstants.tgammaOverflowLimit { return .infinity }
        if x >= 0.5 { return tgammaPositiveFast(SIMD2<Double>(repeating: x))[0] }
        if x > 0.0 {
            let (invGHi, invGLo) = rgamma12PolyHiLo(SIMD2<Double>(repeating: x - 0.5))
            let denHi = x * invGHi[0]
            let denLo = (-denHi).addingProduct(x, invGHi[0]) + x * invGLo[0]
            let q = 1.0 / denHi
            return q + ((1.0).addingProduct(-q, denHi) - q * denLo) / denHi
        }
        let floored = x.rounded(.down)
        if x == floored { return .nan }

        let isNegResult = (Int64(floored) & 1) != 0
        if x < GammaConstants.tgammaNegUnderflowLimit { return isNegResult ? -0.0 : 0.0 }

        let frac = Swift.abs(x - x.rounded(.toNearestOrAwayFromZero))
        let absX = -x
        let mag: Double
        if absX < GammaConstants.stirlingThreshold {
            mag = gammaReflectionRatioHiLo(absX: absX, frac: frac).hi
        } else {
            let tables = powerTables
            let (sinHi, sinLo) = sinPiScalarHiLo(frac)
            let d0 = sinHi * absX
            let dErr = (-d0).addingProduct(sinHi, absX) + sinLo * absX
            let denHi = d0 + dErr
            let denLo = (d0 - denHi) + dErr
            let piHi = MathConstants.piHi
            let piLo = MathConstants.piLo
            let rHi = piHi / denHi
            let rLo = (piHi.addingProduct(-rHi, denHi) + piLo.addingProduct(-rHi, denLo)) / denHi
            let (lrHi, lrLoBase) = log2HiLoTable(
                bits: SIMD2<UInt64>(repeating: rHi.bitPattern),
                logTable: tables.log
            )
            let lrLo = lrLoBase[0] + (rLo / rHi) * MathConstants.log2EHi
            let (lgHi, lgLo) = tgammaStirlingLog2HiLo(SIMD2<Double>(repeating: absX))
            let diffHi = lrHi[0] - lgHi[0]
            let v = diffHi - lrHi[0]
            let diffErr = (lrHi[0] - (diffHi - v)) - (lgHi[0] + v)
            let loAll = diffErr + lrLo - lgLo[0]
            let eHi = diffHi + loAll
            let eLo = (diffHi - eHi) + loAll
            if eHi < GammaConstants.exp2UnderflowLimit {
                mag = 0.0
            } else if eHi > GammaConstants.exp2OverflowLimit {
                mag = .infinity
            } else if eHi < -GammaConstants.exp2RescaleBound {
                let scaled = exp2TableFast(
                    hi: SIMD2<Double>(repeating: eHi + GammaConstants.exp2OverflowLimit),
                    lo: SIMD2<Double>(repeating: eLo),
                    expTable: tables.exp
                )[0]
                mag = (scaled * IEEE754.scaleDown512) * IEEE754.scaleDown512
            } else if eHi >= GammaConstants.exp2RescaleBound {
                let scaled = exp2TableFast(
                    hi: SIMD2<Double>(repeating: eHi - GammaConstants.exp2HalfScaleExponent),
                    lo: SIMD2<Double>(repeating: eLo),
                    expTable: tables.exp
                )[0]
                mag = scaled * IEEE754.scaleUp512
            } else {
                mag =
                    exp2TableFast(
                        hi: SIMD2<Double>(repeating: eHi),
                        lo: SIMD2<Double>(repeating: eLo),
                        expTable: tables.exp
                    )[0]
            }
        }
        return isNegResult ? -mag : mag
    }

    /// High-precision scalar `sin(pi * f)` on `f in [0, 0.5]` returning a compensated `(hi, lo)` pair.
    @inline(__always)
    private static func sinPiScalarHiLo(_ f: Double) -> (hi: Double, lo: Double) {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let piHi = MathConstants.piHi
        let piLo = MathConstants.piLo
        let c3Hi = SinPiHalfPoly.c3
        let c3Lo = SinPiHalfPoly.c3Lo

        let sHi = f * piHi
        let sErr = (-sHi).addingProduct(f, piHi)
        let t3Hi = f3 * c3Hi
        let t3Err = (-t3Hi).addingProduct(f3, c3Hi)
        let sumHi = sHi + t3Hi
        let sumErr = (sHi - sumHi) + t3Hi

        let r01 = SinPiHalfPoly.c5.addingProduct(f2, SinPiHalfPoly.c7)
        let r23 = SinPiHalfPoly.c9.addingProduct(f2, SinPiHalfPoly.c11)
        let r46 = SinPiHalfPoly.c13
            .addingProduct(f2, SinPiHalfPoly.c15)
            .addingProduct(f4, SinPiHalfPoly.c17)
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f4 * f4, r46)
        let lo0 = (sErr + t3Err + sumErr).addingProduct(f, piLo).addingProduct(f3, c3Lo.addingProduct(f2, remPoly))
        let hi = sumHi + lo0
        return (hi, (sumHi - hi) + lo0)
    }

    /// High-accuracy scalar `Gamma(a)` for `a in [0.5, 170]` returning a compensated `(hi, lo)` pair.
    private static func tgammaExactPositiveScalarHiLo(_ a: Double) -> (hi: Double, lo: Double) {
        if a >= GammaConstants.stirlingThreshold {
            return (tgammaStirling(SIMD2<Double>(repeating: a))[0], 0.0)
        }
        var u = a
        var denom = 1.0
        if u < 1.0 {
            denom = u
            u += 1.0
        }
        var multHi = 1.0
        var multLo = 0.0
        while u >= 2.0 {
            u -= 1.0
            let p = multHi * u
            let err = (-p).addingProduct(multHi, u) + multLo * u
            multHi = p + err
            multLo = (p - multHi) + err
        }
        let (invGHi, invGLo) = rgamma12PolyHiLo(SIMD2<Double>(repeating: u - GammaConstants.smallPolyCenter))
        let denHi = denom * invGHi[0]
        let denLo = (-denHi).addingProduct(denom, invGHi[0]) + denom * invGLo[0]
        let qHi = multHi / denHi
        let qLo = (multHi.addingProduct(-qHi, denHi) + multLo.addingProduct(-qHi, denLo)) / denHi
        let hi = qHi + qLo
        return (hi, (qHi - hi) + qLo)
    }

    /// Evaluates Stirling remainder `x * R(x)` on `w = 1/x^2 in [0, 1/64]` (`x >= 8`).
    @inlinable
    @inline(__always)
    static func stirlingPoly(_ w: SIMD2<Double>) -> SIMD2<Double> {
        let w2 = w * w
        let w4 = w2 * w2
        let p01 = SIMD2<Double>(repeating: StirlingPoly.c0)
            .addingProduct(w, SIMD2<Double>(repeating: StirlingPoly.c1))
        let p23 = SIMD2<Double>(repeating: StirlingPoly.c2)
            .addingProduct(w, SIMD2<Double>(repeating: StirlingPoly.c3))
        let p46 = SIMD2<Double>(repeating: StirlingPoly.c4)
            .addingProduct(w, SIMD2<Double>(repeating: StirlingPoly.c5))
            .addingProduct(w2, SIMD2<Double>(repeating: StirlingPoly.c6))
        return p01.addingProduct(w2, p23).addingProduct(w4, p46)
    }

    /// Evaluates compensated `1 / Gamma(1.5 + t)` on `t in [-0.5, 0.5]` as `(hi, lo)` on `SIMD2<Double>`.
    @usableFromInline
    @inline(__always)
    static func rgamma12PolyHiLo(_ t: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let c0 = SIMD2<Double>(repeating: RGamma12Poly.c0)
        let c1 = SIMD2<Double>(repeating: RGamma12Poly.c1)
        let p23 = SIMD2<Double>(repeating: RGamma12Poly.c2)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c3))
        let p45 = SIMD2<Double>(repeating: RGamma12Poly.c4)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c5))
        let p67 = SIMD2<Double>(repeating: RGamma12Poly.c6)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c7))
        let p89 = SIMD2<Double>(repeating: RGamma12Poly.c8)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c9))
        let p1011 = SIMD2<Double>(repeating: RGamma12Poly.c10)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c11))
        let p1213 = SIMD2<Double>(repeating: RGamma12Poly.c12)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c13))
        let p1415 = SIMD2<Double>(repeating: RGamma12Poly.c14)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c15))
        let p1617 = SIMD2<Double>(repeating: RGamma12Poly.c16)
            .addingProduct(t, SIMD2<Double>(repeating: RGamma12Poly.c17))
        let hiTail = p89.addingProduct(t2, p1011).addingProduct(t4, p1213.addingProduct(t2, p1415))
        let rest = (t8 * hiTail.addingProduct(t8, p1617))
            .addingProduct(t4, p45.addingProduct(t2, p67))
            .addingProduct(t2, p23)
            .addingProduct(t, c1)
        let s = c0 + rest
        return (s, (c0 - s) + rest)
    }

    /// Pure-scalar double-double `ln(x)` for positive normal `x` via the 128-entry Gal LUT.
    @inline(__always)
    private static func mantissaLogGalScalarHiLo(
        _ x: Double,
        table: UnsafePointer<LogTableEntry>
    ) -> (hi: Double, lo: Double) {
        let u = x.bitPattern
        let uOff = u &- LogConstants.galOffsetBits
        let k = Double(Int64(bitPattern: uOff) &>> IEEE754.mantissaBits)
        let z = Double(bitPattern: u &- (uOff & IEEE754.expSignMask))
        let e = table[Int(truncatingIfNeeded: (uOff &>> LogConstants.galIndexShift) & LogConstants.galIndexMask)]
        let r = (-1.0).addingProduct(z, e.invC)
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = LogGalPoly.c2.addingProduct(r, LogGalPoly.c3)
        let p23 = LogGalPoly.c4.addingProduct(r, LogGalPoly.c5)
        let p45 = LogGalPoly.c6.addingProduct(r, LogGalPoly.c7)
        let poly = r2 * p01.addingProduct(r2, p23).addingProduct(r4, p45)
        let hi0 = e.logC + r
        let lo0 = ((e.logC - hi0) + r) + poly
        let ln2Hi = MathConstants.ln2SplitHi
        let ln2Lo = MathConstants.ln2SplitLo
        let eHi = k * ln2Hi
        let lnTail = lo0.addingProduct(k, ln2Lo)
        let s0 = eHi + hi0
        let v0 = s0 - eHi
        let e0 = (eHi - (s0 - v0)) + (hi0 - v0)
        let loSum = e0 + lnTail
        let lnHi = s0 + loSum
        return (lnHi, (s0 - lnHi) + loSum)
    }

    /// Evaluates scalar `sin(pi * f)` for `f in [0, 0.5]` using an FMA-fused Estrin polynomial.
    @inline(__always)
    private static func evalSinPiHalfScalar(_ f: Double) -> Double {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4
        let r01 = SinPiHalfPoly.c5.addingProduct(f2, SinPiHalfPoly.c7)
        let r23 = SinPiHalfPoly.c9.addingProduct(f2, SinPiHalfPoly.c11)
        let r46 = SinPiHalfPoly.c13
            .addingProduct(f2, SinPiHalfPoly.c15)
            .addingProduct(f4, SinPiHalfPoly.c17)
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let tail = (f * MathConstants.piLo).addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SinPiHalfPoly.c3)
        return mid.addingProduct(f, MathConstants.piHi)
    }

    /// Scalar 1-lane 209-entry `Q(u)` LUT evaluation for `u in (0, 8.0)` without `log` calls.
    @inline(__always)
    private static func lgammaSmallCoreScalar(
        _ x: Double,
        lgammaTable: UnsafePointer<LgammaTableEntry>
    ) -> (valHi: Double, valLo: Double, isLt15: Bool) {
        let isLt15 = x < GammaConstants.smallPolyCenter
        let isR0 = x < 0.5
        let base = isR0 ? -0.5 : (isLt15 ? 0.5 : GammaConstants.smallPolyCenter)
        let shift = isR0 ? 0.0 : (isLt15 ? 1.0 : 2.0)
        let magic = IEEE754.magicRound
        let shifted = magic.addingProduct(x - base, GammaConstants.lgammaTableScale)
        let kD = shifted - magic
        let idx = Int(truncatingIfNeeded: shifted.bitPattern & GammaConstants.lgammaTableIndexMask)
        let t = x - base.addingProduct(kD, GammaConstants.lgammaTableStep)
        let s = x - shift
        let e = lgammaTable[idx]
        let t2 = t * t
        let p23 = e.c2.addingProduct(t, e.c3)
        let p45 = e.c4.addingProduct(t, e.c5)
        let qTail = e.c0Lo + t2 * p23.addingProduct(t2, p45.addingProduct(t2, e.c6))
        let p1 = t * e.c1
        let p1Err = (-p1).addingProduct(t, e.c1)
        let qHi = e.c0Hi + p1
        let vq = qHi - e.c0Hi
        let qLo = ((e.c0Hi - (qHi - vq)) + (p1 - vq)) + p1Err + qTail
        let valHi = s * qHi
        let valLo = (-valHi).addingProduct(s, qHi).addingProduct(s, qLo)
        return (valHi, valLo, isLt15)
    }

    /// Scalar `lgamma(x)` for positive `x in [2^-1022, 8.0)`.
    @inline(__always)
    private static func lgammaSmallScalar(
        _ x: Double,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> Double {
        let (valHi, valLo, isLt15) = lgammaSmallCoreScalar(x, lgammaTable: lgammaTable)
        let valS = valHi + valLo
        if !isLt15 {
            return valS
        }
        let valE = (valHi - valS) + valLo
        let logArg = x < 0.5 ? x.addingProduct(x, x) : x
        let (lnHi, lnLo) = mantissaLogGalScalarHiLo(logArg, table: logTable)
        let dHi = valS - lnHi
        let vd = dHi - valS
        let dErr = (valS - (dHi - vd)) - (lnHi + vd)
        return dHi + (dErr + valE - lnLo)
    }

    /// Scalar Stirling `lgamma(x)` for positive `x >= 8.0`.
    @inline(__always)
    private static func lgammaStirlingScalar(
        _ x: Double,
        logTable: UnsafePointer<LogTableEntry>
    ) -> Double {
        let invX = 1.0 / x
        let w = invX * invX
        let w2 = w * w
        let w4 = w2 * w2
        let p01 = StirlingPoly.c0.addingProduct(w, StirlingPoly.c1)
        let p23 = StirlingPoly.c2.addingProduct(w, StirlingPoly.c3)
        let p46 = StirlingPoly.c4
            .addingProduct(w, StirlingPoly.c5)
            .addingProduct(w2, StirlingPoly.c6)
        let rem = p01.addingProduct(w2, p23).addingProduct(w4, p46) * invX
        let (lnHi, lnLo) = mantissaLogGalScalarHiLo(x, table: logTable)
        let h = x - 0.5
        let pHi = h * lnHi
        let pLo = (-pHi).addingProduct(h, lnHi).addingProduct(h, lnLo)
        let sHi = pHi - x
        let v = sHi - pHi
        let sErr = (pHi - (sHi - v)) - (x + v)
        return sHi + (sErr + pLo + (MathConstants.halfLn2PiHi + rem) + MathConstants.halfLn2PiLo)
    }

    /// Scalar zero-division reflection `lgamma(x)` for `x in (-8.0, 0.0)` (`frac >= 1e-100`).
    @inline(__always)
    private static func lgammaNegSmallScalar(
        _ x: Double,
        frac: Double,
        lgammaTable: UnsafePointer<LgammaTableEntry>,
        logTable: UnsafePointer<LogTableEntry>
    ) -> Double {
        let absX = -x
        let (valHi, valLo, isLt15) = lgammaSmallCoreScalar(absX, lgammaTable: lgammaTable)
        let sinHi = evalSinPiHalfScalar(frac)
        let lnArg = isLt15 ? sinHi : (sinHi * absX)
        let (lnPHi, lnPLo) = mantissaLogGalScalarHiLo(lnArg, table: logTable)
        let lnPiHi = MathConstants.lnPiHi
        let lnPiLo = MathConstants.lnPiLo
        let aHi = lnPiHi - lnPHi
        let v1 = aHi - lnPiHi
        let aErr = (lnPiHi - (aHi - v1)) - (lnPHi + v1)
        let valS = valHi + valLo
        let valE = (valHi - valS) + valLo
        let dHi = aHi - valS
        let v2 = dHi - aHi
        let dErr = (aHi - (dHi - v2)) - (valS + v2)
        var lo = dErr + aErr + lnPiLo - lnPLo - valE
        var hi = dHi + lo
        if _slowPath(absX < 0.5) {
            let (ln1Hi, ln1Lo) = mantissaLogGalScalarHiLo(1.0 + absX, table: logTable)
            let remLo = (dHi - hi) + lo
            let sHi = hi + ln1Hi
            let vs = sHi - hi
            let sErr = (hi - (sHi - vs)) + (ln1Hi - vs)
            hi = sHi
            lo = sErr + remLo + ln1Lo
            hi += lo
        }
        return hi
    }

    /// Vectorized `lgamma(x)` for negative non-integer lanes in `(-160, -8]` (`frac >= 1e-100`).
    @inline(__always)
    private static func lgammaNegLarge(
        _ x: SIMD2<Double>,
        isNegLarge: SIMDMask<SIMD2<Int64>>,
        frac: SIMD2<Double>
    ) -> SIMD2<Double> {
        let posArg = (SIMD2<Double>(repeating: 1.0) - x).replacing(
            with: SIMD2<Double>(repeating: GammaConstants.stirlingSafeDummy),
            where: .!isNegLarge
        )
        let logTable = Self.logTablePointer.pointer
        let (lgHi, lgLo) = lgammaStirlingHiLo(posArg, table: logTable)
        let safeFrac = frac.replacing(with: SIMD2<Double>(repeating: 0.5), where: .!isNegLarge)
        let (sinHi, sinLo) = evalSinPiHalfHiLo(safeFrac)
        let (lnSinHi, lnSinLoBase) = mantissaLogGalHiLo(sinHi, table: logTable)
        let lnSinLo = lnSinLoBase + sinLo / sinHi
        let lnPiHi = SIMD2<Double>(repeating: MathConstants.lnPiHi)
        let lnPiLo = SIMD2<Double>(repeating: MathConstants.lnPiLo)
        let aHi = lnPiHi - lnSinHi
        let v1 = aHi - lnPiHi
        let aErr = (lnPiHi - (aHi - v1)) - (lnSinHi + v1)
        let dHi = aHi - lgHi
        let v2 = dHi - aHi
        let dErr = (aHi - (dHi - v2)) - (lgHi + v2)
        var out = dHi + (dErr + aErr + lnPiLo - lnSinLo - lgLo)

        let needsExact =
            isNegLarge
            .& (Self.abs(out) .< SIMD2<Double>(repeating: GammaConstants.reflectionCancelRatio) * (aHi + Self.abs(lgHi)))
        if any(needsExact) {
            var rHi = SIMD2<Double>(repeating: 1.0)
            var rCorr = SIMD2<Double>.zero
            if needsExact[0] {
                (rHi[0], rCorr[0]) = lgammaReflectionRatioAndCorr(absX: -x[0], frac: frac[0])
            }
            if needsExact[1] {
                (rHi[1], rCorr[1]) = lgammaReflectionRatioAndCorr(absX: -x[1], frac: frac[1])
            }
            let (lnRM, lnRE) = mantissaLog(rHi)
            let exactOut = combineNaturalLog(lnM: lnRM + rCorr, expInt: lnRE)
            out = out.replacing(with: exactOut, where: needsExact)
        }
        return out
    }

    /// Evaluates `sin(pi * f)` on `f in [0, 0.5]` as a compensated `(hi, lo)` pair on `SIMD2<Double>`.
    @inline(__always)
    private static func evalSinPiHalfHiLo(_ f: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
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
        let piHi = SIMD2<Double>(repeating: MathConstants.piHi)
        let sHi = f * piHi
        let sErr = (-sHi).addingProduct(f, piHi)
        let tail = sErr.addingProduct(f, SIMD2<Double>(repeating: MathConstants.piLo))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD2<Double>(repeating: SinPiHalfPoly.c3))
        let hi = sHi + mid
        return (hi, (sHi - hi) + mid)
    }

    /// Fast 2-division reflection ratio `(qHi, corr)` for `absX >= 8.0` where `ln(ratio) ~= ln(qHi) + corr`.
    private static func lgammaReflectionRatioAndCorr(absX: Double, frac: Double) -> (hi: Double, corr: Double) {
        let piHi = MathConstants.piHi
        let piLo = MathConstants.piLo
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        let (gHi, gLo) = tgammaExactPositiveScalarHiLo(absX)
        let dHi = sinHi * absX
        let dLo = (-dHi).addingProduct(sinHi, absX) + sinLo * absX
        let p0 = dHi * gHi
        let pErr = (-p0).addingProduct(dHi, gHi) + dHi * gLo + dLo * gHi
        let prodHi = p0 + pErr
        let prodLo = (p0 - prodHi) + pErr
        let qHi = piHi / prodHi
        let corr = (piHi.addingProduct(-qHi, prodHi) + piLo.addingProduct(-qHi, prodLo)) * MathConstants.invPi
        return (qHi, corr)
    }

    /// Evaluates reflection magnitude `pi / (sin(pi * frac) * Gamma(1 + absX))` as a compensated `(hi, lo)` pair.
    private static func gammaReflectionRatioHiLo(absX: Double, frac: Double) -> (hi: Double, lo: Double) {
        let piHi = MathConstants.piHi
        let piLo = MathConstants.piLo
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        if absX < GammaConstants.stirlingThreshold {
            var multHi = 1.0
            var multLo = 0.0
            let t: Double
            if absX < 1.0 {
                t = absX - 0.5
            } else {
                var u = absX
                multHi = absX
                while u >= 2.0 {
                    u -= 1.0
                    let p = multHi * u
                    let err = (-p).addingProduct(multHi, u) + multLo * u
                    multHi = p + err
                    multLo = (p - multHi) + err
                }
                t = u - GammaConstants.smallPolyCenter
            }
            let (invGHi, invGLo) = rgamma12PolyHiLo(SIMD2<Double>(repeating: t))
            let n0 = piHi * invGHi[0]
            let nErr = (-n0).addingProduct(piHi, invGHi[0]) + piLo * invGHi[0] + piHi * invGLo[0]
            let numHi = n0 + nErr
            let numLo = (n0 - numHi) + nErr

            let d0 = sinHi * multHi
            let dErr = (-d0).addingProduct(sinHi, multHi) + sinHi * multLo + sinLo * multHi
            let denHi = d0 + dErr
            let denLo = (d0 - denHi) + dErr

            let qHi = numHi / denHi
            let qLo = (numHi.addingProduct(-qHi, denHi) + numLo.addingProduct(-qHi, denLo)) / denHi
            let hi = qHi + qLo
            return (hi, (qHi - hi) + qLo)
        }

        let (gHi, gLo) = tgammaExactPositiveScalarHiLo(absX)
        let dHi = sinHi * absX
        let dLo = (-dHi).addingProduct(sinHi, absX) + sinLo * absX
        let p0 = dHi * gHi
        let pErr = (-p0).addingProduct(dHi, gHi) + dHi * gLo + dLo * gHi
        let prodHi = p0 + pErr
        let prodLo = (p0 - prodHi) + pErr
        let qHi = piHi / prodHi
        let qLo = (piHi.addingProduct(-qHi, prodHi) + piLo.addingProduct(-qHi, prodLo)) / prodHi
        let hi = qHi + qLo
        return (hi, (qHi - hi) + qLo)
    }
}
