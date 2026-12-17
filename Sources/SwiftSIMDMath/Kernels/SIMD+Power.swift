// MARK: - SIMD Power Math (256-Entry 16-Byte Log2 + 128-Entry Exp2, <= 2 ULP, Pure Swift IEEE-754)

/// Degree 2..7 Taylor tail coefficients for `log2(1 + u)` on `u in [-1/512, 1/512]`.
///
/// Used by `log2HiLoCore` after 256-bucket Gal table reduction (`|u| <= 2^-9`) so the truncated
/// `u^8 / (8 * ln 2)` remainder stays below `2^-74`, preserving `>= 72`-bit intermediate precision
/// before multiplying by large exponents `y`:
///
///     log2(1 + u) = (1 / ln 2) * u + u^2 * (c2 + c3*u + c4*u^2 + c5*u^3 + c6*u^4 + c7*u^5)
///
/// where `c_k = (-1)^(k - 1) / (k * ln 2)`.
@usableFromInline
enum PowLog2Poly {
    /// `-1 / (2 * ln 2)` (`u^2` term).
    @inlinable @inline(__always) static var c2: Double { -0x1.71547652b82fep-1 }
    /// `+1 / (3 * ln 2)` (`u^3` term).
    @inlinable @inline(__always) static var c3: Double { 0x1.ec709dc3a03fdp-2 }
    /// `-1 / (4 * ln 2)` (`u^4` term).
    @inlinable @inline(__always) static var c4: Double { -0x1.71547652b82fep-2 }
    /// `+1 / (5 * ln 2)` (`u^5` term).
    @inlinable @inline(__always) static var c5: Double { 0x1.2776c50ef9bfep-2 }
    /// `-1 / (6 * ln 2)` (`u^6` term).
    @inlinable @inline(__always) static var c6: Double { -0x1.ec709dc3a03fdp-3 }
    /// `+1 / (7 * ln 2)` (`u^7` term).
    @inlinable @inline(__always) static var c7: Double { 0x1.a61762a7aded9p-3 }
}

/// Table-indexing and exponent-range constants for `pow(x, y)`.
///
/// Controls the 256-bucket `log2` decomposition, the 128-entry `exp2` magic-rounding
/// grid (`n = round(p * 128) = 128*k + j`), and the fast-path vs split-scale exponent bounds:
/// - Fast `exp2TableFast`: `|p| < 1021.0` (`0x408F_E800_0000_0000`), where `2^k` fits directly
///   into a single normal `binary64` exponent.
/// - Cold `exp2SplitScale`: splits `2^k = 2^k1 * 2^k2` across `[-1080.0, 1030.0]`.
@usableFromInline
enum PowConstants {
    /// Bit pattern of `1021.0` (`0x408F_E800_0000_0000`) — fast-path `|pHi|` threshold.
    @inlinable @inline(__always) static var exp2FastBoundBits: UInt64 { 0x408F_E800_0000_0000 }
    /// Half-bucket rounding bias (`1 << 43 = 0x0000_0800_0000_0000`) for 256-entry `log2` LUT.
    @inlinable @inline(__always) static var log2HalfBucketBias: UInt64 { 0x0000_0800_0000_0000 }
    /// Right-shift (`44 = 52 - 8`) extracting the 8-bit `log2` table index.
    @inlinable @inline(__always) static var log2IndexShift: UInt64 { 44 }
    /// 8-bit table index mask (`255`) for the 256-entry `log2` LUT.
    @inlinable @inline(__always) static var log2IndexMask: UInt64 { 255 }
    /// Uniform `exp2` LUT grid scale (`128.0` slices per integer).
    @inlinable @inline(__always) static var exp2GridScale: Double { 128.0 }
    /// Uniform `exp2` LUT grid spacing (`1.0 / 128.0`).
    @inlinable @inline(__always) static var exp2GridStep: Double { 1.0 / 128.0 }
    /// 7-bit table index mask (`127`) for the 128-entry `exp2` LUT (`j = n & 127`).
    @inlinable @inline(__always) static var exp2IndexMask: UInt64 { 127 }
    /// Bit width (`7`) of the `exp2` LUT index (`k = n >> 7`).
    @inlinable @inline(__always) static var exp2IndexBits: Int64 { 7 }
    /// Exponent bit shift (`45 = 52 - 7`) packing `k` from `n` directly into `binary64` bits.
    @inlinable @inline(__always) static var exp2FastExpShift: UInt64 { 45 }
    /// Overflow clamp (`1030.0`) above `log2(DBL_MAX)` in `exp2SplitScale`.
    @inlinable @inline(__always) static var exp2OverflowLimit: Double { 1030.0 }
    /// Underflow clamp (`-1080.0`) below `log2(2^-1074)` in `exp2SplitScale`.
    @inlinable @inline(__always) static var exp2UnderflowLimit: Double { -1080.0 }
}

extension SIMDMath {
    // MARK: - Public Power API

    /// Evaluates IEEE-754 `pow(x, y)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func pow(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        powSIMD2(x, y, tables: powerTables)
    }

    /// Evaluates IEEE-754 `pow(x, y)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func pow(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> {
        let tables = powerTables
        return SIMD4<Double>(
            lowHalf: powSIMD2(x.lowHalf, y.lowHalf, tables: tables),
            highHalf: powSIMD2(x.highHalf, y.highHalf, tables: tables)
        )
    }

    /// Evaluates IEEE-754 `pow(x, y)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func pow(_ x: SIMD8<Double>, _ y: SIMD8<Double>) -> SIMD8<Double> {
        let tables = powerTables
        return SIMD8<Double>(
            lowHalf: SIMD4<Double>(
                lowHalf: powSIMD2(x.lowHalf.lowHalf, y.lowHalf.lowHalf, tables: tables),
                highHalf: powSIMD2(x.lowHalf.highHalf, y.lowHalf.highHalf, tables: tables)
            ),
            highHalf: SIMD4<Double>(
                lowHalf: powSIMD2(x.highHalf.lowHalf, y.highHalf.lowHalf, tables: tables),
                highHalf: powSIMD2(x.highHalf.highHalf, y.highHalf.highHalf, tables: tables)
            )
        )
    }

    @inlinable
    @inline(__always)
    static func powSIMD2(
        _ x: SIMD2<Double>,
        _ y: SIMD2<Double>,
        tables: PowTablePointers
    ) -> SIMD2<Double> {
        let uX = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(
            any(
                (uX &- SIMD2<UInt64>(repeating: IEEE754.minNormalBits))
                    .>= SIMD2<UInt64>(repeating: IEEE754.normalRangeSpan)
            )
        ) {
            return powCold(x, y)
        }
        let (log2Hi, log2Lo) = log2HiLoTable(bits: uX, logTable: tables.log)
        let pHi = y * log2Hi
        let absP = unsafeBitCast(pHi, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: IEEE754.absMask)
        if _slowPath(any(absP .>= SIMD2<UInt64>(repeating: PowConstants.exp2FastBoundBits))) {
            let absYBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: IEEE754.absMask)
            if _slowPath(any(absYBits .>= SIMD2<UInt64>(repeating: IEEE754.infBits))) {
                return powCold(x, y)
            }
            let pLo = (-pHi).addingProduct(y, log2Hi).addingProduct(y, log2Lo)
            return exp2SplitScaleOutOfLine(hi: pHi, lo: pLo)
        }
        let pLo = (-pHi).addingProduct(y, log2Hi).addingProduct(y, log2Lo)
        return exp2TableFast(hi: pHi, lo: pLo, expTable: tables.exp)
    }

    // MARK: - 256-Entry 16-Byte Table Double-Double Log2 (>= 72-bit precision, zero fdiv)

    @inlinable
    @inline(__always)
    static func log2HiLoTable(
        bits uX: SIMD2<UInt64>,
        expAdjust: SIMD2<Double> = .zero,
        logTable: UnsafePointer<PowLog>
    ) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let uRound = uX &+ PowConstants.log2HalfBucketBias
        let roundExp = uRound & IEEE754.infBits
        let expInt =
            SIMD2<Double>(
                unsafeBitCast(uRound &>> UInt64(IEEE754.mantissaBits), to: SIMD2<Int64>.self)
                    &- Int64(IEEE754.exponentBias)
            ) + expAdjust
        let m = unsafeBitCast((uX &- roundExp) &+ IEEE754.oneBits, to: SIMD2<Double>.self)
        let idx = (uRound &>> PowConstants.log2IndexShift) & PowConstants.log2IndexMask
        let e0 = logTable[Int(truncatingIfNeeded: idx[0])]
        let e1 = logTable[Int(truncatingIfNeeded: idx[1])]
        return log2HiLoCore(
            m: m, expInt: expInt,
            invC: SIMD2(e0.invC, e1.invC),
            lcHi: SIMD2(e0.log2Hi, e1.log2Hi)
        )
    }

    @inlinable
    @inline(__always)
    static func log2HiLoCore(
        m: SIMD2<Double>,
        expInt: SIMD2<Double>,
        invC: SIMD2<Double>,
        lcHi: SIMD2<Double>
    ) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let p = m * invC
        let rawUHi = p - 1.0
        let rawULo = (-p).addingProduct(m, invC)
        let u = rawUHi + rawULo
        let uLo = rawULo - (u - rawUHi)

        let eHi = expInt + lcHi
        let eLo = lcHi - (eHi - expInt)

        let u2 = u * u
        let p23 = SIMD2<Double>(repeating: PowLog2Poly.c2)
            .addingProduct(u, SIMD2<Double>(repeating: PowLog2Poly.c3))
        let p45 = SIMD2<Double>(repeating: PowLog2Poly.c4)
            .addingProduct(u, SIMD2<Double>(repeating: PowLog2Poly.c5))
        let p67 = SIMD2<Double>(repeating: PowLog2Poly.c6)
            .addingProduct(u, SIMD2<Double>(repeating: PowLog2Poly.c7))
        let poly = p23.addingProduct(u2, p45.addingProduct(u2, p67))

        let c1Hi = SIMD2<Double>(repeating: MathConstants.log2EHi)
        let c1Lo = SIMD2<Double>(repeating: MathConstants.log2ELo)
        let sHi = eHi.addingProduct(c1Hi, u)
        let sLo =
            (-(sHi - eHi))
            .addingProduct(c1Hi, u)
            .addingProduct(c1Hi, uLo)
            .addingProduct(u, c1Lo)
            .addingProduct(u2, poly)
            + eLo
        let hi = sHi + sLo
        return (hi, (sHi - hi) + sLo)
    }

    // MARK: - 128-Entry Table Exp2 Fast Path (Magic Rounding + Exponent-Bit Scaling)

    @inlinable
    @inline(__always)
    static func exp2TableFast(
        hi: SIMD2<Double>,
        lo: SIMD2<Double>,
        expTable: UnsafePointer<Double>
    ) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let shifted = magic.addingProduct(hi, SIMD2<Double>(repeating: PowConstants.exp2GridScale))
        let n = shifted - magic
        let f = hi.addingProduct(-n, SIMD2<Double>(repeating: PowConstants.exp2GridStep)) + lo
        let poly = exp2PolyMinusOne(f)
        let bits = unsafeBitCast(shifted, to: SIMD2<UInt64>.self)
        let j = bits & PowConstants.exp2IndexMask
        let s = SIMD2(expTable[Int(truncatingIfNeeded: j[0])], expTable[Int(truncatingIfNeeded: j[1])])
        let base = s.addingProduct(s, poly)
        let kShift = (bits &<< PowConstants.exp2FastExpShift) & IEEE754.expSignMask
        return unsafeBitCast(unsafeBitCast(base, to: SIMD2<UInt64>.self) &+ kShift, to: SIMD2<Double>.self)
    }

    @usableFromInline
    @inline(never)
    static func powCold(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let xAbsBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let yAbsBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let absX = unsafeBitCast(xAbsBits, to: SIMD2<Double>.self)
        let absY = unsafeBitCast(yAbsBits, to: SIMD2<Double>.self)
        let isInfY = yAbsBits .== SIMD2<UInt64>(repeating: IEEE754.infBits)
        let isNegX = (unsafeBitCast(x, to: SIMD2<UInt64>.self) &>> UInt64(IEEE754.signBitShift)) .!= .zero

        let isIntY = (.!isInfY) .& (y .== y.rounded(.towardZero))
        let halfY = y * 0.5
        let isOddIntY =
            isIntY .& (absY .< SIMD2<Double>(repeating: IEEE754.twoPow53))
            .& (halfY .!= halfY.rounded(.towardZero))

        let mag = powPositiveMagnitude(absX: absX, y: y)
        var result = flipSignBit(mag, where: isNegX .& isOddIntY)
        result = result.replacing(with: SIMD2<Double>(repeating: .nan), where: isNegX .& (.!isIntY))

        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)
        let oneBits = SIMD2<UInt64>(repeating: IEEE754.oneBits)
        let hasSpecial =
            ((xAbsBits &- oneU) .>= nonZeroFiniteLimit)
            .| ((yAbsBits &- oneU) .>= nonZeroFiniteLimit)
            .| (xAbsBits .== oneBits)
        if _slowPath(any(hasSpecial)) {
            let isNaN = (x .!= x) .| (y .!= y)
            let isZeroY = y .== .zero
            let isOneX = x .== SIMD2<Double>(repeating: 1.0)
            let isNegOneX = x .== SIMD2<Double>(repeating: -1.0)
            let isZeroX = x .== .zero
            let isInfX = absX .== SIMD2<Double>(repeating: .infinity)
            let infYPos = SIMD2<Double>(repeating: .infinity)
            let zeroPos = SIMD2<Double>.zero
            let gtOne = absX .> SIMD2<Double>(repeating: 1.0)
            let yPos = y .> .zero

            let yPosInfRes = zeroPos.replacing(with: infYPos, where: gtOne)
            let yNegInfRes = infYPos.replacing(with: zeroPos, where: gtOne)
            result = result.replacing(with: yPosInfRes, where: isInfY .& yPos)
            result = result.replacing(with: yNegInfRes, where: isInfY .& (.!yPos))
            result = result.replacing(with: SIMD2<Double>(repeating: 1.0), where: isNegOneX .& isInfY)

            let zeroXRes = flipSignBit(zeroPos.replacing(with: infYPos, where: .!yPos), where: isNegX .& isOddIntY)
            result = result.replacing(with: zeroXRes, where: isZeroX .& (.!isInfY))

            let infXRes = flipSignBit(zeroPos.replacing(with: infYPos, where: yPos), where: isNegX .& isOddIntY)
            result = result.replacing(with: infXRes, where: isInfX .& (.!isInfY))

            let infBits = SIMD2<UInt64>(repeating: IEEE754.infBits)
            let qNaNBit = SIMD2<UInt64>(repeating: IEEE754.qNaNBit)
            let isSignalingNaN =
                ((xAbsBits .> infBits) .& ((xAbsBits & qNaNBit) .== .zero))
                .| ((yAbsBits .> infBits) .& ((yAbsBits & qNaNBit) .== .zero))

            result = result.replacing(with: x + y, where: isNaN)
            result = result.replacing(with: SIMD2<Double>(repeating: 1.0), where: isOneX .| isZeroY)
            result = result.replacing(with: x + y, where: isSignalingNaN)
        }
        return result
    }

    @usableFromInline
    @inline(never)
    static func exp2SplitScaleOutOfLine(hi: SIMD2<Double>, lo: SIMD2<Double>) -> SIMD2<Double> {
        exp2SplitScale(hi: hi, lo: lo)
    }

    // MARK: - Vectorized Subnormal Log2 + Split-Scale Exp2 Helpers

    @inline(__always)
    private static func powPositiveMagnitude(absX: SIMD2<Double>, y: SIMD2<Double>) -> SIMD2<Double> {
        let u = unsafeBitCast(absX, to: SIMD2<UInt64>.self)
        let uMinus1 = u &- SIMD2<UInt64>(repeating: 1)
        let isSubnormal = uMinus1 .< SIMD2<UInt64>(repeating: IEEE754.mantissaMask)
        let isFinitePos = uMinus1 .< SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)
        let scaled = absX.replacing(with: absX * SIMD2<Double>(repeating: IEEE754.subnormalScale), where: isSubnormal)
        let safeX = scaled.replacing(with: 1.0, where: .!isFinitePos)
        let adj = SIMD2<Double>.zero.replacing(with: -Double(IEEE754.subnormalExpAdjust), where: isSubnormal)

        let (log2Hi, log2Lo) = log2HiLoTable(
            bits: unsafeBitCast(safeX, to: SIMD2<UInt64>.self),
            expAdjust: adj,
            logTable: powerTables.log
        )
        let safeY = y.replacing(with: 0.0, where: (abs(y) .== SIMD2<Double>(repeating: .infinity)) .| (y .!= y))
        let pHi = safeY * log2Hi
        let pLo = (-pHi).addingProduct(safeY, log2Hi).addingProduct(safeY, log2Lo)
        return exp2SplitScale(hi: pHi, lo: pLo)
    }

    @inline(__always)
    private static func exp2SplitScale(hi: SIMD2<Double>, lo: SIMD2<Double>) -> SIMD2<Double> {
        let isNaN = hi .!= hi
        let isOverflow = hi .> SIMD2<Double>(repeating: PowConstants.exp2OverflowLimit)
        let isUnderflow = hi .< SIMD2<Double>(repeating: PowConstants.exp2UnderflowLimit)
        let isSpecial = isNaN .| isOverflow .| isUnderflow

        let safeHi = hi.replacing(with: 0.0, where: isSpecial)
        let safeLo = lo.replacing(with: 0.0, where: isSpecial)
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let shifted = magic.addingProduct(safeHi, SIMD2<Double>(repeating: PowConstants.exp2GridScale))
        let n = shifted - magic
        let f = safeHi.addingProduct(-n, SIMD2<Double>(repeating: PowConstants.exp2GridStep)) + safeLo
        let poly = exp2PolyMinusOne(f)
        let nInt = unsafeBitCast(shifted, to: SIMD2<Int64>.self) &- IEEE754.magicRoundBits
        let j = nInt & Int64(PowConstants.exp2IndexMask)
        let k = nInt &>> PowConstants.exp2IndexBits
        let k1 = k &>> 1
        let k2 = k &- k1
        let s = SIMD2(powerTables.exp[Int(truncatingIfNeeded: j[0])], powerTables.exp[Int(truncatingIfNeeded: j[1])])
        let mantissaShift = Int64(IEEE754.mantissaBits)
        let biasBits = Int64(IEEE754.exponentBias << IEEE754.mantissaBits)
        let scale1 = unsafeBitCast((k1 &<< mantissaShift) &+ biasBits, to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((k2 &<< mantissaShift) &+ biasBits, to: SIMD2<Double>.self)

        var result = (s.addingProduct(s, poly) * scale1) * scale2
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: hi + hi, where: isNaN)
        return result
    }

    /// Evaluates `2^f - 1` on `[-1/256, 1/256]` via degree-5 Estrin (`< 0.005 ULP`).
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

    @inline(__always)
    private static func flipSignBit(_ v: SIMD2<Double>, where mask: SIMDMask<SIMD2<Int64>>) -> SIMD2<Double> {
        let flipped = unsafeBitCast(
            unsafeBitCast(v, to: SIMD2<UInt64>.self) ^ IEEE754.signMask, to: SIMD2<Double>.self)
        return v.replacing(with: flipped, where: mask)
    }
}
