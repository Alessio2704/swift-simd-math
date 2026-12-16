// MARK: - SIMD Gamma Functions: lgamma & tgamma (<= 2 ULP, Pure Swift IEEE-754)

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
                (bits &- SIMD2<UInt64>(repeating: 0x0010_0000_0000_0000))
                    .>= SIMD2<UInt64>(repeating: 0x7E20_0000_0000_0000)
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
        let valid = (x .>= SIMD2<Double>(repeating: 0.5)) .& (x .<= SIMD2<Double>(repeating: 171.624))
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
        let inSmall = x .< SIMD2<Double>(repeating: 8.0)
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
        let sIsLane0 = x[0] < 8.0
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
        let isLt15 = x .< SIMD2<Double>(repeating: 1.5)
        let isR0 = x .< SIMD2<Double>(repeating: 0.5)
        let base = SIMD2<Double>(repeating: 1.5)
            .replacing(with: SIMD2<Double>(repeating: 0.5), where: isLt15)
            .replacing(with: SIMD2<Double>(repeating: -0.5), where: isR0)
        let shift = SIMD2<Double>(repeating: 2.0)
            .replacing(with: SIMD2<Double>(repeating: 1.0), where: isLt15)
            .replacing(with: 0.0, where: isR0)
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let shifted = magic.addingProduct(x - base, SIMD2<Double>(repeating: 32.0))
        let kD = shifted - magic
        let idx = unsafeBitCast(shifted, to: SIMD2<UInt64>.self) & 255
        let t = x - base.addingProduct(kD, SIMD2<Double>(repeating: 0.03125))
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
        let ln2Hi = SIMD2<Double>(repeating: 0x1.62e42fefa3800p-1)
        let ln2Lo = SIMD2<Double>(repeating: 0x1.ef35793c76730p-45)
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
        let ln2PiHalfHi = SIMD2<Double>(repeating: 0x1.d67f1c864beb4p-1)
        let ln2PiHalfLo = SIMD2<Double>(repeating: 0x1.65b5a1b7ff5dfp-55)
        let loAll = sErr + pLo + (ln2PiHalfHi + rem) + ln2PiHalfLo
        let hi = sHi + loAll
        return (hi, (sHi - hi) + loAll)
    }

    /// Vectorized `tgamma(x)` for `x in [0.5, 171.624]`.
    @usableFromInline
    @inline(never)
    static func tgammaPositiveFast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let inSmall = x .< SIMD2<Double>(repeating: 8.0)
        if all(inSmall) {
            return tgammaSmall(x)
        }
        let inStirling = .!inSmall
        if all(inStirling) {
            return tgammaStirling(x)
        }
        let safeS = x.replacing(with: SIMD2<Double>(repeating: 1.5), where: .!inSmall)
        let safeL = x.replacing(with: SIMD2<Double>(repeating: 10.0), where: .!inStirling)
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
        for _ in 0..<6 {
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
        let (invGHi, invGLo) = rgamma12PolyHiLo(u - SIMD2<Double>(repeating: 1.5))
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

        let log2EHi = SIMD2<Double>(repeating: 0x1.71547652b82fep+0)
        let log2ELo = SIMD2<Double>(repeating: 0x1.777d0ffda0d24p-56)
        let qHi = x * log2EHi
        let qLo = (-qHi).addingProduct(x, log2EHi).addingProduct(x, log2ELo)

        // Exact TwoSum for pHi - qHi
        let sHi = pHi - qHi
        let v = sHi - pHi
        let sErr = (pHi - (sHi - v)) - (qHi + v)

        let invX = SIMD2<Double>(repeating: 1.0) / x
        let remLog2 = (stirlingPoly(invX * invX) * invX) * log2EHi
        let cHi = SIMD2<Double>(repeating: 0x1.536439a4c6efcp+0)
        let cLo = SIMD2<Double>(repeating: -0x1.49e49a361efebp-54)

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
        let nearOverflow = finalHi .>= SIMD2<Double>(repeating: 1020.0)
        let hiAdj = finalHi.replacing(with: finalHi - SIMD2<Double>(repeating: 512.0), where: nearOverflow)
        let scale = SIMD2<Double>(repeating: 1.0).replacing(
            with: SIMD2<Double>(repeating: 0x1.0p512), where: nearOverflow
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
        if (x.bitPattern &- 0x0010_0000_0000_0000) < 0x7E20_0000_0000_0000 {
            return x < 8.0
                ? lgammaSmallScalar(x, lgammaTable: lgammaTable, logTable: logTable)
                : lgammaStirlingScalar(x, logTable: logTable)
        }
        if x < 0.0, x > -8.0 {
            let frac = Swift.abs(x - x.rounded(.toNearestOrAwayFromZero))
            if frac >= 1.0e-100 {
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
        if x >= 2.556348e305 { return .infinity }
        if (x.bitPattern &- 0x0010_0000_0000_0000) < 0x7E20_0000_0000_0000 {
            return lgammaPositiveFast(
                SIMD2<Double>(repeating: x),
                lgammaTable: Self.lgammaTablePointer.pointer,
                logTable: Self.logTablePointer.pointer
            )[0]
        }
        if x >= 0.5 {
            let lnX = log(SIMD2<Double>(repeating: x))[0]
            return x * (lnX - 1.0) - 0.5 * lnX + 9.18938533204672742e-01
        }
        if x == 0.0 { return .infinity }
        if Swift.abs(x) < 1.0e-100 {
            return -log(SIMD2<Double>(repeating: Swift.abs(x)))[0]
        }
        let rounded = x.rounded(.toNearestOrAwayFromZero)
        if x == rounded { return .infinity }

        let frac = Swift.abs(x - rounded)
        let absX = -x
        if absX < 160.0 {
            if frac >= 1.0e-100 {
                if absX < 8.0 {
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
        let lnPiHi = 0x1.250d048e7a1bdp+0
        let lnPiLo = -0x1.2da597517f09bp-56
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
        if Swift.abs(x) < 1.0e-100 { return 1.0 / x }
        if x == .infinity { return .infinity }
        if x == -.infinity { return .nan }
        if x > 171.62437695630272 { return .infinity }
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
        if x < -184.0 { return isNegResult ? -0.0 : 0.0 }

        let frac = Swift.abs(x - x.rounded(.toNearestOrAwayFromZero))
        let absX = -x
        let mag: Double
        if absX < 8.0 {
            mag = gammaReflectionRatioHiLo(absX: absX, frac: frac).hi
        } else {
            let tables = powerTables
            let (sinHi, sinLo) = sinPiScalarHiLo(frac)
            let d0 = sinHi * absX
            let dErr = (-d0).addingProduct(sinHi, absX) + sinLo * absX
            let denHi = d0 + dErr
            let denLo = (d0 - denHi) + dErr
            let piHi = 3.14159265358979312e+00
            let piLo = 1.22464679914735321e-16
            let rHi = piHi / denHi
            let rLo = (piHi.addingProduct(-rHi, denHi) + piLo.addingProduct(-rHi, denLo)) / denHi
            let (lrHi, lrLoBase) = log2HiLoTable(
                bits: SIMD2<UInt64>(repeating: rHi.bitPattern),
                logTable: tables.log
            )
            let lrLo = lrLoBase[0] + (rLo / rHi) * 0x1.71547652b82fep+0
            let (lgHi, lgLo) = tgammaStirlingLog2HiLo(SIMD2<Double>(repeating: absX))
            let diffHi = lrHi[0] - lgHi[0]
            let v = diffHi - lrHi[0]
            let diffErr = (lrHi[0] - (diffHi - v)) - (lgHi[0] + v)
            let loAll = diffErr + lrLo - lgLo[0]
            let eHi = diffHi + loAll
            let eLo = (diffHi - eHi) + loAll
            if eHi < -1075.0 {
                mag = 0.0
            } else if eHi > 1024.0 {
                mag = .infinity
            } else if eHi < -1020.0 {
                let scaled = exp2TableFast(
                    hi: SIMD2<Double>(repeating: eHi + 1024.0),
                    lo: SIMD2<Double>(repeating: eLo),
                    expTable: tables.exp
                )[0]
                mag = (scaled * 0x1.0p-512) * 0x1.0p-512
            } else if eHi >= 1020.0 {
                let scaled = exp2TableFast(
                    hi: SIMD2<Double>(repeating: eHi - 512.0),
                    lo: SIMD2<Double>(repeating: eLo),
                    expTable: tables.exp
                )[0]
                mag = scaled * 0x1.0p512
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
        let piHi = 3.14159265358979312e+00
        let piLo = 1.22464679914735321e-16
        let c3Hi = -5.16771278004997026e+00
        let c3Lo = 2.26656228257894474e-16

        let sHi = f * piHi
        let sErr = (-sHi).addingProduct(f, piHi)
        let t3Hi = f3 * c3Hi
        let t3Err = (-t3Hi).addingProduct(f3, c3Hi)
        let sumHi = sHi + t3Hi
        let sumErr = (sHi - sumHi) + t3Hi

        let r01 = (2.55016403987734508e+00).addingProduct(f2, -5.99264529320726380e-01)
        let r23 = (8.21458866069244426e-02).addingProduct(f2, -7.37043084476165806e-03)
        let r46 = (4.66301650775197856e-04)
            .addingProduct(f2, -2.19085642294756898e-05)
            .addingProduct(f4, 7.75374162400719320e-07)
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f4 * f4, r46)
        let lo0 = (sErr + t3Err + sumErr).addingProduct(f, piLo).addingProduct(f3, c3Lo.addingProduct(f2, remPoly))
        let hi = sumHi + lo0
        return (hi, (sumHi - hi) + lo0)
    }

    /// High-accuracy scalar `Gamma(a)` for `a in [0.5, 170]` returning a compensated `(hi, lo)` pair.
    private static func tgammaExactPositiveScalarHiLo(_ a: Double) -> (hi: Double, lo: Double) {
        if a >= 8.0 {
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
        let (invGHi, invGLo) = rgamma12PolyHiLo(SIMD2<Double>(repeating: u - 1.5))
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
        let p01 = SIMD2<Double>(repeating: 8.33333333333333287e-02)
            .addingProduct(w, SIMD2<Double>(repeating: -2.77777777777398795e-03))
        let p23 = SIMD2<Double>(repeating: 7.93650789752405853e-04)
            .addingProduct(w, SIMD2<Double>(repeating: -5.95236584505704869e-04))
        let p46 = SIMD2<Double>(repeating: 8.41470085250314707e-04)
            .addingProduct(w, SIMD2<Double>(repeating: -1.89038299388771510e-03))
            .addingProduct(w2, SIMD2<Double>(repeating: 5.06590536015613224e-03))
        return p01.addingProduct(w2, p23).addingProduct(w4, p46)
    }

    /// Evaluates compensated `1 / Gamma(1.5 + t)` on `t in [-0.5, 0.5]` as `(hi, lo)` on `SIMD2<Double>`.
    @usableFromInline
    @inline(__always)
    static func rgamma12PolyHiLo(_ t: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let c0 = SIMD2<Double>(repeating: 1.12837916709551256e+00)
        let c1 = SIMD2<Double>(repeating: -4.11745264452830981e-02)
        let p23 = SIMD2<Double>(repeating: -5.26654435525544473e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 1.75102026043934572e-01))
        let p45 = SIMD2<Double>(repeating: 5.09668602477062263e-02)
            .addingProduct(t, SIMD2<Double>(repeating: -4.21551693685356180e-02))
        let p67 = SIMD2<Double>(repeating: 6.61289782681797472e-03)
            .addingProduct(t, SIMD2<Double>(repeating: 2.12073144257358482e-03))
        let p89 = SIMD2<Double>(repeating: -1.11073025446831587e-03)
            .addingProduct(t, SIMD2<Double>(repeating: 1.52357620754171662e-04))
        let p1011 = SIMD2<Double>(repeating: 2.53552034610862564e-05)
            .addingProduct(t, SIMD2<Double>(repeating: -1.38968055640370449e-05))
        let p1213 = SIMD2<Double>(repeating: 2.15621322023480843e-06)
            .addingProduct(t, SIMD2<Double>(repeating: 5.79415946563359662e-08))
        let p1415 = SIMD2<Double>(repeating: -8.91747996362538821e-08)
            .addingProduct(t, SIMD2<Double>(repeating: 1.71076164952394848e-08))
        let p1617 = SIMD2<Double>(repeating: -8.47527852114779266e-10)
            .addingProduct(t, SIMD2<Double>(repeating: -2.76936022375561989e-10))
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
        let uOff = u &- 0x3FE6_9009_0000_0000
        let k = Double(Int64(bitPattern: uOff) &>> 52)
        let z = Double(bitPattern: u &- (uOff & 0xFFF0_0000_0000_0000))
        let e = table[Int(truncatingIfNeeded: (uOff &>> 45) & 127)]
        let r = (-1.0).addingProduct(z, e.invC)
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = (-0.5).addingProduct(r, 0x1.5555555555555p-2)
        let p23 = (-0.25).addingProduct(r, 0x1.999999999999ap-3)
        let p45 = (-0x1.5555555555555p-3).addingProduct(r, 0x1.2492492492492p-3)
        let poly = r2 * p01.addingProduct(r2, p23).addingProduct(r4, p45)
        let hi0 = e.logC + r
        let lo0 = ((e.logC - hi0) + r) + poly
        let ln2Hi = 0x1.62e42fefa3800p-1
        let ln2Lo = 0x1.ef35793c76730p-45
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
        let r01 = (2.55016403987734508e+00).addingProduct(f2, -5.99264529320726380e-01)
        let r23 = (8.21458866069244426e-02).addingProduct(f2, -7.37043084476165806e-03)
        let r46 = (4.66301650775197856e-04)
            .addingProduct(f2, -2.19085642294756898e-05)
            .addingProduct(f4, 7.75374162400719320e-07)
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let tail = (f * 1.22464679914735321e-16).addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, -5.16771278004997026e+00)
        return mid.addingProduct(f, 3.14159265358979312e+00)
    }

    /// Scalar 1-lane 209-entry `Q(u)` LUT evaluation for `u in (0, 8.0)` without `log` calls.
    @inline(__always)
    private static func lgammaSmallCoreScalar(
        _ x: Double,
        lgammaTable: UnsafePointer<LgammaTableEntry>
    ) -> (valHi: Double, valLo: Double, isLt15: Bool) {
        let isLt15 = x < 1.5
        let isR0 = x < 0.5
        let base = isR0 ? -0.5 : (isLt15 ? 0.5 : 1.5)
        let shift = isR0 ? 0.0 : (isLt15 ? 1.0 : 2.0)
        let magic = 6_755_399_441_055_744.0
        let shifted = magic.addingProduct(x - base, 32.0)
        let kD = shifted - magic
        let idx = Int(truncatingIfNeeded: shifted.bitPattern & 255)
        let t = x - base.addingProduct(kD, 0.03125)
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
        let p01 = (8.33333333333333287e-02).addingProduct(w, -2.77777777777398795e-03)
        let p23 = (7.93650789752405853e-04).addingProduct(w, -5.95236584505704869e-04)
        let p46 = (8.41470085250314707e-04)
            .addingProduct(w, -1.89038299388771510e-03)
            .addingProduct(w2, 5.06590536015613224e-03)
        let rem = p01.addingProduct(w2, p23).addingProduct(w4, p46) * invX
        let (lnHi, lnLo) = mantissaLogGalScalarHiLo(x, table: logTable)
        let h = x - 0.5
        let pHi = h * lnHi
        let pLo = (-pHi).addingProduct(h, lnHi).addingProduct(h, lnLo)
        let sHi = pHi - x
        let v = sHi - pHi
        let sErr = (pHi - (sHi - v)) - (x + v)
        return sHi + (sErr + pLo + (0x1.d67f1c864beb4p-1 + rem) + 0x1.65b5a1b7ff5dfp-55)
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
        let lnPiHi = 0x1.250d048e7a1bdp+0
        let lnPiLo = -0x1.2da597517f09bp-56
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
            with: SIMD2<Double>(repeating: 10.0),
            where: .!isNegLarge
        )
        let logTable = Self.logTablePointer.pointer
        let (lgHi, lgLo) = lgammaStirlingHiLo(posArg, table: logTable)
        let safeFrac = frac.replacing(with: SIMD2<Double>(repeating: 0.5), where: .!isNegLarge)
        let (sinHi, sinLo) = evalSinPiHalfHiLo(safeFrac)
        let (lnSinHi, lnSinLoBase) = mantissaLogGalHiLo(sinHi, table: logTable)
        let lnSinLo = lnSinLoBase + sinLo / sinHi
        let lnPiHi = SIMD2<Double>(repeating: 0x1.250d048e7a1bdp+0)
        let lnPiLo = SIMD2<Double>(repeating: -0x1.2da597517f09bp-56)
        let aHi = lnPiHi - lnSinHi
        let v1 = aHi - lnPiHi
        let aErr = (lnPiHi - (aHi - v1)) - (lnSinHi + v1)
        let dHi = aHi - lgHi
        let v2 = dHi - aHi
        let dErr = (aHi - (dHi - v2)) - (lgHi + v2)
        var out = dHi + (dErr + aErr + lnPiLo - lnSinLo - lgLo)

        let needsExact = isNegLarge .& (Self.abs(out) .< SIMD2<Double>(repeating: 0.30) * (aHi + Self.abs(lgHi)))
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
        let r01 = SIMD2<Double>(repeating: 2.55016403987734508e+00)
            .addingProduct(f2, SIMD2<Double>(repeating: -5.99264529320726380e-01))
        let r23 = SIMD2<Double>(repeating: 8.21458866069244426e-02)
            .addingProduct(f2, SIMD2<Double>(repeating: -7.37043084476165806e-03))
        let r46 = SIMD2<Double>(repeating: 4.66301650775197856e-04)
            .addingProduct(f2, SIMD2<Double>(repeating: -2.19085642294756898e-05))
            .addingProduct(f4, SIMD2<Double>(repeating: 7.75374162400719320e-07))
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let piHi = SIMD2<Double>(repeating: 3.14159265358979312e+00)
        let sHi = f * piHi
        let sErr = (-sHi).addingProduct(f, piHi)
        let tail = sErr.addingProduct(f, SIMD2<Double>(repeating: 1.22464679914735321e-16))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD2<Double>(repeating: -5.16771278004997026e+00))
        let hi = sHi + mid
        return (hi, (sHi - hi) + mid)
    }

    /// Fast 2-division reflection ratio `(qHi, corr)` for `absX >= 8.0` where `ln(ratio) ~= ln(qHi) + corr`.
    private static func lgammaReflectionRatioAndCorr(absX: Double, frac: Double) -> (hi: Double, corr: Double) {
        let piHi = 3.14159265358979312e+00
        let piLo = 1.22464679914735321e-16
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        let (gHi, gLo) = tgammaExactPositiveScalarHiLo(absX)
        let dHi = sinHi * absX
        let dLo = (-dHi).addingProduct(sinHi, absX) + sinLo * absX
        let p0 = dHi * gHi
        let pErr = (-p0).addingProduct(dHi, gHi) + dHi * gLo + dLo * gHi
        let prodHi = p0 + pErr
        let prodLo = (p0 - prodHi) + pErr
        let qHi = piHi / prodHi
        let corr = (piHi.addingProduct(-qHi, prodHi) + piLo.addingProduct(-qHi, prodLo)) * 3.183098861837906715e-01
        return (qHi, corr)
    }

    /// Evaluates reflection magnitude `pi / (sin(pi * frac) * Gamma(1 + absX))` as a compensated `(hi, lo)` pair.
    private static func gammaReflectionRatioHiLo(absX: Double, frac: Double) -> (hi: Double, lo: Double) {
        let piHi = 3.14159265358979312e+00
        let piLo = 1.22464679914735321e-16
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        if absX < 8.0 {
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
                t = u - 1.5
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
