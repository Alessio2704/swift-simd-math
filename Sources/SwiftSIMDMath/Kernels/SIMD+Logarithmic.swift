// MARK: - SIMD Logarithmic Math: log, log2, log10, log1p (<= 1 ULP, Pure Swift IEEE-754)

/// Degree-15 odd Minimax (Remez) coefficients for `ln((1 + z) / (1 - z))` on `|z| <= (sqrt(2)-1)/(sqrt(2)+1)`.
///
/// Used by `mantissaLog` (and `log1pFast`) when no table lookup is used. Substituting
/// `z = (m - 1) / (m + 1)` eliminates all even powers so a degree-15 odd polynomial
/// (`z^3 .. z^15`, evaluated in `z^2`) achieves `< 0.1 ULP` across `m in [sqrt(2)/2, sqrt(2)]`:
///
///     ln(m) = 2*z + z^3 * (c3 + c5*z^2 + c7*z^4 + c9*z^6 + c11*z^8 + c13*z^10 + c15*z^12)
@usableFromInline
enum LogMinimaxPoly {
    /// `z^3` minimax coefficient (`~2 / 3`).
    @inlinable @inline(__always) static var c3: Double { 6.66666666666670960e-01 }
    /// `z^5` minimax coefficient (`~2 / 5`).
    @inlinable @inline(__always) static var c5: Double { 3.99999999995201139e-01 }
    /// `z^7` minimax coefficient (`~2 / 7`).
    @inlinable @inline(__always) static var c7: Double { 2.85714287292042290e-01 }
    /// `z^9` minimax coefficient (`~2 / 9`).
    @inlinable @inline(__always) static var c9: Double { 2.22221991003786201e-01 }
    /// `z^11` minimax coefficient (`~2 / 11`).
    @inlinable @inline(__always) static var c11: Double { 1.81835709984445926e-01 }
    /// `z^13` minimax coefficient (`~2 / 13`).
    @inlinable @inline(__always) static var c13: Double { 1.53131792773929160e-01 }
    /// `z^15` minimax coefficient (`~2 / 15`).
    @inlinable @inline(__always) static var c15: Double { 1.48103626398194216e-01 }
}

/// Degree 2..7 Taylor coefficients for `ln(1 + r) - r` on `|r| <= 1 / 256` (`~0.0039`).
///
/// Used by `mantissaLogGalReduced` after 128-entry Gal table reduction (`r = z * invC - 1`).
/// Because `|r| <= 2^-8`, stopping at `r^7` keeps the truncation error `< 2^-59` (`< 0.01 ULP`):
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

/// Table-indexing and domain-threshold constants for `log`, `log2`, `log10`, and `log1p`.
///
/// The fast paths map `x` into `z in [sqrt(2)/2, sqrt(2))` by subtracting `0x3FE6_9009_0000_0000`
/// (`~0.7051`, chosen so `2^52`-shifted exponent extraction aligns buckets cleanly) and indexing
/// the 128-entry Gal LUT with bits `45..51` (`(uOff >> 45) & 127`).
@usableFromInline
enum LogConstants {
    /// Gal-table centering offset (`0x3FE6_9009_0000_0000`) aligning `z` around `1.0`.
    @inlinable @inline(__always) static var galOffsetBits: UInt64 { 0x3FE6_9009_0000_0000 }
    /// Right-shift (`45 = 52 - 7`) extracting the 7-bit Gal table index.
    @inlinable @inline(__always) static var galIndexShift: UInt64 { 45 }
    /// 7-bit table index mask (`127`) for the 128-entry Gal `log` LUT.
    @inlinable @inline(__always) static var galIndexMask: UInt64 { 127 }
    /// Threshold `2^1020` (`0x1.0p1020`) above which `log1p(x)` delegates to `log(x)`.
    @inlinable @inline(__always) static var log1pFastBound: Double { 0x1.0p1020 }
}

extension SIMDMath {
    // MARK: - Public Logarithmic API

    /// Evaluates IEEE-754 natural logarithm `ln(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.logTablePointer.pointer
        let u = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(any((u &- 1) .>= SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits))) {
            return logCold(x)
        }
        let isSub = u .< SIMD2<UInt64>(repeating: IEEE754.minNormalBits)
        let uNorm = unsafeBitCast(
            x.replacing(with: x * SIMD2<Double>(repeating: IEEE754.subnormalScale), where: isSub),
            to: SIMD2<UInt64>.self
        )
        let expAdj = SIMD2<Int64>.zero.replacing(
            with: SIMD2<Int64>(repeating: Int64(IEEE754.subnormalExpAdjust)),
            where: isSub
        )
        return logTableFast(u: uNorm, expAdjust: expAdj, table: table)
    }

    /// Evaluates IEEE-754 natural logarithm `ln(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: log(x.lowHalf), highHalf: log(x.highHalf))
    }

    /// Evaluates IEEE-754 natural logarithm `ln(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: log(x.lowHalf), highHalf: log(x.highHalf))
    }

    /// Evaluates IEEE-754 base-2 logarithm `log2(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log2(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.logTablePointer.pointer
        let u = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(any((u &- 1) .>= SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits))) {
            return log2Cold(x)
        }
        let isSub = u .< SIMD2<UInt64>(repeating: IEEE754.minNormalBits)
        let uNorm = unsafeBitCast(
            x.replacing(with: x * SIMD2<Double>(repeating: IEEE754.subnormalScale), where: isSub),
            to: SIMD2<UInt64>.self
        )
        let expAdj = SIMD2<Int64>.zero.replacing(
            with: SIMD2<Int64>(repeating: Int64(IEEE754.subnormalExpAdjust)),
            where: isSub
        )
        return log2TableFast(u: uNorm, expAdjust: expAdj, table: table)
    }

    /// Evaluates IEEE-754 base-2 logarithm `log2(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log2(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: log2(x.lowHalf), highHalf: log2(x.highHalf))
    }

    /// Evaluates IEEE-754 base-2 logarithm `log2(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log2(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: log2(x.lowHalf), highHalf: log2(x.highHalf))
    }

    /// Evaluates IEEE-754 base-10 logarithm `log10(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log10(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.logTablePointer.pointer
        let u = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(any((u &- 1) .>= SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits))) {
            return log10Cold(x)
        }
        let isSub = u .< SIMD2<UInt64>(repeating: IEEE754.minNormalBits)
        let uNorm = unsafeBitCast(
            x.replacing(with: x * SIMD2<Double>(repeating: IEEE754.subnormalScale), where: isSub),
            to: SIMD2<UInt64>.self
        )
        let expAdj = SIMD2<Int64>.zero.replacing(
            with: SIMD2<Int64>(repeating: Int64(IEEE754.subnormalExpAdjust)),
            where: isSub
        )
        return log10TableFast(u: uNorm, expAdjust: expAdj, table: table)
    }

    /// Evaluates IEEE-754 base-10 logarithm `log10(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log10(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: log10(x.lowHalf), highHalf: log10(x.highHalf))
    }

    /// Evaluates IEEE-754 base-10 logarithm `log10(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log10(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: log10(x.lowHalf), highHalf: log10(x.highHalf))
    }

    // MARK: - Core Mantissa Decomposition & Degree-15 Minimax Polynomial

    @inlinable
    @inline(__always)
    static func mantissaLog(
        _ x: SIMD2<Double>,
        expBias: SIMD2<Int64> = SIMD2<Int64>(repeating: Int64(IEEE754.exponentBias))
    ) -> (lnM: SIMD2<Double>, expInt: SIMD2<Double>) {
        let b = unsafeBitCast(x, to: SIMD2<Int64>.self)
        var expInt = SIMD2<Double>((b &>> Int64(IEEE754.mantissaBits)) &- expBias)
        var m = unsafeBitCast(
            (b & Int64(bitPattern: IEEE754.mantissaMask)) | Int64(bitPattern: IEEE754.oneBits),
            to: SIMD2<Double>.self
        )

        let mask = m .> SIMD2<Double>(repeating: MathConstants.sqrt2)
        m = m.replacing(with: m * 0.5, where: mask)
        expInt = expInt.replacing(with: expInt + SIMD2<Double>(repeating: 1.0), where: mask)

        let s = m - 1.0
        let z = s / (m + 1.0)
        let z2 = z * z
        let z4 = z2 * z2

        let p01 = SIMD2<Double>(repeating: LogMinimaxPoly.c3)
            .addingProduct(z2, SIMD2<Double>(repeating: LogMinimaxPoly.c5))
        let p23 = SIMD2<Double>(repeating: LogMinimaxPoly.c7)
            .addingProduct(z2, SIMD2<Double>(repeating: LogMinimaxPoly.c9))
        let p45 = SIMD2<Double>(repeating: LogMinimaxPoly.c11)
            .addingProduct(z2, SIMD2<Double>(repeating: LogMinimaxPoly.c13))
        let qHigh = p45.addingProduct(z4, SIMD2<Double>(repeating: LogMinimaxPoly.c15))
        let q = p01.addingProduct(z4, p23).addingProduct(z4 * z4, qHigh)
        // Exact Sterbenz identity: 2z = s - s*z cuts division/addition rounding in z by ~5x.
        return (s.addingProduct(z, (-s).addingProduct(z2, q)), expInt)
    }

    // MARK: - 128-Entry 16-Byte Gal Table-Driven Zero-Division Log Kernels

    @usableFromInline
    struct LogGalReduced: Sendable {
        @usableFromInline
        let k: SIMD2<Double>
        @usableFromInline
        let hi: SIMD2<Double>
        @usableFromInline
        let lo: SIMD2<Double>

        @usableFromInline
        @inline(__always)
        init(k: SIMD2<Double>, hi: SIMD2<Double>, lo: SIMD2<Double>) {
            self.k = k
            self.hi = hi
            self.lo = lo
        }
    }

    @inlinable
    @inline(__always)
    static func mantissaLogGalReduced(
        u: SIMD2<UInt64>,
        expAdjust: SIMD2<Int64>,
        table: UnsafePointer<LogTableEntry>
    ) -> LogGalReduced {
        let uOff = u &- SIMD2<UInt64>(repeating: LogConstants.galOffsetBits)
        let k = SIMD2<Double>((unsafeBitCast(uOff, to: SIMD2<Int64>.self) &>> Int64(IEEE754.mantissaBits)) &- expAdjust)
        let z = unsafeBitCast(u &- (uOff & IEEE754.expSignMask), to: SIMD2<Double>.self)

        let idx = (uOff &>> LogConstants.galIndexShift) & LogConstants.galIndexMask
        let e0 = table[Int(truncatingIfNeeded: idx[0])]
        let e1 = table[Int(truncatingIfNeeded: idx[1])]
        let invC = SIMD2(e0.invC, e1.invC)
        let logC = SIMD2(e0.logC, e1.logC)

        let r = SIMD2<Double>(repeating: -1.0).addingProduct(z, invC)
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = SIMD2<Double>(repeating: LogGalPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: LogGalPoly.c3))
        let p23 = SIMD2<Double>(repeating: LogGalPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: LogGalPoly.c5))
        let p45 = SIMD2<Double>(repeating: LogGalPoly.c6)
            .addingProduct(r, SIMD2<Double>(repeating: LogGalPoly.c7))
        let poly = r2 * p01.addingProduct(r2, p23).addingProduct(r4, p45)
        let hi = logC + r
        let lo = ((logC - hi) + r) + poly
        return LogGalReduced(k: k, hi: hi, lo: lo)
    }

    @inlinable
    @inline(__always)
    static func logTableFast(
        u: SIMD2<UInt64>,
        expAdjust: SIMD2<Int64>,
        table: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let reduced = mantissaLogGalReduced(u: u, expAdjust: expAdjust, table: table)
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2SplitHi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2SplitLo)
        let lo = reduced.lo.addingProduct(reduced.k, ln2Lo)
        return (reduced.hi + lo).addingProduct(reduced.k, ln2Hi)
    }

    @inlinable
    @inline(__always)
    static func log2TableFast(
        u: SIMD2<UInt64>,
        expAdjust: SIMD2<Int64>,
        table: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let reduced = mantissaLogGalReduced(u: u, expAdjust: expAdjust, table: table)
        let invLn2Hi = SIMD2<Double>(repeating: MathConstants.log2EHi)
        let invLn2Lo = SIMD2<Double>(repeating: MathConstants.log2ELo)
        let tail = (reduced.lo * invLn2Hi).addingProduct(reduced.hi, invLn2Lo)
        return reduced.k + tail.addingProduct(reduced.hi, invLn2Hi)
    }

    @inlinable
    @inline(__always)
    static func log10TableFast(
        u: SIMD2<UInt64>,
        expAdjust: SIMD2<Int64>,
        table: UnsafePointer<LogTableEntry>
    ) -> SIMD2<Double> {
        let reduced = mantissaLogGalReduced(u: u, expAdjust: expAdjust, table: table)
        let log10Of2Hi = SIMD2<Double>(repeating: MathConstants.log10Of2Hi)
        let log10Of2Lo = SIMD2<Double>(repeating: MathConstants.log10Of2Lo)
        let invLn10Hi = SIMD2<Double>(repeating: MathConstants.invLn10Hi)
        let invLn10Lo = SIMD2<Double>(repeating: MathConstants.invLn10Lo)
        let tail = (reduced.lo * invLn10Hi)
            .addingProduct(reduced.hi, invLn10Lo)
            .addingProduct(reduced.k, log10Of2Lo)
        return tail.addingProduct(reduced.hi, invLn10Hi).addingProduct(reduced.k, log10Of2Hi)
    }

    @inline(__always)
    private static func prepareLogColdInputs(
        _ x: SIMD2<Double>
    ) -> (uSafe: SIMD2<UInt64>, expAdjust: SIMD2<Int64>, uMinus1: SIMD2<UInt64>) {
        let uMinus1 = unsafeBitCast(x, to: SIMD2<UInt64>.self) &- SIMD2<UInt64>(repeating: 1)
        let isSubnormal = uMinus1 .< SIMD2<UInt64>(repeating: IEEE754.mantissaMask)
        let isNotPosFinite = uMinus1 .>= SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)
        var safeX = x.replacing(with: x * SIMD2<Double>(repeating: IEEE754.subnormalScale), where: isSubnormal)
        safeX = safeX.replacing(with: 1.0, where: isNotPosFinite)
        let expAdjust = SIMD2<Int64>.zero.replacing(
            with: SIMD2<Int64>(repeating: Int64(IEEE754.subnormalExpAdjust)),
            where: isSubnormal
        )
        return (unsafeBitCast(safeX, to: SIMD2<UInt64>.self), expAdjust, uMinus1)
    }

    @usableFromInline
    @inline(never)
    static func logCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let (uSafe, expAdjust, uMinus1) = prepareLogColdInputs(x)
        let finite = logTableFast(u: uSafe, expAdjust: expAdjust, table: Self.logTablePointer.pointer)
        return finalizeLogCold(x: x, finiteResult: finite, uMinus1: uMinus1)
    }

    @usableFromInline
    @inline(never)
    static func log2Cold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let (uSafe, expAdjust, uMinus1) = prepareLogColdInputs(x)
        let finite = log2TableFast(u: uSafe, expAdjust: expAdjust, table: Self.logTablePointer.pointer)
        return finalizeLogCold(x: x, finiteResult: finite, uMinus1: uMinus1)
    }

    @usableFromInline
    @inline(never)
    static func log10Cold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let (uSafe, expAdjust, uMinus1) = prepareLogColdInputs(x)
        let finite = log10TableFast(u: uSafe, expAdjust: expAdjust, table: Self.logTablePointer.pointer)
        return finalizeLogCold(x: x, finiteResult: finite, uMinus1: uMinus1)
    }

    @inline(__always)
    private static func finalizeLogCold(
        x: SIMD2<Double>,
        finiteResult: SIMD2<Double>,
        uMinus1: SIMD2<UInt64>
    ) -> SIMD2<Double> {
        let isNotPosFinite = uMinus1 .>= SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)
        var special = x + x
        special = special.replacing(with: SIMD2<Double>(repeating: -.infinity), where: x .== .zero)
        special = special.replacing(with: SIMD2<Double>(repeating: .nan), where: x .< .zero)
        return finiteResult.replacing(with: special, where: isNotPosFinite)
    }

    // MARK: - Double-Double Base Recombination

    @inlinable
    @inline(__always)
    static func combineNaturalLog(lnM: SIMD2<Double>, expInt: SIMD2<Double>) -> SIMD2<Double> {
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2Hi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2Lo)
        return lnM.addingProduct(expInt, ln2Lo).addingProduct(expInt, ln2Hi)
    }

    /// Evaluates IEEE-754 `log1p(x) = ln(1 + x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log1p(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (x .> SIMD2<Double>(repeating: -1.0)) .& (x .< SIMD2<Double>(repeating: .infinity))
        if _slowPath(any(.!isValid)) {
            return log1pCold(x)
        }
        return log1pFast(x)
    }

    /// Evaluates IEEE-754 `log1p(x) = ln(1 + x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log1p(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: log1p(x.lowHalf), highHalf: log1p(x.highHalf))
    }

    /// Evaluates IEEE-754 `log1p(x) = ln(1 + x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func log1p(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: log1p(x.lowHalf), highHalf: log1p(x.highHalf))
    }

    // MARK: - Exact Knuth/TwoSum Fast Path & Cold Special-Value Path

    @inlinable
    @inline(__always)
    static func log1pFast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let u = one + x
        let large = x .>= one
        let cSmall = x - (u - one)
        let cLarge = one - (u - x)
        let c = cSmall.replacing(with: cLarge, where: large)

        // When u == 1.0 (|x| <= 2^-54, including -0.0 and subnormals), log1p(x) == x bit-exact.
        // When u == +inf (x near greatestFiniteMagnitude), evaluate log(x) directly.
        let (lnM, expInt) = mantissaLog(u)
        let lnU = combineNaturalLog(lnM: lnM + c / u, expInt: expInt)
        return lnU.replacing(with: x, where: u .== one)
    }

    @usableFromInline
    @inline(never)
    static func log1pCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let isNegOne = x .== SIMD2<Double>(repeating: -1.0)
        let isLess = x .< SIMD2<Double>(repeating: -1.0)
        let isPosInf = x .== SIMD2<Double>(repeating: .infinity)
        let isNaN = x .!= x
        let isHuge = x .> SIMD2<Double>(repeating: LogConstants.log1pFastBound)

        let safeX = x.replacing(with: 0.0, where: isNegOne .| isLess .| isPosInf .| isNaN .| isHuge)
        var result = log1pFast(safeX)
        if _slowPath(any(isHuge)) {
            let hugeLog = log(x.replacing(with: one, where: .!isHuge))
            result = result.replacing(with: hugeLog, where: isHuge)
        }
        result = result.replacing(with: SIMD2<Double>(repeating: -.infinity), where: isNegOne)
        result = result.replacing(with: SIMD2<Double>(repeating: .nan), where: isLess)
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isPosInf)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }
}
