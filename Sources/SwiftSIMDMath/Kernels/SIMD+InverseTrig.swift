// MARK: - SIMD Inverse Trigonometric Math: atan, atan2, asin, acos (<= 2 ULP, Pure Swift IEEE-754)

/// Degree-23 odd Minimax polynomial coefficients (degree 10 in `t = z^2`) for `atan(z)` on `|z| <= sqrt(2) - 1` (`~0.4142`).
///
/// Used by `atanReducedPoly` after argument reduction (`atan(x)` mapped to `[0, tan(pi/8)]` via
/// `atan(1/x) = pi/2 - atan(x)` and `(x - 1)/(x + 1)`). Shrinking `|z| <= 0.4142` lets the
/// degree-23 odd polynomial (degree 10 in `t = z^2`) achieve `<= 2 ULP`:
///
///     atan(z) = z + z^3 * (c3 + c5*t + c7*t^2 + ... + c23*t^10),   t = z^2
@usableFromInline
enum AtanPoly {
    /// `z^3` minimax coefficient (`~-1 / 3`).
    @inlinable @inline(__always) static var c3: Double { -3.33333333333333315e-01 }
    /// `z^5` minimax coefficient (`~+1 / 5`).
    @inlinable @inline(__always) static var c5: Double { 1.99999999999955214e-01 }
    /// `z^7` minimax coefficient (`~-1 / 7`).
    @inlinable @inline(__always) static var c7: Double { -1.42857142846665425e-01 }
    /// `z^9` minimax coefficient (`~+1 / 9`).
    @inlinable @inline(__always) static var c9: Double { 1.11111110152563614e-01 }
    /// `z^11` minimax coefficient (`~-1 / 11`).
    @inlinable @inline(__always) static var c11: Double { -9.09090457812390118e-02 }
    /// `z^13` minimax coefficient (`~+1 / 13`).
    @inlinable @inline(__always) static var c13: Double { 7.69218319082608237e-02 }
    /// `z^15` minimax coefficient (`~-1 / 15`).
    @inlinable @inline(__always) static var c15: Double { -6.66451144738189477e-02 }
    /// `z^17` minimax coefficient (`~+1 / 17`).
    @inlinable @inline(__always) static var c17: Double { 5.85814891280174305e-02 }
    /// `z^19` minimax coefficient.
    @inlinable @inline(__always) static var c19: Double { -5.08544973793781802e-02 }
    /// `z^21` minimax coefficient.
    @inlinable @inline(__always) static var c21: Double { 3.92316582955166346e-02 }
    /// `z^23` minimax coefficient.
    @inlinable @inline(__always) static var c23: Double { -1.91768871189758536e-02 }
}

/// Degree-12 Minimax coefficients in `t = u^2` for `(asin(u) - u) / u^3` on `t in [0, 0.25]`.
///
/// Used by `asinPoly` for both `asin` and `acos` (`|u| <= 0.5` directly, or `u = sqrt((1 - |x|)/2)`
/// for `|x| > 0.5` where `asin(x) = pi/2 - 2*asin(u)`):
///
///     (asin(u) - u) / u^3 = c0 + c1*t + c2*t^2 + ... + c12*t^12,   t = u^2
@usableFromInline
enum AsinPoly {
    /// `t^0` minimax coefficient (`1 / 6`).
    @inlinable @inline(__always) static var c0: Double { 1.66666666666666685e-01 }
    /// `t^1` minimax coefficient (`3 / 40`).
    @inlinable @inline(__always) static var c1: Double { 7.49999999999843292e-02 }
    /// `t^2` minimax coefficient (`15 / 336`).
    @inlinable @inline(__always) static var c2: Double { 4.46428571463554288e-02 }
    /// `t^3` minimax coefficient.
    @inlinable @inline(__always) static var c3: Double { 3.03819441385312465e-02 }
    /// `t^4` minimax coefficient.
    @inlinable @inline(__always) static var c4: Double { 2.23721729421498886e-02 }
    /// `t^5` minimax coefficient.
    @inlinable @inline(__always) static var c5: Double { 1.73523927208699726e-02 }
    /// `t^6` minimax coefficient.
    @inlinable @inline(__always) static var c6: Double { 1.39712129735529329e-02 }
    /// `t^7` minimax coefficient.
    @inlinable @inline(__always) static var c7: Double { 1.14791774151849057e-02 }
    /// `t^8` minimax coefficient.
    @inlinable @inline(__always) static var c8: Double { 1.03228143501857793e-02 }
    /// `t^9` minimax coefficient.
    @inlinable @inline(__always) static var c9: Double { 5.45750671864035815e-03 }
    /// `t^10` minimax coefficient.
    @inlinable @inline(__always) static var c10: Double { 1.74008794426940214e-02 }
    /// `t^11` minimax coefficient.
    @inlinable @inline(__always) static var c11: Double { -1.48518870712472037e-02 }
    /// `t^12` minimax coefficient.
    @inlinable @inline(__always) static var c12: Double { 2.87578513674215663e-02 }
}

/// Overflow-safe scaling bounds and octant-selection constants for `atan2`.
///
/// Rescales `max(|x|, |y|)` away from `binary64` exponent extremes (`[2^-1021, 2^1022)`)
/// using `IEEE754.scaleUp512` / `scaleDown512`, and maps `(xSign, swap, useShift)` onto
/// multiples of `pi / 4` (`0..4`).
@usableFromInline
package enum InverseTrigConstants {
    /// Upper safe `atan2` magnitude threshold (`2^1022`) before scaling down by `2^-512`.
    @inlinable @inline(__always) package static var atan2ScaleDownBound: SIMDThreshold { SIMDThreshold(0x1.0p1022) }
    /// Lower safe `atan2` magnitude threshold (`2^-1021`) before scaling up by `2^512`.
    @inlinable @inline(__always) package static var atan2ScaleUpBound: SIMDThreshold { SIMDThreshold(0x1.0p-1021) }
    /// `3 * pi / 4` limit for `atan2(-inf, -inf)` and `atan2(+inf, -inf)`.
    @inlinable @inline(__always) static var threeQuarterPi: Double { 3.0 * Double.pi * 0.25 }
    /// Octant multiplier (`4.0`, i.e., `pi = 4 * pi/4`) when `x < 0` without `swap`/`shift`.
    @inlinable @inline(__always) static var octantNegX: Double { 4.0 }
    /// Shifted octant multiplier (`3.0`, i.e., `3*pi/4`) when `x < 0` with `(x - y)/(x + y)` shift.
    @inlinable @inline(__always) static var octantShiftNegX: Double { 3.0 }
}

extension SIMDMath {
    // MARK: - Public API: atan, atan2

    /// Evaluates IEEE-754 `atan(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atan(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let a = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)

        let isMid = a .> SIMD2<Double>(repeating: MathConstants.tanPiOver8)
        let isHigh = a .> SIMD2<Double>(repeating: MathConstants.tan3PiOver8)

        var num = a.replacing(with: a - SIMD2<Double>(repeating: 1.0), where: isMid)
        var den = SIMD2<Double>(repeating: 1.0).replacing(with: a + SIMD2<Double>(repeating: 1.0), where: isMid)
        num = num.replacing(with: SIMD2<Double>(repeating: -1.0), where: isHigh)
        den = den.replacing(with: a, where: isHigh)

        var offHi = SIMD2<Double>.zero.replacing(
            with: SIMD2<Double>(repeating: MathConstants.quarterPiHi), where: isMid)
        var offLo = SIMD2<Double>.zero.replacing(
            with: SIMD2<Double>(repeating: MathConstants.quarterPiLo), where: isMid)
        offHi = offHi.replacing(with: SIMD2<Double>(repeating: MathConstants.halfPiHi), where: isHigh)
        offLo = offLo.replacing(with: SIMD2<Double>(repeating: MathConstants.halfPiLo), where: isHigh)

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
        let absMask = SIMD2<UInt64>(repeating: IEEE754.absMask)
        let yAbsBits = yBits & absMask
        let xAbsBits = xBits & absMask
        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)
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
        let ySign = yBits & SIMD2<UInt64>(repeating: IEEE754.signMask)
        let xNeg = (xBits &>> UInt64(IEEE754.signBitShift)) .!= .zero
        let yAbs = unsafeBitCast(yAbsBits, to: SIMD2<Double>.self)
        let xAbs = unsafeBitCast(xAbsBits, to: SIMD2<Double>.self)

        let swap = yAbs .> xAbs
        let rawHi = Self.max(xAbs, yAbs)
        let rawLo = Self.min(xAbs, yAbs)
        let isLarge = rawHi .>= InverseTrigConstants.atan2ScaleDownBound.splat
        let isSmall = rawHi .< InverseTrigConstants.atan2ScaleUpBound.splat
        let scale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: IEEE754.scaleUp512), where: isSmall)
            .replacing(with: SIMD2<Double>(repeating: IEEE754.scaleDown512), where: isLarge)
        let hi = rawHi * scale
        let lo = rawLo * scale

        let useShift = lo .> hi * SIMD2<Double>(repeating: MathConstants.tanPiOver8)
        let num = lo.replacing(with: lo - hi, where: useShift)
        let den = hi.replacing(with: lo + hi, where: useShift)
        let z = num / den
        let signMask = SIMD2<UInt64>(repeating: IEEE754.signMask)
        let flipPoly = unsafeBitCast(swap .!= xNeg, to: SIMD2<UInt64>.self) & signMask
        let qBase = SIMD2<Double>.zero
            .replacing(with: SIMD2<Double>(repeating: InverseTrigConstants.octantNegX), where: xNeg)
            .replacing(with: SIMD2<Double>(repeating: 2.0), where: swap)
        let qShift = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: InverseTrigConstants.octantShiftNegX), where: xNeg)
        let q = qBase.replacing(with: qShift, where: useShift)
        let poly = atanReducedPoly(z)
        let signedPoly = unsafeBitCast(unsafeBitCast(poly, to: SIMD2<UInt64>.self) ^ flipPoly, to: SIMD2<Double>.self)
        let mag =
            signedPoly
            .addingProduct(q, SIMD2<Double>(repeating: MathConstants.quarterPiLo))
            .addingProduct(q, SIMD2<Double>(repeating: MathConstants.quarterPiHi))
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | ySign, to: SIMD2<Double>.self)
    }

    @usableFromInline
    @inline(never)
    static func atan2Cold(_ y: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> {
        let yBits = unsafeBitCast(y, to: SIMD2<UInt64>.self)
        let xBits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let ySign = yBits & SIMD2<UInt64>(repeating: IEEE754.signMask)
        let xNeg = (xBits &>> UInt64(IEEE754.signBitShift)) .!= .zero
        let absMask = SIMD2<UInt64>(repeating: IEEE754.absMask)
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
        let halfPi = SIMD2<Double>(repeating: MathConstants.halfPiHi)
        let infInf = SIMD2<Double>(repeating: MathConstants.quarterPiHi)
            .replacing(with: SIMD2<Double>(repeating: InverseTrigConstants.threeQuarterPi), where: xNeg)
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
        let absMask = SIMD2<UInt64>(repeating: IEEE754.absMask)
        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)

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
        let absMask = SIMD2<UInt64>(repeating: IEEE754.absMask)
        let oneU = SIMD2<UInt64>(repeating: 1)
        let nonZeroFiniteLimit = SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)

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
        let p01 = SIMD2<Double>(repeating: AtanPoly.c3)
            .addingProduct(t, SIMD2<Double>(repeating: AtanPoly.c5))
        let p23 = SIMD2<Double>(repeating: AtanPoly.c7)
            .addingProduct(t, SIMD2<Double>(repeating: AtanPoly.c9))
        let p45 = SIMD2<Double>(repeating: AtanPoly.c11)
            .addingProduct(t, SIMD2<Double>(repeating: AtanPoly.c13))
        let p67 = SIMD2<Double>(repeating: AtanPoly.c15)
            .addingProduct(t, SIMD2<Double>(repeating: AtanPoly.c17))
        let p810 = SIMD2<Double>(repeating: AtanPoly.c19)
            .addingProduct(t, SIMD2<Double>(repeating: AtanPoly.c21))
            .addingProduct(t2, SIMD2<Double>(repeating: AtanPoly.c23))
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
        let signBit = bits & IEEE754.signMask
        let a = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)

        let isHigh = a .> SIMD2<Double>(repeating: 0.5)
        let t = (a * a).replacing(
            with: SIMD2<Double>(repeating: 0.5) * (SIMD2<Double>(repeating: 1.0) - a), where: isHigh)
        let q = asinPoly(t)
        let tq = t * q
        let s = t.squareRoot()
        let lowVal = a.addingProduct(a, tq)
        let twoS = s + s
        let highVal =
            (SIMD2<Double>(repeating: MathConstants.halfPiHi) - twoS)
            + SIMD2<Double>(repeating: MathConstants.halfPiLo).addingProduct(-twoS, tq)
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
        let a = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)

        let isHigh = a .> SIMD2<Double>(repeating: 0.5)
        let isNeg = x .< SIMD2<Double>.zero
        let t = (a * a).replacing(
            with: SIMD2<Double>(repeating: 0.5) * (SIMD2<Double>(repeating: 1.0) - a), where: isHigh)
        let q = asinPoly(t)
        let s = t.squareRoot()

        let halfPiHi = SIMD2<Double>(repeating: MathConstants.halfPiHi)
        let halfPiLo = SIMD2<Double>(repeating: MathConstants.halfPiLo)
        let lowVal = (halfPiHi - x) + (halfPiLo - x * t * q)

        let twoS = s + s
        let twoTail = (s + s) * t * q
        let highPos = twoS + twoTail
        let highNeg =
            (SIMD2<Double>(repeating: MathConstants.piHi) - twoS)
            + (SIMD2<Double>(repeating: MathConstants.piLo) - twoTail)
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
        let p01 = SIMD2<Double>(repeating: AsinPoly.c0)
            .addingProduct(t, SIMD2<Double>(repeating: AsinPoly.c1))
        let p23 = SIMD2<Double>(repeating: AsinPoly.c2)
            .addingProduct(t, SIMD2<Double>(repeating: AsinPoly.c3))
        let p45 = SIMD2<Double>(repeating: AsinPoly.c4)
            .addingProduct(t, SIMD2<Double>(repeating: AsinPoly.c5))
        let p67 = SIMD2<Double>(repeating: AsinPoly.c6)
            .addingProduct(t, SIMD2<Double>(repeating: AsinPoly.c7))
        let p89 = SIMD2<Double>(repeating: AsinPoly.c8)
            .addingProduct(t, SIMD2<Double>(repeating: AsinPoly.c9))
        let p1012 = SIMD2<Double>(repeating: AsinPoly.c10)
            .addingProduct(t, SIMD2<Double>(repeating: AsinPoly.c11))
            .addingProduct(t2, SIMD2<Double>(repeating: AsinPoly.c12))
        let lo = p01.addingProduct(t2, p23)
        let mid = p45.addingProduct(t2, p67)
        let hi = p89.addingProduct(t2, p1012)
        return lo.addingProduct(t4, mid.addingProduct(t4, hi))
    }
}
