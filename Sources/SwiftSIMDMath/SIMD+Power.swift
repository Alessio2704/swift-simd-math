// MARK: - SIMD Power Math (256-Entry 16-Byte Log2 + 128-Entry Exp2, <= 2 ULP, Pure Swift IEEE-754)

@usableFromInline
struct PowLog: Sendable {
    @usableFromInline
    let invC: Double
    @usableFromInline
    let log2Hi: Double

    @inline(__always)
    init(_ invC: Double, _ log2Hi: Double) {
        self.invC = invC
        self.log2Hi = log2Hi
    }
}

extension SIMDMath {
    // MARK: - Public Power API

    /// Evaluates IEEE-754 `pow(x, y)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func pow(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let uX = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        if _slowPath(any((uX &- 0x0010_0000_0000_0000) .>= 0x7FE0_0000_0000_0000)) {
            return powCold(x, y)
        }
        let (log2Hi, log2Lo) = log2HiLoTable(bits: uX)
        let pHi = y * log2Hi
        let absP = unsafeBitCast(pHi, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absP .>= 0x408F_E800_0000_0000)) {
            return powCold(x, y)
        }
        let pLo = (-pHi).addingProduct(y, log2Hi).addingProduct(y, log2Lo)
        return exp2TableFast(hi: pHi, lo: pLo)
    }

    /// Evaluates IEEE-754 `pow(x, y)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func pow(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> {
        let uX = unsafeBitCast(x, to: SIMD4<UInt64>.self)
        if _slowPath(any((uX &- 0x0010_0000_0000_0000) .>= 0x7FE0_0000_0000_0000)) {
            return powCold(x, y)
        }
        let (log2Hi, log2Lo) = log2HiLoTable(bits: uX)
        let pHi = y * log2Hi
        let absP = unsafeBitCast(pHi, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absP .>= 0x408F_E800_0000_0000)) {
            return powCold(x, y)
        }
        let pLo = (-pHi).addingProduct(y, log2Hi).addingProduct(y, log2Lo)
        return exp2TableFast(hi: pHi, lo: pLo)
    }

    /// Evaluates IEEE-754 `pow(x, y)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func pow(_ x: SIMD8<Double>, _ y: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: pow(x.lowHalf, y.lowHalf), highHalf: pow(x.highHalf, y.highHalf))
    }

    // MARK: - 256-Entry 16-Byte Table Double-Double Log2 (>= 72-bit precision, zero fdiv)

    @inlinable
    @inline(__always)
    static func log2HiLoTable(
        bits uX: SIMD2<UInt64>,
        expAdjust: SIMD2<Double> = .zero
    ) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let uRound = uX &+ 0x0000_0800_0000_0000
        let roundExp = uRound & 0x7FF0_0000_0000_0000
        let expInt = SIMD2<Double>(unsafeBitCast(uRound &>> 52, to: SIMD2<Int64>.self) &- 1023) + expAdjust
        let m = unsafeBitCast((uX &- roundExp) &+ 0x3FF0_0000_0000_0000, to: SIMD2<Double>.self)
        let idx = (uRound &>> 44) & 255
        let e0 = powerLogTable[Int(idx[0])]
        let e1 = powerLogTable[Int(idx[1])]
        return log2HiLoCore(
            m: m, expInt: expInt,
            invC: SIMD2(e0.invC, e1.invC),
            lcHi: SIMD2(e0.log2Hi, e1.log2Hi)
        )
    }

    @inlinable
    @inline(__always)
    static func log2HiLoTable(
        bits uX: SIMD4<UInt64>,
        expAdjust: SIMD4<Double> = .zero
    ) -> (hi: SIMD4<Double>, lo: SIMD4<Double>) {
        let uRound = uX &+ 0x0000_0800_0000_0000
        let roundExp = uRound & 0x7FF0_0000_0000_0000
        let expInt = SIMD4<Double>(unsafeBitCast(uRound &>> 52, to: SIMD4<Int64>.self) &- 1023) + expAdjust
        let m = unsafeBitCast((uX &- roundExp) &+ 0x3FF0_0000_0000_0000, to: SIMD4<Double>.self)
        let idx = (uRound &>> 44) & 255
        let e0 = powerLogTable[Int(idx[0])]
        let e1 = powerLogTable[Int(idx[1])]
        let e2 = powerLogTable[Int(idx[2])]
        let e3 = powerLogTable[Int(idx[3])]
        return log2HiLoCore(
            m: m, expInt: expInt,
            invC: SIMD4(e0.invC, e1.invC, e2.invC, e3.invC),
            lcHi: SIMD4(e0.log2Hi, e1.log2Hi, e2.log2Hi, e3.log2Hi)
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

    @inlinable
    @inline(__always)
    static func log2HiLoCore(
        m: SIMD4<Double>,
        expInt: SIMD4<Double>,
        invC: SIMD4<Double>,
        lcHi: SIMD4<Double>
    ) -> (hi: SIMD4<Double>, lo: SIMD4<Double>) {
        let p = m * invC
        let rawUHi = p - 1.0
        let rawULo = (-p).addingProduct(m, invC)
        let u = rawUHi + rawULo
        let uLo = rawULo - (u - rawUHi)

        let eHi = expInt + lcHi
        let eLo = lcHi - (eHi - expInt)

        let u2 = u * u
        let p23 = SIMD4<Double>(repeating: -0x1.71547652b82fep-1)
            .addingProduct(u, SIMD4<Double>(repeating: 0x1.ec709dc3a03fdp-2))
        let p45 = SIMD4<Double>(repeating: -0x1.71547652b82fep-2)
            .addingProduct(u, SIMD4<Double>(repeating: 0x1.2776c50ef9bfep-2))
        let p67 = SIMD4<Double>(repeating: -0x1.ec709dc3a03fdp-3)
            .addingProduct(u, SIMD4<Double>(repeating: 0x1.a61762a7aded9p-3))
        let poly = p23.addingProduct(u2, p45.addingProduct(u2, p67))

        let c1Hi = SIMD4<Double>(repeating: 0x1.71547652b82fep+0)
        let c1Lo = SIMD4<Double>(repeating: 0x1.777d0ffda0d24p-56)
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
    static func exp2TableFast(hi: SIMD2<Double>, lo: SIMD2<Double>) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let shifted = magic.addingProduct(hi, SIMD2<Double>(repeating: 128.0))
        let n = shifted - magic
        let f = hi.addingProduct(-n, SIMD2<Double>(repeating: 1.0 / 128.0)) + lo
        let poly = exp2PolyMinusOne(f)
        let bits = unsafeBitCast(shifted, to: SIMD2<UInt64>.self)
        let j = bits & 127
        let s = SIMD2(powerExpTable[Int(j[0])], powerExpTable[Int(j[1])])
        let base = s.addingProduct(s, poly)
        let kShift = (bits &<< 45) & 0xFFF0_0000_0000_0000
        return unsafeBitCast(unsafeBitCast(base, to: SIMD2<UInt64>.self) &+ kShift, to: SIMD2<Double>.self)
    }

    @inlinable
    @inline(__always)
    static func exp2TableFast(hi: SIMD4<Double>, lo: SIMD4<Double>) -> SIMD4<Double> {
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let shifted = magic.addingProduct(hi, SIMD4<Double>(repeating: 128.0))
        let n = shifted - magic
        let f = hi.addingProduct(-n, SIMD4<Double>(repeating: 1.0 / 128.0)) + lo
        let poly = exp2PolyMinusOne(f)
        let bits = unsafeBitCast(shifted, to: SIMD4<UInt64>.self)
        let j = bits & 127
        let s = SIMD4(
            powerExpTable[Int(j[0])], powerExpTable[Int(j[1])],
            powerExpTable[Int(j[2])], powerExpTable[Int(j[3])]
        )
        let base = s.addingProduct(s, poly)
        let kShift = (bits &<< 45) & 0xFFF0_0000_0000_0000
        return unsafeBitCast(unsafeBitCast(base, to: SIMD4<UInt64>.self) &+ kShift, to: SIMD4<Double>.self)
    }

    @usableFromInline
    @inline(never)
    static func powCold(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let absX = abs(x)
        let absY = abs(y)
        let isNaN = (x .!= x) .| (y .!= y)
        let isZeroY = y .== .zero
        let isOneX = x .== SIMD2<Double>(repeating: 1.0)
        let isNegOneX = x .== SIMD2<Double>(repeating: -1.0)
        let isZeroX = x .== .zero
        let isInfX = absX .== SIMD2<Double>(repeating: .infinity)
        let isInfY = absY .== SIMD2<Double>(repeating: .infinity)
        let isNegX = (unsafeBitCast(x, to: SIMD2<UInt64>.self) &>> 63) .!= 0

        let isIntY = (.!isInfY) .& (y .== y.rounded(.towardZero))
        let halfY = y * 0.5
        let isOddIntY =
            isIntY .& (absY .< SIMD2<Double>(repeating: 9_007_199_254_740_992.0))
            .& (halfY .!= halfY.rounded(.towardZero))

        let mag = powPositiveMagnitude(absX: absX, y: y)
        var result = flipSignBit(mag, where: isNegX .& isOddIntY)
        result = result.replacing(with: SIMD2<Double>(repeating: .nan), where: isNegX .& (.!isIntY))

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

        let xAbsBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let yAbsBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isSignalingNaN =
            ((xAbsBits .> 0x7FF0_0000_0000_0000) .& ((xAbsBits & 0x0008_0000_0000_0000) .== 0))
            .| ((yAbsBits .> 0x7FF0_0000_0000_0000) .& ((yAbsBits & 0x0008_0000_0000_0000) .== 0))

        result = result.replacing(with: x + y, where: isNaN)
        result = result.replacing(with: SIMD2<Double>(repeating: 1.0), where: isOneX .| isZeroY)
        result = result.replacing(with: x + y, where: isSignalingNaN)
        return result
    }

    @usableFromInline
    @inline(never)
    static func powCold(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> {
        let absX = abs(x)
        let absY = abs(y)
        let isNaN = (x .!= x) .| (y .!= y)
        let isZeroY = y .== .zero
        let isOneX = x .== SIMD4<Double>(repeating: 1.0)
        let isNegOneX = x .== SIMD4<Double>(repeating: -1.0)
        let isZeroX = x .== .zero
        let isInfX = absX .== SIMD4<Double>(repeating: .infinity)
        let isInfY = absY .== SIMD4<Double>(repeating: .infinity)
        let isNegX = (unsafeBitCast(x, to: SIMD4<UInt64>.self) &>> 63) .!= 0

        let isIntY = (.!isInfY) .& (y .== y.rounded(.towardZero))
        let halfY = y * 0.5
        let isOddIntY =
            isIntY .& (absY .< SIMD4<Double>(repeating: 9_007_199_254_740_992.0))
            .& (halfY .!= halfY.rounded(.towardZero))

        let mag = powPositiveMagnitude(absX: absX, y: y)
        var result = flipSignBit(mag, where: isNegX .& isOddIntY)
        result = result.replacing(with: SIMD4<Double>(repeating: .nan), where: isNegX .& (.!isIntY))

        let infYPos = SIMD4<Double>(repeating: .infinity)
        let zeroPos = SIMD4<Double>.zero
        let gtOne = absX .> SIMD4<Double>(repeating: 1.0)
        let yPos = y .> .zero

        let yPosInfRes = zeroPos.replacing(with: infYPos, where: gtOne)
        let yNegInfRes = infYPos.replacing(with: zeroPos, where: gtOne)
        result = result.replacing(with: yPosInfRes, where: isInfY .& yPos)
        result = result.replacing(with: yNegInfRes, where: isInfY .& (.!yPos))
        result = result.replacing(with: SIMD4<Double>(repeating: 1.0), where: isNegOneX .& isInfY)

        let zeroXRes = flipSignBit(zeroPos.replacing(with: infYPos, where: .!yPos), where: isNegX .& isOddIntY)
        result = result.replacing(with: zeroXRes, where: isZeroX .& (.!isInfY))

        let infXRes = flipSignBit(zeroPos.replacing(with: infYPos, where: yPos), where: isNegX .& isOddIntY)
        result = result.replacing(with: infXRes, where: isInfX .& (.!isInfY))

        let xAbsBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let yAbsBits = unsafeBitCast(y, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isSignalingNaN =
            ((xAbsBits .> 0x7FF0_0000_0000_0000) .& ((xAbsBits & 0x0008_0000_0000_0000) .== 0))
            .| ((yAbsBits .> 0x7FF0_0000_0000_0000) .& ((yAbsBits & 0x0008_0000_0000_0000) .== 0))

        result = result.replacing(with: x + y, where: isNaN)
        result = result.replacing(with: SIMD4<Double>(repeating: 1.0), where: isOneX .| isZeroY)
        result = result.replacing(with: x + y, where: isSignalingNaN)
        return result
    }

    // MARK: - Vectorized Subnormal Log2 + Split-Scale Exp2 Helpers

    @inline(__always)
    private static func powPositiveMagnitude(absX: SIMD2<Double>, y: SIMD2<Double>) -> SIMD2<Double> {
        let u = unsafeBitCast(absX, to: SIMD2<UInt64>.self)
        let isSubnormal = (u .> 0) .& (u .< 0x0010_0000_0000_0000)
        let isFinitePos = (u .> 0) .& (u .< 0x7FF0_0000_0000_0000)
        let scaled = absX.replacing(with: absX * SIMD2<Double>(repeating: 0x1.0p54), where: isSubnormal)
        let safeX = scaled.replacing(with: 1.0, where: .!isFinitePos)
        let adj = SIMD2<Double>.zero.replacing(with: -54.0, where: isSubnormal)

        let (log2Hi, log2Lo) = log2HiLoTable(bits: unsafeBitCast(safeX, to: SIMD2<UInt64>.self), expAdjust: adj)
        let safeY = y.replacing(with: 0.0, where: (abs(y) .== SIMD2<Double>(repeating: .infinity)) .| (y .!= y))
        let pHi = safeY * log2Hi
        let pLo = (-pHi).addingProduct(safeY, log2Hi).addingProduct(safeY, log2Lo)
        return exp2SplitScale(hi: pHi, lo: pLo)
    }

    @inline(__always)
    private static func powPositiveMagnitude(absX: SIMD4<Double>, y: SIMD4<Double>) -> SIMD4<Double> {
        let u = unsafeBitCast(absX, to: SIMD4<UInt64>.self)
        let isSubnormal = (u .> 0) .& (u .< 0x0010_0000_0000_0000)
        let isFinitePos = (u .> 0) .& (u .< 0x7FF0_0000_0000_0000)
        let scaled = absX.replacing(with: absX * SIMD4<Double>(repeating: 0x1.0p54), where: isSubnormal)
        let safeX = scaled.replacing(with: 1.0, where: .!isFinitePos)
        let adj = SIMD4<Double>.zero.replacing(with: -54.0, where: isSubnormal)

        let (log2Hi, log2Lo) = log2HiLoTable(bits: unsafeBitCast(safeX, to: SIMD4<UInt64>.self), expAdjust: adj)
        let safeY = y.replacing(with: 0.0, where: (abs(y) .== SIMD4<Double>(repeating: .infinity)) .| (y .!= y))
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
        let n = (safeHi * 128.0).rounded(.toNearestOrAwayFromZero)
        let f = safeHi.addingProduct(-n, SIMD2<Double>(repeating: 1.0 / 128.0)) + safeLo
        let poly = exp2PolyMinusOne(f)
        let nInt =
            unsafeBitCast(n + SIMD2<Double>(repeating: 6_755_399_441_055_744.0), to: SIMD2<Int64>.self)
            &- 0x4338_0000_0000_0000
        let j = nInt & 127
        let k = nInt &>> 7
        let k1 = k &>> 1
        let k2 = k &- k1
        let s = SIMD2(powerExpTable[Int(j[0])], powerExpTable[Int(j[1])])
        let scale1 = unsafeBitCast((k1 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((k2 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)

        var result = (s.addingProduct(s, poly) * scale1) * scale2
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: hi + hi, where: isNaN)
        return result
    }

    @inline(__always)
    private static func exp2SplitScale(hi: SIMD4<Double>, lo: SIMD4<Double>) -> SIMD4<Double> {
        let isNaN = hi .!= hi
        let isOverflow = hi .> SIMD4<Double>(repeating: 1030.0)
        let isUnderflow = hi .< SIMD4<Double>(repeating: -1080.0)
        let isSpecial = isNaN .| isOverflow .| isUnderflow

        let safeHi = hi.replacing(with: 0.0, where: isSpecial)
        let safeLo = lo.replacing(with: 0.0, where: isSpecial)
        let n = (safeHi * 128.0).rounded(.toNearestOrAwayFromZero)
        let f = safeHi.addingProduct(-n, SIMD4<Double>(repeating: 1.0 / 128.0)) + safeLo
        let poly = exp2PolyMinusOne(f)
        let nInt =
            unsafeBitCast(n + SIMD4<Double>(repeating: 6_755_399_441_055_744.0), to: SIMD4<Int64>.self)
            &- 0x4338_0000_0000_0000
        let j = nInt & 127
        let k = nInt &>> 7
        let k1 = k &>> 1
        let k2 = k &- k1
        let s = SIMD4(
            powerExpTable[Int(j[0])], powerExpTable[Int(j[1])],
            powerExpTable[Int(j[2])], powerExpTable[Int(j[3])]
        )
        let scale1 = unsafeBitCast((k1 &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        let scale2 = unsafeBitCast((k2 &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)

        var result = (s.addingProduct(s, poly) * scale1) * scale2
        result = result.replacing(with: SIMD4<Double>(repeating: .infinity), where: isOverflow)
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

    @inline(__always)
    private static func flipSignBit(_ v: SIMD4<Double>, where mask: SIMDMask<SIMD4<Int64>>) -> SIMD4<Double> {
        let flipped = unsafeBitCast(
            unsafeBitCast(v, to: SIMD4<UInt64>.self) ^ 0x8000_0000_0000_0000, to: SIMD4<Double>.self)
        return v.replacing(with: flipped, where: mask)
    }

    /// 128-entry `2^(j / 128)` lookup table for `j in 0..<128` (`1 KB`, 8-byte stride).
    @usableFromInline
    static let powerExpTable: [Double] = [
        0x1.0000000000000p+0, 0x1.0163da9fb3335p+0, 0x1.02c9a3e778061p+0, 0x1.04315e86e7f85p+0,
        0x1.059b0d3158574p+0, 0x1.0706b29ddf6dep+0, 0x1.0874518759bc8p+0, 0x1.09e3ecac6f383p+0,
        0x1.0b5586cf9890fp+0, 0x1.0cc922b7247f7p+0, 0x1.0e3ec32d3d1a2p+0, 0x1.0fb66affed31bp+0,
        0x1.11301d0125b51p+0, 0x1.12abdc06c31ccp+0, 0x1.1429aaea92de0p+0, 0x1.15a98c8a58e51p+0,
        0x1.172b83c7d517bp+0, 0x1.18af9388c8deap+0, 0x1.1a35beb6fcb75p+0, 0x1.1bbe084045cd4p+0,
        0x1.1d4873168b9aap+0, 0x1.1ed5022fcd91dp+0, 0x1.2063b88628cd6p+0, 0x1.21f49917ddc96p+0,
        0x1.2387a6e756238p+0, 0x1.251ce4fb2a63fp+0, 0x1.26b4565e27cddp+0, 0x1.284dfe1f56381p+0,
        0x1.29e9df51fdee1p+0, 0x1.2b87fd0dad990p+0, 0x1.2d285a6e4030bp+0, 0x1.2ecafa93e2f56p+0,
        0x1.306fe0a31b715p+0, 0x1.32170fc4cd831p+0, 0x1.33c08b26416ffp+0, 0x1.356c55f929ff1p+0,
        0x1.371a7373aa9cbp+0, 0x1.38cae6d05d866p+0, 0x1.3a7db34e59ff7p+0, 0x1.3c32dc313a8e5p+0,
        0x1.3dea64c123422p+0, 0x1.3fa4504ac801cp+0, 0x1.4160a21f72e2ap+0, 0x1.431f5d950a897p+0,
        0x1.44e086061892dp+0, 0x1.46a41ed1d0057p+0, 0x1.486a2b5c13cd0p+0, 0x1.4a32af0d7d3dep+0,
        0x1.4bfdad5362a27p+0, 0x1.4dcb299fddd0dp+0, 0x1.4f9b2769d2ca7p+0, 0x1.516daa2cf6642p+0,
        0x1.5342b569d4f82p+0, 0x1.551a4ca5d920fp+0, 0x1.56f4736b527dap+0, 0x1.58d12d497c7fdp+0,
        0x1.5ab07dd485429p+0, 0x1.5c9268a5946b7p+0, 0x1.5e76f15ad2148p+0, 0x1.605e1b976dc09p+0,
        0x1.6247eb03a5585p+0, 0x1.6434634ccc320p+0, 0x1.6623882552225p+0, 0x1.68155d44ca973p+0,
        0x1.6a09e667f3bcdp+0, 0x1.6c012750bdabfp+0, 0x1.6dfb23c651a2fp+0, 0x1.6ff7df9519484p+0,
        0x1.71f75e8ec5f74p+0, 0x1.73f9a48a58174p+0, 0x1.75feb564267c9p+0, 0x1.780694fde5d3fp+0,
        0x1.7a11473eb0187p+0, 0x1.7c1ed0130c132p+0, 0x1.7e2f336cf4e62p+0, 0x1.80427543e1a12p+0,
        0x1.82589994cce13p+0, 0x1.8471a4623c7adp+0, 0x1.868d99b4492edp+0, 0x1.88ac7d98a6699p+0,
        0x1.8ace5422aa0dbp+0, 0x1.8cf3216b5448cp+0, 0x1.8f1ae99157736p+0, 0x1.9145b0b91ffc6p+0,
        0x1.93737b0cdc5e5p+0, 0x1.95a44cbc8520fp+0, 0x1.97d829fde4e50p+0, 0x1.9a0f170ca07bap+0,
        0x1.9c49182a3f090p+0, 0x1.9e86319e32323p+0, 0x1.a0c667b5de565p+0, 0x1.a309bec4a2d33p+0,
        0x1.a5503b23e255dp+0, 0x1.a799e1330b358p+0, 0x1.a9e6b5579fdbfp+0, 0x1.ac36bbfd3f37ap+0,
        0x1.ae89f995ad3adp+0, 0x1.b0e07298db666p+0, 0x1.b33a2b84f15fbp+0, 0x1.b59728de5593ap+0,
        0x1.b7f76f2fb5e47p+0, 0x1.ba5b030a1064ap+0, 0x1.bcc1e904bc1d2p+0, 0x1.bf2c25bd71e09p+0,
        0x1.c199bdd85529cp+0, 0x1.c40ab5fffd07ap+0, 0x1.c67f12e57d14bp+0, 0x1.c8f6d9406e7b5p+0,
        0x1.cb720dcef9069p+0, 0x1.cdf0b555dc3fap+0, 0x1.d072d4a07897cp+0, 0x1.d2f87080d89f2p+0,
        0x1.d5818dcfba487p+0, 0x1.d80e316c98398p+0, 0x1.da9e603db3285p+0, 0x1.dd321f301b460p+0,
        0x1.dfc97337b9b5fp+0, 0x1.e264614f5a129p+0, 0x1.e502ee78b3ff6p+0, 0x1.e7a51fbc74c83p+0,
        0x1.ea4afa2a490dap+0, 0x1.ecf482d8e67f1p+0, 0x1.efa1bee615a27p+0, 0x1.f252b376bba97p+0,
        0x1.f50765b6e4540p+0, 0x1.f7bfdad9cbe14p+0, 0x1.fa7c1819e90d8p+0, 0x1.fd3c22b8f71f1p+0
    ]

    /// Evaluates `2^f - 1` on `[-1/256, 1/256]` via degree-5 Estrin (`< 0.005 ULP`).
    @inlinable
    @inline(__always)
    static func exp2PolyMinusOne(_ f: SIMD2<Double>) -> SIMD2<Double> {
        let f2 = f * f
        let p01 = SIMD2<Double>(repeating: 0x1.62e42fefa39efp-1)
            .addingProduct(f, SIMD2<Double>(repeating: 0x1.ebfbdff82c58fp-3))
        let p23 = SIMD2<Double>(repeating: 0x1.c6b08d704a0c0p-5)
            .addingProduct(f, SIMD2<Double>(repeating: 0x1.3b2ab6fba4e77p-7))
        let high = p23.addingProduct(f2, SIMD2<Double>(repeating: 0x1.5d87fe78a6731p-10))
        return f * p01.addingProduct(f2, high)
    }

    /// Evaluates `2^f - 1` on `[-1/256, 1/256]` via degree-5 Estrin (`< 0.005 ULP`).
    @inlinable
    @inline(__always)
    static func exp2PolyMinusOne(_ f: SIMD4<Double>) -> SIMD4<Double> {
        let f2 = f * f
        let p01 = SIMD4<Double>(repeating: 0x1.62e42fefa39efp-1)
            .addingProduct(f, SIMD4<Double>(repeating: 0x1.ebfbdff82c58fp-3))
        let p23 = SIMD4<Double>(repeating: 0x1.c6b08d704a0c0p-5)
            .addingProduct(f, SIMD4<Double>(repeating: 0x1.3b2ab6fba4e77p-7))
        let high = p23.addingProduct(f2, SIMD4<Double>(repeating: 0x1.5d87fe78a6731p-10))
        return f * p01.addingProduct(f2, high)
    }

    /// 256-entry 16-byte table where each `invC` is chosen so `-log2(invC)` matches `log2Hi` to `>= 72` bits.
    @usableFromInline
    static let powerLogTable: [PowLog] = [
        PowLog(0x1.0000000000000p+0, 0x0.0p+0), PowLog(0x1.fe01fe0211d4fp-1, 0x1.709c46c94fae1p-8),
        PowLog(0x1.fc07f01fdaf95p-1, 0x1.6fe50b6550a9ep-7), PowLog(0x1.fa11caa03f8d9p-1, 0x1.13631174c4a01p-6),
        PowLog(0x1.f81f81f806c23p-1, 0x1.6e796860b5902p-6), PowLog(0x1.f6310aca25e44p-1, 0x1.c9363ba3dfd19p-6),
        PowLog(0x1.f44659e4b066ap-1, 0x1.11cd1d5011e6cp-5), PowLog(0x1.f25f64426c957p-1, 0x1.3ed30940f8cd9p-5),
        PowLog(0x1.f07c1f077d1dcp-1, 0x1.6bad375f56251p-5), PowLog(0x1.ee9c7f8414e27p-1, 0x1.985bfc3aedb7cp-5),
        PowLog(0x1.ecc07b308a09ap-1, 0x1.c4dfab869e90dp-5), PowLog(0x1.eae807abacc25p-1, 0x1.f1389831f4f04p-5),
        PowLog(0x1.e9131abf02f18p-1, 0x1.0eb389fa90e92p-4), PowLog(0x1.e741aa594dd7bp-1, 0x1.24b5b7e311345p-4),
        PowLog(0x1.e573ac8fb30e1p-1, 0x1.3aa2fdd799128p-4), PowLog(0x1.e3a9179d9d1bdp-1, 0x1.507b8361f239fp-4),
        PowLog(0x1.e1e1e1e22c698p-1, 0x1.663f6fa8ff3ddp-4), PowLog(0x1.e01e01e06ed74p-1, 0x1.7beee967a7423p-4),
        PowLog(0x1.de5d6e3fbae13p-1, 0x1.918a16e1f3bd3p-4), PowLog(0x1.dca01dca0381ap-1, 0x1.a7111df333e5ap-4),
        PowLog(0x1.dae6076ba892dp-1, 0x1.bc84240a0df2ap-4), PowLog(0x1.d92f22325f547p-1, 0x1.d1e34e2fe5966p-4),
        PowLog(0x1.d77b654c19548p-1, 0x1.e72ec1109b3b4p-4), PowLog(0x1.d5cac807f53d9p-1, 0x1.fc66a0e8ebbb5p-4),
        PowLog(0x1.d41d41d412575p-1, 0x1.08c588cdec84ap-3), PowLog(0x1.d272ca3f8b279p-1, 0x1.134e1b4a0331cp-3),
        PowLog(0x1.d0cb58f611b96p-1, 0x1.1dcd197abe735p-3), PowLog(0x1.cf26e5c415cc5p-1, 0x1.284294b1d413bp-3),
        PowLog(0x1.cd85688ffa1bbp-1, 0x1.32ae9e2921ee4p-3), PowLog(0x1.cbe6d9600a0e7p-1, 0x1.3d1146da20b50p-3),
        PowLog(0x1.ca4b305646e3bp-1, 0x1.476a9f9603038p-3), PowLog(0x1.c8b265afbb70ap-1, 0x1.51bab90793ad3p-3),
        PowLog(0x1.c71c71c70f96ep-1, 0x1.5c01a3a010dd7p-3), PowLog(0x1.c5894d115d9a3p-1, 0x1.663f6fa914a30p-3),
        PowLog(0x1.c3f8f01c8aeb3p-1, 0x1.70742d4d0382ep-3), PowLog(0x1.c26b53930408fp-1, 0x1.7a9fec7c5b212p-3),
        PowLog(0x1.c0e070384e062p-1, 0x1.84c2bd01a751dp-3), PowLog(0x1.bf583ee8d5631p-1, 0x1.8edcae8085d23p-3),
        PowLog(0x1.bdd2b899a4298p-1, 0x1.98edd0755220ap-3), PowLog(0x1.bc4fd6586677ap-1, 0x1.a2f63232cf490p-3),
        PowLog(0x1.bacf914c938f9p-1, 0x1.acf5e2d82edb6p-3), PowLog(0x1.b951e2b121f72p-1, 0x1.b6ecf178d9b11p-3),
        PowLog(0x1.b7d6c3dd02248p-1, 0x1.c0db6ce1ceed1p-3), PowLog(0x1.b65e2e3c5e8aap-1, 0x1.cac163c4803a4p-3),
        PowLog(0x1.b4e81b4eee825p-1, 0x1.d49ee4c045ccap-3), PowLog(0x1.b37484adb824ap-1, 0x1.de73fe399a72dp-3),
        PowLog(0x1.b2036406700b0p-1, 0x1.e840be773dca8p-3), PowLog(0x1.b094b31d97ecbp-1, 0x1.f2053391e19bap-3),
        PowLog(0x1.af286bcab473cp-1, 0x1.fbc16b8c0a909p-3), PowLog(0x1.adbe87f894155p-1, 0x1.02baba273e692p-2),
        PowLog(0x1.ac5701ac36cdbp-1, 0x1.0790adbb7211ap-2), PowLog(0x1.aaf1d2f80e4c5p-1, 0x1.0c629756c7c3cp-2),
        PowLog(0x1.a98ef6075875dp-1, 0x1.11307daac6018p-2), PowLog(0x1.a82e6512ec5bbp-1, 0x1.15fa676c26059p-2),
        PowLog(0x1.a6d01a6d8841ep-1, 0x1.1ac05b2748b62p-2), PowLog(0x1.a5741076dfa45p-1, 0x1.1f825f6c57ec5p-2),
        PowLog(0x1.a41a41a38a8c5p-1, 0x1.24407ab2d9cfdp-2), PowLog(0x1.a2c2a87cf285bp-1, 0x1.28fab358fb5ddp-2),
        PowLog(0x1.a16d3f98e0eb4p-1, 0x1.2db10fc07a7dbp-2), PowLog(0x1.a01a019f7b46ep-1, 0x1.32639638e6104p-2),
        PowLog(0x1.9ec8e95040b23p-1, 0x1.37124ced01c53p-2), PowLog(0x1.9d79f176af9a3p-1, 0x1.3bbd3a0a367eep-2),
        PowLog(0x1.9c2d14eda081cp-1, 0x1.406463b40ffd7p-2), PowLog(0x1.9ae24ea5ca5fbp-1, 0x1.4507cfec20c81p-2),
        PowLog(0x1.999999993f18bp-1, 0x1.49a784be1824ep-2), PowLog(0x1.9852f0d87afa6p-1, 0x1.4e43881028da7p-2),
        PowLog(0x1.970e4f81b87f4p-1, 0x1.52dbdfc16d644p-2), PowLog(0x1.95cbb0bd22f92p-1, 0x1.577091b7262fbp-2),
        PowLog(0x1.948b0fcd1ba26p-1, 0x1.5c01a3a0ec728p-2), PowLog(0x1.934c67f9fb4a9p-1, 0x1.608f1b418b05dp-2),
        PowLog(0x1.920fb49cee883p-1, 0x1.6518fe46ebd96p-2), PowLog(0x1.90d4f1200caa0p-1, 0x1.699f5248faf3dp-2),
        PowLog(0x1.8f9c18f984045p-1, 0x1.6e221cdab453cp-2), PowLog(0x1.8e6527af3cb61p-1, 0x1.72a1637c2319fp-2),
        PowLog(0x1.8d3018d33d3e4p-1, 0x1.771d2ba711aeap-2), PowLog(0x1.8bfce8061ec88p-1, 0x1.7b957ac55ab94p-2),
        PowLog(0x1.8acb90f767788p-1, 0x1.800a562eec362p-2), PowLog(0x1.899c0f5faa89fp-1, 0x1.847bc33f23301p-2),
        PowLog(0x1.886e5f0abc008p-1, 0x1.88e9c72e076e1p-2), PowLog(0x1.87427bcc92ca4p-1, 0x1.8d5467395496fp-2),
        PowLog(0x1.86186185c864dp-1, 0x1.91bba893205b6p-2), PowLog(0x1.84f00c27a4886p-1, 0x1.961f9051eab78p-2),
        PowLog(0x1.83c977ab4f26ep-1, 0x1.9a8023915c037p-2), PowLog(0x1.82a4a0188fa14p-1, 0x1.9edd67582f27cp-2),
        PowLog(0x1.8181818084f1fp-1, 0x1.a33760abbddf7p-2), PowLog(0x1.806018066eda1p-1, 0x1.a78e146dd7a78p-2),
        PowLog(0x1.7f405fcf875f7p-1, 0x1.abe1879a1f450p-2), PowLog(0x1.7e22551515d50p-1, 0x1.b031bf002f883p-2),
        PowLog(0x1.7d05f4170dc6ep-1, 0x1.b47ebf767aa84p-2), PowLog(0x1.7beb39224d528p-1, 0x1.b8c88dc1c31fbp-2),
        PowLog(0x1.7ad2208df7745p-1, 0x1.bd0f2e9ed40bcp-2), PowLog(0x1.79baa6ba727b6p-1, 0x1.c152a6c5fbb1ap-2),
        PowLog(0x1.78a4c81899624p-1, 0x1.c592face6e6ccp-2), PowLog(0x1.77908119b3f60p-1, 0x1.c9d02f6c86a77p-2),
        PowLog(0x1.767dce430f9edp-1, 0x1.ce0a49248e385p-2), PowLog(0x1.756cac20b4e3fp-1, 0x1.d2414c7e4fdc4p-2),
        PowLog(0x1.745d17469ccdep-1, 0x1.d6753e0007db6p-2), PowLog(0x1.734f0c53f86f6p-1, 0x1.daa622210209dp-2),
        PowLog(0x1.724287f3cfd55p-1, 0x1.ded3fd469a27fp-2), PowLog(0x1.713786da61cdap-1, 0x1.e2fed3ce2ec4ep-2),
        PowLog(0x1.702e05c0a9328p-1, 0x1.e726aa1eb10edp-2), PowLog(0x1.6f2601703cb52p-1, 0x1.eb4b8478b44e7p-2),
        PowLog(0x1.6e1f76b37c687p-1, 0x1.ef6d673570dc2p-2), PowLog(0x1.6d1a6267a15e3p-1, 0x1.f38c567dbea79p-2),
        PowLog(0x1.6c16c16c19bf9p-1, 0x1.f7a8568ca4484p-2), PowLog(0x1.6b1490ab2c593p-1, 0x1.fbc16b8c2a683p-2),
        PowLog(0x1.6a13cd14f4211p-1, 0x1.ffd799a951786p-2), PowLog(0x1.691473a872c24p-1, 0x1.01f572775c150p-1),
        PowLog(0x1.681681670945dp-1, 0x1.03fda8bba1e12p-1), PowLog(0x1.6719f3610c689p-1, 0x1.0604719d2afa3p-1),
        PowLog(0x1.661ec6a4ab0b7p-1, 0x1.0809cf28cbc11p-1), PowLog(0x1.6524f8542fdcap-1, 0x1.0a0dc34e8f52cp-1),
        PowLog(0x1.642c858fa7ae6p-1, 0x1.0c10500f8c286p-1), PowLog(0x1.63356b89950ffp-1, 0x1.0e117752f3363p-1),
        PowLog(0x1.623fa77043176p-1, 0x1.10113b14ded41p-1), PowLog(0x1.614b3683c8c6ap-1, 0x1.120f9d3875fd1p-1),
        PowLog(0x1.60581604e3580p-1, 0x1.140c9fab69a19p-1), PowLog(0x1.5f6643426af04p-1, 0x1.16084449b1f2bp-1),
        PowLog(0x1.5e75bb8c28631p-1, 0x1.18028cf8f2cb3p-1), PowLog(0x1.5d867c3df0d40p-1, 0x1.19fb7b910603ep-1),
        PowLog(0x1.5c9882b93331fp-1, 0x1.1bf311e95865bp-1), PowLog(0x1.5babcc63df126p-1, 0x1.1de951db20e9fp-1),
        PowLog(0x1.5ac056b17bcd0p-1, 0x1.1fde3d2ded2cep-1), PowLog(0x1.59d61f12140fcp-1, 0x1.21d1d5bbc4581p-1),
        PowLog(0x1.58ed230849818p-1, 0x1.23c41d42033d6p-1), PowLog(0x1.5805601554d6bp-1, 0x1.25b5158bd1355p-1),
        PowLog(0x1.571ed3c573858p-1, 0x1.27a4c057727bdp-1), PowLog(0x1.56397ba6e82dap-1, 0x1.29931f696e592p-1),
        PowLog(0x1.55555554a04ffp-1, 0x1.2b8034757f69dp-1), PowLog(0x1.54725e6b7289fp-1, 0x1.2d6c013598554p-1),
        PowLog(0x1.5390948eb7299p-1, 0x1.2f56875fdfc69p-1), PowLog(0x1.52aff56b5d48dp-1, 0x1.313fc89fd18bap-1),
        PowLog(0x1.51d07ead9729fp-1, 0x1.3327c6ac96e5ep-1), PowLog(0x1.50f22e10e0150p-1, 0x1.350e8325f47f6p-1),
        PowLog(0x1.50150150d7372p-1, 0x1.36f3ffb52e3d9p-1), PowLog(0x1.4f38f62e792f1p-1, 0x1.38d83e018b91cp-1),
        PowLog(0x1.4e5e0a72c17e6p-1, 0x1.3abb3faa698c2p-1), PowLog(0x1.4d843becf3ae6p-1, 0x1.3c9d064ad5875p-1),
        PowLog(0x1.4cab8872698d7p-1, 0x1.3e7d9379d69d4p-1), PowLog(0x1.4bd3eddaf9607p-1, 0x1.405ce8d24de44p-1),
        PowLog(0x1.4afd6a05e61dep-1, 0x1.423b07e7e739bp-1), PowLog(0x1.4a27fad6a987fp-1, 0x1.4417f24e1a819p-1),
        PowLog(0x1.49539e3b04decp-1, 0x1.45f3a98a7a844p-1), PowLog(0x1.488052212a8a3p-1, 0x1.47ce2f2a9138fp-1),
        PowLog(0x1.47ae147a7dd92p-1, 0x1.49a784bdb1dcap-1), PowLog(0x1.46dce343f38fep-1, 0x1.4b7fabc1fb22dp-1),
        PowLog(0x1.460cbc7e614e6p-1, 0x1.4d56a5b577131p-1), PowLog(0x1.453d9e2d56c9ep-1, 0x1.4f2c7418a3ea9p-1),
        PowLog(0x1.446f86557bf2dp-1, 0x1.510118721f156p-1), PowLog(0x1.43a2730ace8fdp-1, 0x1.52d4942e23cdfp-1),
        PowLog(0x1.42d6625de6648p-1, 0x1.54a6e8c900a0fp-1), PowLog(0x1.420b5265b4d46p-1, 0x1.567817b8dad54p-1),
        PowLog(0x1.414141416f9fap-1, 0x1.584822691f35cp-1), PowLog(0x1.40782d10e2a52p-1, 0x1.5a170a4c01588p-1),
        PowLog(0x1.3fb013fbdc531p-1, 0x1.5be4d0c95712fp-1), PowLog(0x1.3ee8f42a7a01dp-1, 0x1.5db177503c1e2p-1),
        PowLog(0x1.3e22cbce8fc71p-1, 0x1.5f7cff413fe68p-1), PowLog(0x1.3d5d991b07663p-1, 0x1.61476a023b89bp-1),
        PowLog(0x1.3c995a47fb478p-1, 0x1.6310b8f4bc732p-1), PowLog(0x1.3bd60d92e8e28p-1, 0x1.64d8ed756f63ap-1),
        PowLog(0x1.3b13b13a57795p-1, 0x1.66a008e631ce2p-1), PowLog(0x1.3a524388b5aadp-1, 0x1.68660c9487d7ep-1),
        PowLog(0x1.3991c2c28cd72p-1, 0x1.6a2af9e33a66bp-1), PowLog(0x1.38d22d37aee86p-1, 0x1.6beed221f74dfp-1),
        PowLog(0x1.38138137ee209p-1, 0x1.6db196a7ba0cep-1), PowLog(0x1.3755bd1c49727p-1, 0x1.6f7348bd0e242p-1),
        PowLog(0x1.3698df3da8da8p-1, 0x1.7133e9b1db02ep-1), PowLog(0x1.35dce5f908585p-1, 0x1.72f37ad37afbbp-1),
        PowLog(0x1.3521cfb33741ap-1, 0x1.74b1fd63af4d3p-1), PowLog(0x1.34679acd02564p-1, 0x1.766f72b4c64dep-1),
        PowLog(0x1.33ae45b5bbca3p-1, 0x1.782bdbfd40c21p-1), PowLog(0x1.32f5ced619c5cp-1, 0x1.79e73a8a47e47p-1),
        PowLog(0x1.323e34a350f38p-1, 0x1.7ba18f91ce7d8p-1), PowLog(0x1.3187758e905f9p-1, 0x1.7d5adc5a2a411p-1),
        PowLog(0x1.30d190120714ap-1, 0x1.7f13221aa7e20p-1), PowLog(0x1.301c82ac20c56p-1, 0x1.80ca6206e1162p-1),
        PowLog(0x1.2f684bd94106fp-1, 0x1.82809d5de6208p-1), PowLog(0x1.2eb4ea1f80341p-1, 0x1.8435d54dad259p-1),
        PowLog(0x1.2e025c04398b3p-1, 0x1.85ea0b0c5d138p-1), PowLog(0x1.2d50a01251e16p-1, 0x1.879d3fc8f53eap-1),
        PowLog(0x1.2c9fb4d74f2b5p-1, 0x1.894f74b24fa08p-1), PowLog(0x1.2bef98e58b510p-1, 0x1.8b00aaf1a8b48p-1),
        PowLog(0x1.2b404acfd69cap-1, 0x1.8cb0e3b5480fap-1), PowLog(0x1.2a91c92e7e209p-1, 0x1.8e602024134d1p-1),
        PowLog(0x1.29e4129d9c69cp-1, 0x1.900e616198b22p-1), PowLog(0x1.293725bbb3d8ep-1, 0x1.91bba891714e9p-1),
        PowLog(0x1.288b0128c8770p-1, 0x1.9367f6d9719b7p-1), PowLog(0x1.27dfa38a097f6p-1, 0x1.95134d587e9abp-1),
        PowLog(0x1.27350b873d29ap-1, 0x1.96bdad2ce10e5p-1), PowLog(0x1.268b37ccb80a4p-1, 0x1.9867176f48e74p-1),
        PowLog(0x1.25e22707e8ac4p-1, 0x1.9a0f8d3b5fbbfp-1), PowLog(0x1.2539d7e8a7a49p-1, 0x1.9bb70fac769f8p-1),
        PowLog(0x1.24924924ae375p-1, 0x1.9d5d9fd4ba871p-1), PowLog(0x1.23eb79722c74cp-1, 0x1.9f033ecac0f64p-1),
        PowLog(0x1.23456788ed5e5p-1, 0x1.a0a7eda6a4045p-1), PowLog(0x1.22a0122a81255p-1, 0x1.a24bad6d3a5cbp-1),
        PowLog(0x1.21fb7811710d4p-1, 0x1.a3ee7f3a9e6cbp-1), PowLog(0x1.21579804726aep-1, 0x1.a590641161b7ap-1),
        PowLog(0x1.20b470c5bae29p-1, 0x1.a7315d04e0464p-1), PowLog(0x1.20120120511f6p-1, 0x1.a8d16b17409bep-1),
        PowLog(0x1.1f7047db5a56bp-1, 0x1.aa708f59d92f4p-1), PowLog(0x1.1ecf43c877528p-1, 0x1.ac0ecac8525a8p-1),
        PowLog(0x1.1e2ef3b4b72bep-1, 0x1.adac1e6f38314p-1), PowLog(0x1.1d8f567229099p-1, 0x1.af488b535e87dp-1),
        PowLog(0x1.1cf06ada2d558p-1, 0x1.b0e4126bbee11p-1), PowLog(0x1.1c522fc1fa5a0p-1, 0x1.b27eb4bf1bddap-1),
        PowLog(0x1.1bb4a404471a0p-1, 0x1.b418734af773cp-1), PowLog(0x1.1b17c67e8e0d9p-1, 0x1.b5b14f0a94b06p-1),
        PowLog(0x1.1a7b9611553fdp-1, 0x1.b74948f62ad73p-1), PowLog(0x1.19e0119d1e351p-1, 0x1.b8e0620ad9c50p-1),
        PowLog(0x1.19453808067b8p-1, 0x1.ba769b3be6799p-1), PowLog(0x1.18ab08386970dp-1, 0x1.bc0bf580b6d4ap-1),
        PowLog(0x1.1811811860ab5p-1, 0x1.bda071cb971c3p-1), PowLog(0x1.1778a1926fb8dp-1, 0x1.bf3411126efe7p-1),
        PowLog(0x1.16e068940a134p-1, 0x1.c0c6d448130d5p-1), PowLog(0x1.1648d5101136ap-1, 0x1.c258bc55953cfp-1),
        PowLog(0x1.15b1e5f7757f8p-1, 0x1.c3e9ca2dbcc4fp-1), PowLog(0x1.151b9a3fe41e5p-1, 0x1.c579febb4962ap-1),
        PowLog(0x1.1485f0e083e84p-1, 0x1.c7095ae98b6afp-1), PowLog(0x1.13f0e8d2a8210p-1, 0x1.c897dfa27dca1p-1),
        PowLog(0x1.135c81133feeep-1, 0x1.ca258dcadfd5dp-1), PowLog(0x1.12c8b89f2a0cep-1, 0x1.cbb2664bfe1cbp-1),
        PowLog(0x1.12358e74ab0fcp-1, 0x1.cd3e6a0fc5cabp-1), PowLog(0x1.11a3019af0fdap-1, 0x1.cec999ec75194p-1),
        PowLog(0x1.11111111d8697p-1, 0x1.d053f6d0454c2p-1), PowLog(0x1.107fbbdf5f468p-1, 0x1.d1dd819d2e164p-1),
        PowLog(0x1.0fef010f90603p-1, 0x1.d3663b28f427fp-1), PowLog(0x1.0f5edfab76b08p-1, 0x1.d4ee2455a25fap-1),
        PowLog(0x1.0ecf56bf13095p-1, 0x1.d6753e0160fadp-1), PowLog(0x1.0e406557ab9d7p-1, 0x1.d7fb890b012b5p-1),
        PowLog(0x1.0db20a887efcfp-1, 0x1.d981064517fccp-1), PowLog(0x1.0d2445640b360p-1, 0x1.db05b688490d5p-1),
        PowLog(0x1.0c9714fc217b1p-1, 0x1.dc899ab318c38p-1), PowLog(0x1.0c0a78685f89bp-1, 0x1.de0cb3981c8bfp-1),
        PowLog(0x1.0b7e6ec2c3790p-1, 0x1.df8f0207474fep-1), PowLog(0x1.0af2f72326367p-1, 0x1.e11086da5df11p-1),
        PowLog(0x1.0a6810a76ca19p-1, 0x1.e29142de52dc8p-1), PowLog(0x1.09ddba6b62374p-1, 0x1.e41136e9bed00p-1),
        PowLog(0x1.0953f39087ab9p-1, 0x1.e59063c736a48p-1), PowLog(0x1.08cabb379316dp-1, 0x1.e70eca474623bp-1),
        PowLog(0x1.08421083af887p-1, 0x1.e88c6b3763e8ap-1), PowLog(0x1.07b9f29bccf3fp-1, 0x1.ea09475e3558dp-1),
        PowLog(0x1.073260a5225bcp-1, 0x1.eb855f8adf760p-1), PowLog(0x1.06ab59c6ded3cp-1, 0x1.ed00b48ab453ep-1),
        PowLog(0x1.0624dd2eb7cddp-1, 0x1.ee7b471c5108ap-1), PowLog(0x1.059eea07b1df3p-1, 0x1.eff518097620ap-1),
        PowLog(0x1.05197f7e1013ep-1, 0x1.f16e281bfbb80p-1), PowLog(0x1.04949cc13b45dp-1, 0x1.f2e67818657aep-1),
        PowLog(0x1.041041046d380p-1, 0x1.f45e08bbe858fp-1), PowLog(0x1.038c6b78a7875p-1, 0x1.f5d4dacd7e84ep-1),
        PowLog(0x1.03091b522b1ccp-1, 0x1.f74aef0e63302p-1), PowLog(0x1.02864fc73626ep-1, 0x1.f8c0463d958b4p-1),
        PowLog(0x1.0204080fc598ep-1, 0x1.fa34e1187fab2p-1), PowLog(0x1.018243659226dp-1, 0x1.fba8c05af4e0bp-1),
        PowLog(0x1.0101010168371p-1, 0x1.fd1be4c6ca0b7p-1), PowLog(0x1.0080402007170p-1, 0x1.fe8e4f15d6d9dp-1)
    ]
}
