// MARK: - SIMD Gamma Functions: lgamma & tgamma (<= 2 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    // MARK: - Public API: lgamma, tgamma

    /// Evaluates IEEE-754 `lgamma(x) = ln|Gamma(x)|` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let logTable = Self.logTablePointer.pointer
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(
            any(
                (bits &- SIMD2<UInt64>(repeating: 0x0010_0000_0000_0000))
                    .>= SIMD2<UInt64>(repeating: 0x7E20_0000_0000_0000)
            )
        ) {
            return lgammaCold(x)
        }
        return lgammaPositiveFast(x, logTable: logTable)
    }

    /// Evaluates IEEE-754 `lgamma(x) = ln|Gamma(x)|` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: lgamma(x.lowHalf), highHalf: lgamma(x.highHalf))
    }

    /// Evaluates IEEE-754 `lgamma(x) = ln|Gamma(x)|` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func lgamma(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: lgamma(x.lowHalf), highHalf: lgamma(x.highHalf))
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
        logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        var result = SIMD2<Double>.zero
        let inR12 = x .< SIMD2<Double>(repeating: 2.5)
        if any(inR12) {
            let safeX = x.replacing(with: SIMD2<Double>(repeating: 2.0), where: .!inR12)
            let isLt15 = safeX .< SIMD2<Double>(repeating: 1.5)
            let isR0 = safeX .< SIMD2<Double>(repeating: 0.5)
            let shift = SIMD2<Double>(repeating: 2.0)
                .replacing(with: SIMD2<Double>(repeating: 1.0), where: isLt15)
                .replacing(with: 0.0, where: isR0)
            let s = safeX - shift
            let (valHi, valLo) = lgammaPoly2HiLo(s)
            var val = valHi + valLo
            if any(isLt15) {
                let logArg = safeX.replacing(with: safeX.addingProduct(safeX, safeX), where: isR0)
                let safeArg = logArg.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isLt15)
                let (lnHi, lnLo) = mantissaLogHiLo(safeArg)
                let diffHi = valHi - lnHi
                let v = diffHi - valHi
                let diffErr = (valHi - (diffHi - v)) - (lnHi + v)
                val = val.replacing(with: diffHi + (diffErr + valLo - lnLo), where: isLt15)
            }
            result = result.replacing(with: val, where: inR12)
        }
        let isGe25 = .!inR12 .& (x .< SIMD2<Double>(repeating: 8.0))
        if any(isGe25) {
            let inR3 = isGe25 .& (x .< SIMD2<Double>(repeating: 4.5))
            if any(inR3) {
                let t =
                    x.replacing(with: SIMD2<Double>(repeating: 3.5), where: .!inR3)
                    - SIMD2<Double>(repeating: 3.5)
                result = result.replacing(with: lgammaPoly3(t), where: inR3)
            }
            let inR4 = isGe25 .& (x .>= SIMD2<Double>(repeating: 4.5))
            if any(inR4) {
                let t =
                    x.replacing(with: SIMD2<Double>(repeating: 6.25), where: .!inR4)
                    - SIMD2<Double>(repeating: 6.25)
                result = result.replacing(with: lgammaPoly4(t), where: inR4)
            }
        }
        let inStirling = x .>= SIMD2<Double>(repeating: 8.0)
        if any(inStirling) {
            let safeS = x.replacing(with: SIMD2<Double>(repeating: 10.0), where: .!inStirling)
            result = result.replacing(with: lgammaStirlingHiLo(safeS, table: logTable).hi, where: inStirling)
        }
        return result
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
    @inlinable
    @inline(__always)
    static func tgammaPositiveFast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let inSmall = x .< SIMD2<Double>(repeating: 8.0)
        let inStirling = x .>= SIMD2<Double>(repeating: 8.0)

        var result = SIMD2<Double>.zero
        if any(inSmall) {
            let safeS = x.replacing(with: SIMD2<Double>(repeating: 1.5), where: .!inSmall)
            result = result.replacing(with: tgammaSmall(safeS), where: inSmall)
        }
        if any(inStirling) {
            let safeL = x.replacing(with: SIMD2<Double>(repeating: 10.0), where: .!inStirling)
            result = result.replacing(with: tgammaStirling(safeL), where: inStirling)
        }
        return result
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
        let q = multHi / denHi
        return q + (multHi.addingProduct(-q, denHi) + multLo.addingProduct(-q, denLo)) / denHi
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
    static func lgammaCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let isFastPos =
            (bits &- SIMD2<UInt64>(repeating: 0x0010_0000_0000_0000))
            .< SIMD2<UInt64>(repeating: 0x7E20_0000_0000_0000)
        let rounded = x.rounded(.toNearestOrAwayFromZero)
        let frac = Self.abs(x - rounded)
        let isNegSmall =
            (x .< .zero)
            .& (x .> SIMD2<Double>(repeating: -8.0))
            .& (frac .>= SIMD2<Double>(repeating: 1.0e-100))
        if _slowPath(any(.!(isFastPos .| isNegSmall))) {
            return lgammaNonSmallFallback(x, isFastPos: isFastPos, isNegSmall: isNegSmall, frac: frac)
        }
        let safeX = x.replacing(with: SIMD2<Double>(repeating: -1.5), where: .!isNegSmall)
        let safeFrac = frac.replacing(with: SIMD2<Double>(repeating: 0.5), where: .!isNegSmall)
        var out = lgammaNegSmall(safeX, frac: safeFrac)
        if any(isFastPos) {
            let posLane = isFastPos[0] ? x[0] : x[1]
            let posOut = lgammaPositiveFast(SIMD2<Double>(repeating: posLane), logTable: Self.logTablePointer.pointer)
            out = out.replacing(with: posOut, where: isFastPos)
        }
        return out
    }

    @inline(never)
    private static func lgammaNonSmallFallback(
        _ x: SIMD2<Double>,
        isFastPos: SIMDMask<SIMD2<Int64>>,
        isNegSmall: SIMDMask<SIMD2<Int64>>,
        frac: SIMD2<Double>
    ) -> SIMD2<Double> {
        let isNegLarge =
            (x .<= SIMD2<Double>(repeating: -8.0))
            .& (x .> SIMD2<Double>(repeating: -160.0))
            .& (frac .>= SIMD2<Double>(repeating: 1.0e-100))
        if _slowPath(any(.!(isFastPos .| isNegSmall .| isNegLarge))) {
            return SIMD2<Double>(lgammaColdLane(x[0]), lgammaColdLane(x[1]))
        }
        var out = SIMD2<Double>.zero
        if any(isNegLarge) {
            out = out.replacing(with: lgammaNegLarge(x, isNegLarge: isNegLarge, frac: frac), where: isNegLarge)
        }
        if any(isNegSmall) {
            let safeX = x.replacing(with: SIMD2<Double>(repeating: -1.5), where: .!isNegSmall)
            let safeFrac = frac.replacing(with: SIMD2<Double>(repeating: 0.5), where: .!isNegSmall)
            out = out.replacing(with: lgammaNegSmall(safeX, frac: safeFrac), where: isNegSmall)
        }
        if any(isFastPos) {
            let posLane = isFastPos[0] ? x[0] : x[1]
            let posOut = lgammaPositiveFast(SIMD2<Double>(repeating: posLane), logTable: Self.logTablePointer.pointer)
            out = out.replacing(with: posOut, where: isFastPos)
        }
        return out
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
            return lgammaPositiveFast(SIMD2<Double>(repeating: x), logTable: Self.logTablePointer.pointer)[0]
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
                    return lgammaNegSmall(
                        SIMD2<Double>(repeating: x),
                        frac: SIMD2<Double>(repeating: frac)
                    )[0]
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
        let (lgHi, lgLo) = lgammaStirlingHiLo(SIMD2<Double>(repeating: absX), table: Self.logTablePointer.pointer)
        let (lnSinHi, lnSinLoBase) = mantissaLogHiLo(SIMD2<Double>(repeating: sinHi))
        let (lnXHi, lnXLo) = mantissaLogHiLo(SIMD2<Double>(repeating: absX))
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

    /// Evaluates `lgamma(2 + s)` on `s in [-0.5, 0.5]` as a compensated `(hi, lo)` pair.
    @inlinable
    @inline(__always)
    static func lgammaPoly2HiLo(_ s: SIMD2<Double>) -> (SIMD2<Double>, SIMD2<Double>) {
        let s2 = s * s
        let s4 = s2 * s2
        let s8 = s4 * s4
        let p23 = SIMD2<Double>(repeating: -6.73523010531980881e-02)
            .addingProduct(s, SIMD2<Double>(repeating: 2.05808084277845464e-02))
        let p45 = SIMD2<Double>(repeating: -7.38555102867411144e-03)
            .addingProduct(s, SIMD2<Double>(repeating: 2.89051033074158364e-03))
        let p67 = SIMD2<Double>(repeating: -1.19275391169541812e-03)
            .addingProduct(s, SIMD2<Double>(repeating: 5.09669524739280485e-04))
        let p89 = SIMD2<Double>(repeating: -2.23154758703673548e-04)
            .addingProduct(s, SIMD2<Double>(repeating: 9.94575129017688877e-05))
        let p1011 = SIMD2<Double>(repeating: -4.49262320936051683e-05)
            .addingProduct(s, SIMD2<Double>(repeating: 2.05072105479096009e-05))
        let p1213 = SIMD2<Double>(repeating: -9.43954192102471465e-06)
            .addingProduct(s, SIMD2<Double>(repeating: 4.37489252063603133e-06))
        let p1415 = SIMD2<Double>(repeating: -2.03881924845642223e-06)
            .addingProduct(s, SIMD2<Double>(repeating: 9.54951039295953227e-07))
        let p1617 = SIMD2<Double>(repeating: -4.51118119101630916e-07)
            .addingProduct(s, SIMD2<Double>(repeating: 2.12969272731522813e-07))
        let p1819 = SIMD2<Double>(repeating: -9.50141642542338478e-08)
            .addingProduct(s, SIMD2<Double>(repeating: 4.50998356752180815e-08))
        let p2021 = SIMD2<Double>(repeating: -3.13142853608867052e-08)
            .addingProduct(s, SIMD2<Double>(repeating: 1.49635731911920026e-08))
        let t0 = p23.addingProduct(s2, p45).addingProduct(s4, p67.addingProduct(s2, p89))
        let t1 = p1011.addingProduct(s2, p1213).addingProduct(s4, p1415.addingProduct(s2, p1617))
        let tail = t0.addingProduct(s8, t1.addingProduct(s8, p1819.addingProduct(s2, p2021)))
        let c1Tail = SIMD2<Double>(repeating: 3.22467033424113203e-01).addingProduct(s, tail)
        let c0 = SIMD2<Double>(repeating: 4.22784335098467134e-01)
        let hi0 = s * c0
        let lo0 = (-hi0).addingProduct(s, c0).addingProduct(s2, c1Tail)
        let hi = hi0 + lo0
        let lo = (hi0 - hi) + lo0
        return (hi, lo)
    }

    /// Evaluates `lgamma(3.5 + t)` on `t in [-1.0, 1.0]` (`x in [2.5, 4.5]`) with compensated leading terms.
    @inlinable
    @inline(__always)
    static func lgammaPoly3(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let c0Hi = SIMD2<Double>(repeating: 0x1.3373018970a36p+0)
        let c0Lo = SIMD2<Double>(repeating: -0x1.1f8a93cc89ef5p-54)
        let c1Hi = SIMD2<Double>(repeating: 0x1.1a68793defc15p+0)
        let c1Lo = SIMD2<Double>(repeating: 0x1.852ae2da9801fp-54)
        let p23 = SIMD2<Double>(repeating: 0x1.52494db9b8c8cp-3)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.27781d4bb0940p-6))
        let p45 = SIMD2<Double>(repeating: 0x1.7ff6b372eeeb1p-9)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.29143cf151198p-11))
        let p67 = SIMD2<Double>(repeating: 0x1.fb1924e7c7ca4p-14)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.cc91773ce4e2cp-16))
        let p89 = SIMD2<Double>(repeating: 0x1.b471a0e7803b0p-18)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.aa5f5db804891p-20))
        let p1011 = SIMD2<Double>(repeating: 0x1.aa16a67d8f36cp-22)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.b14458d55e7f5p-24))
        let p1213 = SIMD2<Double>(repeating: 0x1.be871dae38415p-26)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.d14984f4610d3p-28))
        let p1415 = SIMD2<Double>(repeating: 0x1.eb698d37416cap-30)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.04863488e685ap-31))
        let p1617 = SIMD2<Double>(repeating: 0x1.0401544f2b755p-33)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.13c10844fa81dp-35))
        let p1819 = SIMD2<Double>(repeating: 0x1.beea2499fe762p-37)
            .addingProduct(t, SIMD2<Double>(repeating: -0x1.ecf95b94c9d43p-39))
        let mid = p89.addingProduct(t2, p1011).addingProduct(t4, p1213.addingProduct(t2, p1415))
        let hi = p1617.addingProduct(t2, p1819)
        let tail = (t2 * p23).addingProduct(t4, p45.addingProduct(t2, p67)).addingProduct(t8, mid.addingProduct(t8, hi))
        let p1Hi = t * c1Hi
        let p1Lo = (-p1Hi).addingProduct(t, c1Hi).addingProduct(t, c1Lo)
        let sHi = c0Hi + p1Hi
        let v = sHi - c0Hi
        let sErr = (c0Hi - (sHi - v)) + (p1Hi - v)
        return sHi + (sErr + c0Lo + p1Lo + tail)
    }

    /// Evaluates `lgamma(6.25 + t)` on `t in [-1.75, 1.75]` (`x in [4.5, 8.0]`).
    @inlinable
    @inline(__always)
    static func lgammaPoly4(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let p01 = SIMD2<Double>(repeating: 5.21960398699022932e+00)
            .addingProduct(t, SIMD2<Double>(repeating: 1.75045352688373601e+00))
        let p23 = SIMD2<Double>(repeating: 8.67396165794623586e-02)
            .addingProduct(t, SIMD2<Double>(repeating: -5.00349204919906324e-03))
        let p45 = SIMD2<Double>(repeating: 4.31883233279843127e-04)
            .addingProduct(t, SIMD2<Double>(repeating: -4.46278363667133041e-05))
        let p67 = SIMD2<Double>(repeating: 5.11197689097427779e-06)
            .addingProduct(t, SIMD2<Double>(repeating: -6.25956215030556405e-07))
        let p89 = SIMD2<Double>(repeating: 8.03012496071533379e-08)
            .addingProduct(t, SIMD2<Double>(repeating: -1.06598837814317062e-08))
        let p1011 = SIMD2<Double>(repeating: 1.45228017195729028e-09)
            .addingProduct(t, SIMD2<Double>(repeating: -2.01960967706236818e-10))
        let p1213 = SIMD2<Double>(repeating: 2.86445704787762120e-11)
            .addingProduct(t, SIMD2<Double>(repeating: -4.10429465084644400e-12))
        let p1415 = SIMD2<Double>(repeating: 5.63793642135317440e-13)
            .addingProduct(t, SIMD2<Double>(repeating: -8.23103470156009793e-14))
        let p1617 = SIMD2<Double>(repeating: 1.74788611240579715e-14)
            .addingProduct(t, SIMD2<Double>(repeating: -2.60164370981203568e-15))
        let lo = p01.addingProduct(t2, p23).addingProduct(t4, p45.addingProduct(t2, p67))
        let mid = p89.addingProduct(t2, p1011).addingProduct(t4, p1213.addingProduct(t2, p1415))
        return lo.addingProduct(t8, mid.addingProduct(t8, p1617))
    }

    /// Pure-SIMD double-double `ln(x)` for positive normal `x`, returning a compensated `(hi, lo)` pair.
    @inlinable
    @inline(__always)
    static func mantissaLogHiLo(_ x: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let b = unsafeBitCast(x, to: SIMD2<Int64>.self)
        var expInt = SIMD2<Double>((b &>> 52) &- SIMD2<Int64>(repeating: 1023))
        var m = unsafeBitCast((b & 0x000F_FFFF_FFFF_FFFF) | 0x3FF0_0000_0000_0000, to: SIMD2<Double>.self)
        let isHigh = m .> SIMD2<Double>(repeating: 1.4142135623730950488)
        m = m.replacing(with: m * 0.5, where: isHigh)
        expInt = expInt.replacing(with: expInt + SIMD2<Double>(repeating: 1.0), where: isHigh)

        let f = m - SIMD2<Double>(repeating: 1.0)
        let z = f / (m + SIMD2<Double>(repeating: 1.0))
        let z2 = z * z
        let z4 = z2 * z2
        let p01 = SIMD2<Double>(repeating: 6.66666666666670960e-01)
            .addingProduct(z2, SIMD2<Double>(repeating: 3.99999999995201139e-01))
        let p23 = SIMD2<Double>(repeating: 2.85714287292042290e-01)
            .addingProduct(z2, SIMD2<Double>(repeating: 2.22221991003786201e-01))
        let p45 = SIMD2<Double>(repeating: 1.81835709984445926e-01)
            .addingProduct(z2, SIMD2<Double>(repeating: 1.53131792773929160e-01))
        let qHigh = p45.addingProduct(z4, SIMD2<Double>(repeating: 1.48103626398194216e-01))
        let q = p01.addingProduct(z4, p23).addingProduct(z4 * z4, qHigh)
        let lnTail = z * (-f).addingProduct(z2, q)
        let lnMHi = f + lnTail
        let lnMLo = (f - lnMHi) + lnTail
        let eHi = expInt * SIMD2<Double>(repeating: 6.93147180559945286e-01)
        let lnHi = eHi + lnMHi
        let v = lnHi - eHi
        let lnLo =
            ((eHi - (lnHi - v)) + (lnMHi - v))
            + lnMLo.addingProduct(expInt, SIMD2<Double>(repeating: 2.31904681384629956e-17))
        return (lnHi, lnLo)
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

    /// Direct vectorized reflection `lgamma(x)` for `x in (-8.0, 0.0)` (`frac >= 1e-100`), avoiding `needsExact` branching.
    @inline(__always)
    private static func lgammaNegSmall(_ x: SIMD2<Double>, frac: SIMD2<Double>) -> SIMD2<Double> {
        let absX = -x
        let (sinHi, sinLo) = evalSinPiHalfHiLo(frac)
        let one = SIMD2<Double>(repeating: 1.0)
        let isLt1 = absX .< one
        var u = absX
        var multHi = absX.replacing(with: one, where: isLt1)
        var multLo = SIMD2<Double>.zero
        let two = SIMD2<Double>(repeating: 2.0)
        let ge2a = u .>= two
        let nextUa = u - one
        let pa = multHi * nextUa
        let nextLoa = (-pa).addingProduct(multHi, nextUa)
        multHi = multHi.replacing(with: pa, where: ge2a)
        multLo = multLo.replacing(with: nextLoa, where: ge2a)
        u = u.replacing(with: nextUa, where: ge2a)

        let ge2b = u .>= two
        let nextUb = u - one
        let pb = multHi * nextUb
        let nextLob = (-pb).addingProduct(multHi, nextUb).addingProduct(multLo, nextUb)
        multHi = multHi.replacing(with: pb, where: ge2b)
        multLo = multLo.replacing(with: nextLob, where: ge2b)
        u = u.replacing(with: nextUb, where: ge2b)

        if _slowPath(any(u .>= two)) {
            for _ in 0..<4 {
                let ge2 = u .>= two
                if !any(ge2) { break }
                let nextU = u - one
                let p = multHi * nextU
                let nextLo = (-p).addingProduct(multHi, nextU).addingProduct(multLo, nextU)
                multHi = multHi.replacing(with: p, where: ge2)
                multLo = multLo.replacing(with: nextLo, where: ge2)
                u = u.replacing(with: nextU, where: ge2)
            }
        }
        let t = (u - SIMD2<Double>(repeating: 1.5)).replacing(with: absX - SIMD2<Double>(repeating: 0.5), where: isLt1)
        let (invGHi, invGLo) = rgamma12PolyHiLo(t)
        let piHi = SIMD2<Double>(repeating: 3.14159265358979312e+00)
        let piLo = SIMD2<Double>(repeating: 1.22464679914735321e-16)
        let numHi = piHi * invGHi
        let numLo = (-numHi).addingProduct(piHi, invGHi).addingProduct(piLo, invGHi).addingProduct(piHi, invGLo)
        let denHi = sinHi * multHi
        let denLo = (-denHi).addingProduct(sinHi, multHi).addingProduct(sinHi, multLo).addingProduct(sinLo, multHi)
        let ratio = numHi / denHi
        let invNum = one / numHi
        let corr = (numHi.addingProduct(-ratio, denHi) + numLo.addingProduct(-ratio, denLo)) * invNum
        let reduced = mantissaLogGalReduced(
            u: unsafeBitCast(ratio, to: SIMD2<UInt64>.self),
            expAdjust: .zero,
            table: Self.logTablePointer.pointer
        )
        let ln2Hi = SIMD2<Double>(repeating: 0x1.62e42fefa3800p-1)
        let ln2Lo = SIMD2<Double>(repeating: 0x1.ef35793c76730p-45)
        let lo = (reduced.lo + corr).addingProduct(reduced.k, ln2Lo)
        return (reduced.hi + lo).addingProduct(reduced.k, ln2Hi)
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
        let (lgHi, lgLo) = lgammaStirlingHiLo(posArg, table: Self.logTablePointer.pointer)
        let safeFrac = frac.replacing(with: SIMD2<Double>(repeating: 0.5), where: .!isNegLarge)
        let (sinHi, sinLo) = evalSinPiHalfHiLo(safeFrac)
        let (lnSinHi, lnSinLoBase) = mantissaLogHiLo(sinHi)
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
