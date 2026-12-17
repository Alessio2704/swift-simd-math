// MARK: - SIMD Power Math (256-Entry 16-Byte Log2 + 128-Entry Exp2, <= 2 ULP, Pure Swift IEEE-754)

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
                (uX &- SIMD2<UInt64>(repeating: 0x0010_0000_0000_0000))
                    .>= SIMD2<UInt64>(repeating: 0x7FE0_0000_0000_0000)
            )
        ) {
            return powCold(x, y)
        }
        let (log2Hi, log2Lo) = log2HiLoTable(bits: uX, logTable: tables.log)
        let pHi = y * log2Hi
        let absP = unsafeBitCast(pHi, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        if _slowPath(any(absP .>= SIMD2<UInt64>(repeating: 0x408F_E800_0000_0000))) {
            let absYBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
            if _slowPath(any(absYBits .>= SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000))) {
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
        let uRound = uX &+ 0x0000_0800_0000_0000
        let roundExp = uRound & 0x7FF0_0000_0000_0000
        let expInt = SIMD2<Double>(unsafeBitCast(uRound &>> 52, to: SIMD2<Int64>.self) &- 1023) + expAdjust
        let m = unsafeBitCast((uX &- roundExp) &+ 0x3FF0_0000_0000_0000, to: SIMD2<Double>.self)
        let idx = (uRound &>> 44) & 255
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
        let p23 = SIMD2<Double>(repeating: -0x1.71547652b82fep-1)
            .addingProduct(u, SIMD2<Double>(repeating: 0x1.ec709dc3a03fdp-2))
        let p45 = SIMD2<Double>(repeating: -0x1.71547652b82fep-2)
            .addingProduct(u, SIMD2<Double>(repeating: 0x1.2776c50ef9bfep-2))
        let p67 = SIMD2<Double>(repeating: -0x1.ec709dc3a03fdp-3)
            .addingProduct(u, SIMD2<Double>(repeating: 0x1.a61762a7aded9p-3))
        let poly = p23.addingProduct(u2, p45.addingProduct(u2, p67))

        let c1Hi = SIMD2<Double>(repeating: 0x1.71547652b82fep+0)
        let c1Lo = SIMD2<Double>(repeating: 0x1.777d0ffda0d24p-56)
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
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let shifted = magic.addingProduct(hi, SIMD2<Double>(repeating: 128.0))
        let n = shifted - magic
        let f = hi.addingProduct(-n, SIMD2<Double>(repeating: 1.0 / 128.0)) + lo
        let poly = exp2PolyMinusOne(f)
        let bits = unsafeBitCast(shifted, to: SIMD2<UInt64>.self)
        let j = bits & 127
        let s = SIMD2(expTable[Int(truncatingIfNeeded: j[0])], expTable[Int(truncatingIfNeeded: j[1])])
        let base = s.addingProduct(s, poly)
        let kShift = (bits &<< 45) & 0xFFF0_0000_0000_0000
        return unsafeBitCast(unsafeBitCast(base, to: SIMD2<UInt64>.self) &+ kShift, to: SIMD2<Double>.self)
    }

    @usableFromInline
    @inline(never)
    static func powCold(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let xAbsBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let yAbsBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let absX = unsafeBitCast(xAbsBits, to: SIMD2<Double>.self)
        let absY = unsafeBitCast(yAbsBits, to: SIMD2<Double>.self)
        let isInfY = yAbsBits .== SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000)
        let isNegX = (unsafeBitCast(x, to: SIMD2<UInt64>.self) &>> 63) .!= .zero

        let isIntY = (.!isInfY) .& (y .== y.rounded(.towardZero))
        let halfY = y * 0.5
        let isOddIntY =
            isIntY .& (absY .< SIMD2<Double>(repeating: 9_007_199_254_740_992.0))
            .& (halfY .!= halfY.rounded(.towardZero))

        let mag = powPositiveMagnitude(absX: absX, y: y)
        var result = flipSignBit(mag, where: isNegX .& isOddIntY)
        result = result.replacing(with: SIMD2<Double>(repeating: .nan), where: isNegX .& (.!isIntY))

        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: 0x7FEF_FFFF_FFFF_FFFF)
        let oneBits = SIMD2<UInt64>(repeating: 0x3FF0_0000_0000_0000)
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

            let infBits = SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000)
            let qNaNBit = SIMD2<UInt64>(repeating: 0x0008_0000_0000_0000)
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
        let isSubnormal = uMinus1 .< SIMD2<UInt64>(repeating: 0x000F_FFFF_FFFF_FFFF)
        let isFinitePos = uMinus1 .< SIMD2<UInt64>(repeating: 0x7FEF_FFFF_FFFF_FFFF)
        let scaled = absX.replacing(with: absX * SIMD2<Double>(repeating: 0x1.0p54), where: isSubnormal)
        let safeX = scaled.replacing(with: 1.0, where: .!isFinitePos)
        let adj = SIMD2<Double>.zero.replacing(with: -54.0, where: isSubnormal)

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
        let isOverflow = hi .> SIMD2<Double>(repeating: 1030.0)
        let isUnderflow = hi .< SIMD2<Double>(repeating: -1080.0)
        let isSpecial = isNaN .| isOverflow .| isUnderflow

        let safeHi = hi.replacing(with: 0.0, where: isSpecial)
        let safeLo = lo.replacing(with: 0.0, where: isSpecial)
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let shifted = magic.addingProduct(safeHi, SIMD2<Double>(repeating: 128.0))
        let n = shifted - magic
        let f = safeHi.addingProduct(-n, SIMD2<Double>(repeating: 1.0 / 128.0)) + safeLo
        let poly = exp2PolyMinusOne(f)
        let nInt = unsafeBitCast(shifted, to: SIMD2<Int64>.self) &- 0x4338_0000_0000_0000
        let j = nInt & 127
        let k = nInt &>> 7
        let k1 = k &>> 1
        let k2 = k &- k1
        let s = SIMD2(powerTables.exp[Int(truncatingIfNeeded: j[0])], powerTables.exp[Int(truncatingIfNeeded: j[1])])
        let scale1 = unsafeBitCast((k1 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((k2 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)

        var result = (s.addingProduct(s, poly) * scale1) * scale2
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: hi + hi, where: isNaN)
        return result
    }

    @inline(__always)
    private static func flipSignBit(_ v: SIMD2<Double>, where mask: SIMDMask<SIMD2<Int64>>) -> SIMD2<Double> {
        let flipped = unsafeBitCast(
            unsafeBitCast(v, to: SIMD2<UInt64>.self) ^ 0x8000_0000_0000_0000, to: SIMD2<Double>.self)
        return v.replacing(with: flipped, where: mask)
    }
}
