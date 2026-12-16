// MARK: - SIMD Inverse Trigonometric Math: atan, atan2, asin, acos (<= 2 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    // MARK: - Public API: atan, atan2

    /// Evaluates IEEE-754 `atan(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let a = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)

        let isMid = a .> SIMD2<Double>(repeating: 4.14213562373095049e-01)
        let isHigh = a .> SIMD2<Double>(repeating: 2.41421356237309505e+00)

        var num = a.replacing(with: a - SIMD2<Double>(repeating: 1.0), where: isMid)
        var den = SIMD2<Double>(repeating: 1.0).replacing(with: a + SIMD2<Double>(repeating: 1.0), where: isMid)
        num = num.replacing(with: SIMD2<Double>(repeating: -1.0), where: isHigh)
        den = den.replacing(with: a, where: isHigh)

        var offHi = SIMD2<Double>.zero.replacing(with: SIMD2<Double>(repeating: 7.85398163397448279e-01), where: isMid)
        var offLo = SIMD2<Double>.zero.replacing(with: SIMD2<Double>(repeating: 3.06161699786838302e-17), where: isMid)
        offHi = offHi.replacing(with: SIMD2<Double>(repeating: 1.57079632679489656e+00), where: isHigh)
        offLo = offLo.replacing(with: SIMD2<Double>(repeating: 6.12323399573676604e-17), where: isHigh)

        let z = num / den
        let mag = offHi + (atanReducedPoly(z) + offLo)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `atan(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: atan(x.lowHalf), highHalf: atan(x.highHalf))
    }

    /// Evaluates IEEE-754 `atan(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: atan(x.lowHalf), highHalf: atan(x.highHalf))
    }

    /// Evaluates IEEE-754 `atan2(y, x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan2(_ y: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> {
        let yBits = unsafeBitCast(y, to: SIMD2<UInt64>.self)
        let xBits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absMask = SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        let yAbsBits = yBits & absMask
        let xAbsBits = xBits & absMask
        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: 0x7FEF_FFFF_FFFF_FFFF)
        let isSpecial = ((yAbsBits &- oneU) .>= nonZeroFiniteLimit) .| ((xAbsBits &- oneU) .>= nonZeroFiniteLimit)
        if _slowPath(any(isSpecial)) {
            return atan2Cold(y, x)
        }
        return atan2Finite(yBits: yBits, xBits: xBits, yAbsBits: yAbsBits, xAbsBits: xAbsBits)
    }

    @inlinable
    @inline(__always)
    static func atan2Finite(
        yBits: SIMD2<UInt64>,
        xBits: SIMD2<UInt64>,
        yAbsBits: SIMD2<UInt64>,
        xAbsBits: SIMD2<UInt64>
    ) -> SIMD2<Double> {
        let ySign = yBits & SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
        let xNeg = (xBits &>> 63) .!= .zero
        let yAbs = unsafeBitCast(yAbsBits, to: SIMD2<Double>.self)
        let xAbs = unsafeBitCast(xAbsBits, to: SIMD2<Double>.self)

        let swap = yAbs .> xAbs
        let rawHi = Self.max(xAbs, yAbs)
        let rawLo = Self.min(xAbs, yAbs)
        let isLarge = rawHi .>= SIMD2<Double>(repeating: 0x1.0p1022)
        let isSmall = rawHi .< SIMD2<Double>(repeating: 0x1.0p-1021)
        let scale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 0x1.0p512), where: isSmall)
            .replacing(with: SIMD2<Double>(repeating: 0x1.0p-512), where: isLarge)
        let hi = rawHi * scale
        let lo = rawLo * scale

        let useShift = lo .> hi * SIMD2<Double>(repeating: 4.14213562373095049e-01)
        let num = lo.replacing(with: lo - hi, where: useShift)
        let den = hi.replacing(with: lo + hi, where: useShift)
        let z = num / den
        let signMask = SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
        let flipPoly = unsafeBitCast(swap .!= xNeg, to: SIMD2<UInt64>.self) & signMask
        let qBase = SIMD2<Double>.zero
            .replacing(with: SIMD2<Double>(repeating: 4.0), where: xNeg)
            .replacing(with: SIMD2<Double>(repeating: 2.0), where: swap)
        let qShift = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 3.0), where: xNeg)
        let q = qBase.replacing(with: qShift, where: useShift)
        let poly = atanReducedPoly(z)
        let signedPoly = unsafeBitCast(unsafeBitCast(poly, to: SIMD2<UInt64>.self) ^ flipPoly, to: SIMD2<Double>.self)
        let mag =
            signedPoly
            .addingProduct(q, SIMD2<Double>(repeating: 3.06161699786838302e-17))
            .addingProduct(q, SIMD2<Double>(repeating: 7.85398163397448279e-01))
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | ySign, to: SIMD2<Double>.self)
    }

    @usableFromInline
    @inline(never)
    static func atan2Cold(_ y: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> {
        let yBits = unsafeBitCast(y, to: SIMD2<UInt64>.self)
        let xBits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let ySign = yBits & SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
        let xNeg = (xBits &>> 63) .!= .zero
        let absMask = SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        let yAbsBits = yBits & absMask
        let xAbsBits = xBits & absMask
        let yAbs = unsafeBitCast(yAbsBits, to: SIMD2<Double>.self)
        let xAbs = unsafeBitCast(xAbsBits, to: SIMD2<Double>.self)

        var out = atan2Finite(yBits: yBits, xBits: xBits, yAbsBits: yAbsBits, xAbsBits: xAbsBits)

        let isZeroY = yAbs .== .zero
        let isZeroX = xAbs .== .zero
        let isInfY = yAbs .== .infinity
        let isInfX = xAbs .== .infinity
        let isNaN = (y .!= y) .| (x .!= x)
        let isSpecial = isNaN .| isZeroY .| isZeroX .| isInfY .| isInfX

        let zeroOrPi = SIMD2<Double>.zero.replacing(with: SIMD2<Double>(repeating: Double.pi), where: xNeg)
        let halfPi = SIMD2<Double>(repeating: Double.pi * 0.5)
        let infInf = SIMD2<Double>(repeating: Double.pi * 0.25)
            .replacing(with: SIMD2<Double>(repeating: 3.0 * Double.pi * 0.25), where: xNeg)
        var specialMag = zeroOrPi.replacing(with: halfPi, where: isInfY)
        specialMag = specialMag.replacing(with: infInf, where: isInfY .& isInfX)
        specialMag = specialMag.replacing(with: halfPi, where: isZeroX)
        specialMag = specialMag.replacing(with: zeroOrPi, where: isZeroY)
        let signedSpecial = unsafeBitCast(
            unsafeBitCast(specialMag, to: SIMD2<UInt64>.self) | ySign, to: SIMD2<Double>.self)
        out = out.replacing(with: signedSpecial, where: isSpecial)
        return out.replacing(with: y + x, where: isNaN)
    }

    /// Evaluates IEEE-754 `atan2(y, x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan2(_ y: SIMD4<Double>, _ x: SIMD4<Double>) -> SIMD4<Double> {
        let absMask = SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: 0x7FEF_FFFF_FFFF_FFFF)

        let yLo = y.lowHalf
        let xLo = x.lowHalf
        let yHi = y.highHalf
        let xHi = x.highHalf

        let yBitsLo = unsafeBitCast(yLo, to: SIMD2<UInt64>.self)
        let xBitsLo = unsafeBitCast(xLo, to: SIMD2<UInt64>.self)
        let yBitsHi = unsafeBitCast(yHi, to: SIMD2<UInt64>.self)
        let xBitsHi = unsafeBitCast(xHi, to: SIMD2<UInt64>.self)

        let yAbsLo = yBitsLo & absMask
        let xAbsLo = xBitsLo & absMask
        let yAbsHi = yBitsHi & absMask
        let xAbsHi = xBitsHi & absMask

        let spLo = ((yAbsLo &- oneU) .>= nonZeroFiniteLimit) .| ((xAbsLo &- oneU) .>= nonZeroFiniteLimit)
        let spHi = ((yAbsHi &- oneU) .>= nonZeroFiniteLimit) .| ((xAbsHi &- oneU) .>= nonZeroFiniteLimit)
        if _slowPath(any(spLo .| spHi)) {
            return SIMD4<Double>(lowHalf: atan2(yLo, xLo), highHalf: atan2(yHi, xHi))
        }
        return SIMD4<Double>(
            lowHalf: atan2Finite(yBits: yBitsLo, xBits: xBitsLo, yAbsBits: yAbsLo, xAbsBits: xAbsLo),
            highHalf: atan2Finite(yBits: yBitsHi, xBits: xBitsHi, yAbsBits: yAbsHi, xAbsBits: xAbsHi)
        )
    }

    /// Evaluates IEEE-754 `atan2(y, x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan2(_ y: SIMD8<Double>, _ x: SIMD8<Double>) -> SIMD8<Double> {
        let absMask = SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: 0x7FEF_FFFF_FFFF_FFFF)

        let y0 = y.lowHalf.lowHalf
        let x0 = x.lowHalf.lowHalf
        let y1 = y.lowHalf.highHalf
        let x1 = x.lowHalf.highHalf
        let y2 = y.highHalf.lowHalf
        let x2 = x.highHalf.lowHalf
        let y3 = y.highHalf.highHalf
        let x3 = x.highHalf.highHalf

        let yBits0 = unsafeBitCast(y0, to: SIMD2<UInt64>.self)
        let xBits0 = unsafeBitCast(x0, to: SIMD2<UInt64>.self)
        let yBits1 = unsafeBitCast(y1, to: SIMD2<UInt64>.self)
        let xBits1 = unsafeBitCast(x1, to: SIMD2<UInt64>.self)
        let yBits2 = unsafeBitCast(y2, to: SIMD2<UInt64>.self)
        let xBits2 = unsafeBitCast(x2, to: SIMD2<UInt64>.self)
        let yBits3 = unsafeBitCast(y3, to: SIMD2<UInt64>.self)
        let xBits3 = unsafeBitCast(x3, to: SIMD2<UInt64>.self)

        let yAbs0 = yBits0 & absMask
        let xAbs0 = xBits0 & absMask
        let yAbs1 = yBits1 & absMask
        let xAbs1 = xBits1 & absMask
        let yAbs2 = yBits2 & absMask
        let xAbs2 = xBits2 & absMask
        let yAbs3 = yBits3 & absMask
        let xAbs3 = xBits3 & absMask

        let sp0 = ((yAbs0 &- oneU) .>= nonZeroFiniteLimit) .| ((xAbs0 &- oneU) .>= nonZeroFiniteLimit)
        let sp1 = ((yAbs1 &- oneU) .>= nonZeroFiniteLimit) .| ((xAbs1 &- oneU) .>= nonZeroFiniteLimit)
        let sp2 = ((yAbs2 &- oneU) .>= nonZeroFiniteLimit) .| ((xAbs2 &- oneU) .>= nonZeroFiniteLimit)
        let sp3 = ((yAbs3 &- oneU) .>= nonZeroFiniteLimit) .| ((xAbs3 &- oneU) .>= nonZeroFiniteLimit)
        if _slowPath(any((sp0 .| sp1) .| (sp2 .| sp3))) {
            return SIMD8<Double>(
                lowHalf: SIMD4<Double>(lowHalf: atan2(y0, x0), highHalf: atan2(y1, x1)),
                highHalf: SIMD4<Double>(lowHalf: atan2(y2, x2), highHalf: atan2(y3, x3))
            )
        }
        return SIMD8<Double>(
            lowHalf: SIMD4<Double>(
                lowHalf: atan2Finite(yBits: yBits0, xBits: xBits0, yAbsBits: yAbs0, xAbsBits: xAbs0),
                highHalf: atan2Finite(yBits: yBits1, xBits: xBits1, yAbsBits: yAbs1, xAbsBits: xAbs1)
            ),
            highHalf: SIMD4<Double>(
                lowHalf: atan2Finite(yBits: yBits2, xBits: xBits2, yAbsBits: yAbs2, xAbsBits: xAbs2),
                highHalf: atan2Finite(yBits: yBits3, xBits: xBits3, yAbsBits: yAbs3, xAbsBits: xAbs3)
            )
        )
    }

    // MARK: - Estrin Polynomial (|z| <= sqrt(2) - 1)
    @inlinable
    @inline(__always)
    static func atanReducedPoly(_ z: SIMD2<Double>) -> SIMD2<Double> {
        let t = z * z
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let p01 = SIMD2<Double>(repeating: -3.33333333333333315e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 1.99999999999955214e-01))
        let p23 = SIMD2<Double>(repeating: -1.42857142846665425e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 1.11111110152563614e-01))
        let p45 = SIMD2<Double>(repeating: -9.09090457812390118e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 7.69218319082608237e-02))
        let p67 = SIMD2<Double>(repeating: -6.66451144738189477e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 5.85814891280174305e-02))
        let p810 = SIMD2<Double>(repeating: -5.08544973793781802e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 3.92316582955166346e-02))
            .addingProduct(t2, SIMD2<Double>(repeating: -1.91768871189758536e-02))
        let qLo = p01.addingProduct(t2, p23)
        let qMid = p45.addingProduct(t2, p67)
        let q = qLo.addingProduct(t4, qMid).addingProduct(t8, p810)
        return z.addingProduct(z * t, q)
    }

    // MARK: - Public API: asin, acos

    /// Evaluates IEEE-754 `asin(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asin(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let a = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)

        let isHigh = a .> SIMD2<Double>(repeating: 0.5)
        let t = (a * a).replacing(
            with: SIMD2<Double>(repeating: 0.5) * (SIMD2<Double>(repeating: 1.0) - a), where: isHigh)
        let q = asinPoly(t)
        let tq = t * q
        let s = t.squareRoot()
        let lowVal = a.addingProduct(a, tq)
        let twoS = s + s
        let highVal =
            (SIMD2<Double>(repeating: 1.57079632679489656e+00) - twoS)
            + SIMD2<Double>(repeating: 6.12323399573676604e-17).addingProduct(-twoS, tq)
        let mag = lowVal.replacing(with: highVal, where: isHigh)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `asin(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asin(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: asin(x.lowHalf), highHalf: asin(x.highHalf))
    }

    /// Evaluates IEEE-754 `asin(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asin(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: asin(x.lowHalf), highHalf: asin(x.highHalf))
    }

    /// Evaluates IEEE-754 `acos(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acos(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let a = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)

        let isHigh = a .> SIMD2<Double>(repeating: 0.5)
        let isNeg = x .< SIMD2<Double>.zero
        let t = (a * a).replacing(
            with: SIMD2<Double>(repeating: 0.5) * (SIMD2<Double>(repeating: 1.0) - a), where: isHigh)
        let q = asinPoly(t)
        let s = t.squareRoot()

        let halfPiHi = SIMD2<Double>(repeating: 1.57079632679489656e+00)
        let halfPiLo = SIMD2<Double>(repeating: 6.12323399573676604e-17)
        let lowVal = (halfPiHi - x) + (halfPiLo - x * t * q)

        let twoS = s + s
        let twoTail = (s + s) * t * q
        let highPos = twoS + twoTail
        let highNeg =
            (SIMD2<Double>(repeating: 3.14159265358979312e+00) - twoS)
            + (SIMD2<Double>(repeating: 1.22464679914735321e-16) - twoTail)
        let highVal = highPos.replacing(with: highNeg, where: isNeg)
        return lowVal.replacing(with: highVal, where: isHigh)
    }

    /// Evaluates IEEE-754 `acos(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acos(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: acos(x.lowHalf), highHalf: acos(x.highHalf))
    }

    /// Evaluates IEEE-754 `acos(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acos(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: acos(x.lowHalf), highHalf: acos(x.highHalf))
    }

    // MARK: - Shared Degree-12 Estrin Polynomial for (asin(u) - u) / u^3 on t = u^2 in [0, 0.25]

    @inlinable
    @inline(__always)
    static func asinPoly(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let t2 = t * t
        let t4 = t2 * t2
        let p01 = SIMD2<Double>(repeating: 1.66666666666666685e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 7.49999999999843292e-02))
        let p23 = SIMD2<Double>(repeating: 4.46428571463554288e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 3.03819441385312465e-02))
        let p45 = SIMD2<Double>(repeating: 2.23721729421498886e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 1.73523927208699726e-02))
        let p67 = SIMD2<Double>(repeating: 1.39712129735529329e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 1.14791774151849057e-02))
        let p89 = SIMD2<Double>(repeating: 1.03228143501857793e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 5.45750671864035815e-03))
        let p1012 = SIMD2<Double>(repeating: 1.74008794426940214e-02)
            .addingProduct(t, SIMD2<Double>(repeating: -1.48518870712472037e-02))
            .addingProduct(t2, SIMD2<Double>(repeating: 2.87578513674215663e-02))
        let lo = p01.addingProduct(t2, p23)
        let mid = p45.addingProduct(t2, p67)
        let hi = p89.addingProduct(t2, p1012)
        return lo.addingProduct(t4, mid.addingProduct(t4, hi))
    }
}
