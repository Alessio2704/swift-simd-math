// MARK: - SIMD Pi-Scaled Trigonometric Math: sinpi, cospi, tanpi, sincospi (<= 2 ULP)

/// Degree-17 odd Taylor/Minimax coefficients for `sin(pi * f)` on `f in [-0.5, 0.5]`.
///
/// Used by `evalSinPiHalf` for `sinpi` and `cospi` (shifted by `0.5`). Keeping `pi * f` split
/// into `(piHi, piLo)` and evaluating the `f^5 .. f^17` tail preserves `<= 2 ULP` across `[-0.5, 0.5]`:
///
///     sin(pi * f) = piHi*f + (piLo*f + c3*f^3 + f^5 * (c5 + c7*f^2 + ... + c17*f^12))
@usableFromInline
enum SinPiHalfPoly {
    /// `-pi^3 / 3!` (`f^3` term).
    @inlinable @inline(__always) static var c3: Double { -5.16771278004997026e+00 }
    /// Low 53 bits of `-pi^3 / 3!` paired with `c3` for compensated `sin(pi * f)` in `Gamma`.
    @inlinable @inline(__always) static var c3Lo: Double { 2.26656228257894474e-16 }
    /// `+pi^5 / 5!` (`f^5` term).
    @inlinable @inline(__always) static var c5: Double { 2.55016403987734508e+00 }
    /// `-pi^7 / 7!` (`f^7` term).
    @inlinable @inline(__always) static var c7: Double { -5.99264529320726380e-01 }
    /// `+pi^9 / 9!` (`f^9` term).
    @inlinable @inline(__always) static var c9: Double { 8.21458866069244426e-02 }
    /// `-pi^11 / 11!` (`f^11` term).
    @inlinable @inline(__always) static var c11: Double { -7.37043084476165806e-03 }
    /// `+pi^13 / 13!` (`f^13` term).
    @inlinable @inline(__always) static var c13: Double { 4.66301650775197856e-04 }
    /// `-pi^15 / 15!` (`f^15` term).
    @inlinable @inline(__always) static var c15: Double { -2.19085642294756898e-05 }
    /// `+pi^17 / 17!` (`f^17` term).
    @inlinable @inline(__always) static var c17: Double { 7.75374162400719320e-07 }
}

/// Degree-13 odd and degree-14 even coefficients for `(sin((pi/2)*f), cos((pi/2)*f))` on `f in [-0.5, 0.5]`.
///
/// Used by `evalPiQuarterSinCos` (`sincospi` and `tanpi`), which takes `f = 2 * r in [-0.5, 0.5]`
/// from quarter-period reduction `r in [-0.25, 0.25]` so `pi * r = (pi / 2) * f`:
///
///     sin((pi/2) * f) = halfPiHi*f + halfPiLo*f + f^3 * (s3 + s5*f^2 + ... + s13*f^10)
///     cos((pi/2) * f) = 1 + f^2 * (c2 + c4*f^2 + ... + c14*f^12)
@usableFromInline
enum PiQuarterPoly {
    /// `-(pi/2)^3 / 3!` (`sin` `f^3` term).
    @inlinable @inline(__always) static var s3: Double { -6.45964097506246171e-01 }
    /// `+(pi/2)^5 / 5!` (`sin` `f^5` term).
    @inlinable @inline(__always) static var s5: Double { 7.96926262461442325e-02 }
    /// `-(pi/2)^7 / 7!` (`sin` `f^7` term).
    @inlinable @inline(__always) static var s7: Double { -4.68175413425420735e-03 }
    /// `+(pi/2)^9 / 9!` (`sin` `f^9` term).
    @inlinable @inline(__always) static var s9: Double { 1.60441166614094230e-04 }
    /// `-(pi/2)^11 / 11!` (`sin` `f^11` term).
    @inlinable @inline(__always) static var s11: Double { -3.59870295097351049e-06 }
    /// `+(pi/2)^13 / 13!` (`sin` `f^13` term).
    @inlinable @inline(__always) static var s13: Double { 5.64222536916352820e-08 }
    /// `-(pi/2)^2 / 2!` (`cos` `f^2` term).
    @inlinable @inline(__always) static var c2: Double { -1.23370055013616975e+00 }
    /// `+(pi/2)^4 / 4!` (`cos` `f^4` term).
    @inlinable @inline(__always) static var c4: Double { 2.53669507901047808e-01 }
    /// `-(pi/2)^6 / 6!` (`cos` `f^6` term).
    @inlinable @inline(__always) static var c6: Double { -2.08634807633407728e-02 }
    /// `+(pi/2)^8 / 8!` (`cos` `f^8` term).
    @inlinable @inline(__always) static var c8: Double { 9.19260274546844654e-04 }
    /// `-(pi/2)^10 / 10!` (`cos` `f^10` term).
    @inlinable @inline(__always) static var c10: Double { -2.52020390280291777e-05 }
    /// `+(pi/2)^12 / 12!` (`cos` `f^12` term).
    @inlinable @inline(__always) static var c12: Double { 4.71067840550522707e-07 }
    /// `-(pi/2)^14 / 14!` (`cos` `f^14` term).
    @inlinable @inline(__always) static var c14: Double { -6.32939634496742380e-09 }
}

/// Rational Minimax (Padé) coefficients for `tan(pi * f)` on `f in [-0.25, 0.25]`.
///
/// Used by `tanpi` after half-period reduction (`u = f^2 <= 1/16`), avoiding division by small
/// `cos(pi * f)` and keeping `<= 2 ULP` across all finite inputs:
///
///     tan(pi * f) = f * (pi + u * (n1 + n2*u + n3*u^2)) / (1 + u * (d1 + d2*u + d3*u^2)),   u = f^2
@usableFromInline
enum TanPiRationalPoly {
    /// Numerator `u^1` coefficient.
    @inlinable @inline(__always) static var n1: Double { -3.97756193405099179e+00 }
    /// Numerator `u^2` coefficient.
    @inlinable @inline(__always) static var n2: Double { 8.58632294988120659e-01 }
    /// Numerator `u^3` coefficient.
    @inlinable @inline(__always) static var n3: Double { -2.25995271158801678e-02 }
    /// Denominator `u^1` coefficient.
    @inlinable @inline(__always) static var d1: Double { -4.55596542021318296e+00 }
    /// Denominator `u^2` coefficient.
    @inlinable @inline(__always) static var d2: Double { 2.27395779773434592e+00 }
    /// Denominator `u^3` coefficient.
    @inlinable @inline(__always) static var d3: Double { -2.00384394316310610e-01 }
}

/// Domain-reduction constants for pi-scaled trigonometric functions (`sinpi`, `cospi`, `tanpi`, `sincospi`).
@usableFromInline
enum PiTrigConstants {
    /// Quarter-period boundary (`0.25`) separating even and odd octants in `tanpi` / `sincospi`.
    @inlinable @inline(__always) static var quarterPeriod: Double { 0.25 }
}

extension SIMDMath {
    // MARK: - Public API: sinpi, cospi, tanpi, sincospi

    /// Evaluates IEEE-754 `sin(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let f = x - k
        let s = evalSinPiHalf(f)
        let halfK = k * SIMD2<Double>(repeating: 0.5)
        let isOdd = halfK .!= halfK.rounded(.down)
        let sign =
            unsafeBitCast(isOdd, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: IEEE754.signMask)
        let out = unsafeBitCast(unsafeBitCast(s, to: SIMD2<UInt64>.self) ^ sign, to: SIMD2<Double>.self)
        return out.replacing(with: x * SIMD2<Double>.zero, where: f .== .zero)
    }

    /// Evaluates IEEE-754 `sin(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: sinpi(x.lowHalf), highHalf: sinpi(x.highHalf))
    }

    /// Evaluates IEEE-754 `sin(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: sinpi(x.lowHalf), highHalf: sinpi(x.highHalf))
    }

    /// Evaluates IEEE-754 `cos(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cospi(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let fAbsBits =
            unsafeBitCast(x - k, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: IEEE754.absMask)
        let g = SIMD2<Double>(repeating: 0.5) - unsafeBitCast(fAbsBits, to: SIMD2<Double>.self)
        let c = evalSinPiHalf(g)
        let halfK = k * SIMD2<Double>(repeating: 0.5)
        let isOdd = halfK .!= halfK.rounded(.down)
        let sign =
            unsafeBitCast(isOdd, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: IEEE754.signMask)
        let out = unsafeBitCast(unsafeBitCast(c, to: SIMD2<UInt64>.self) ^ sign, to: SIMD2<Double>.self)
        return out + SIMD2<Double>.zero
    }

    /// Evaluates IEEE-754 `cos(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cospi(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: cospi(x.lowHalf), highHalf: cospi(x.highHalf))
    }

    /// Evaluates IEEE-754 `cos(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cospi(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: cospi(x.lowHalf), highHalf: cospi(x.highHalf))
    }

    /// Evaluates IEEE-754 `tan(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanpi(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let r = x - k
        let isOdd = Self.abs(r) .> SIMD2<Double>(repeating: PiTrigConstants.quarterPeriod)
        let signMask = SIMD2<UInt64>(repeating: IEEE754.signMask)
        let rBits = unsafeBitCast(r, to: SIMD2<UInt64>.self)
        let halfSigned = unsafeBitCast(
            (rBits & signMask) | SIMD2<UInt64>(repeating: IEEE754.halfBits),
            to: SIMD2<Double>.self
        )
        let dR = r.replacing(with: r - halfSigned, where: isOdd)

        let halfK = k * SIMD2<Double>(repeating: 0.5)
        let kIsOdd = halfK .!= halfK.rounded(.down)
        let kOddBits = unsafeBitCast(kIsOdd, to: SIMD2<UInt64>.self)
        let isOddBits = unsafeBitCast(isOdd, to: SIMD2<UInt64>.self)
        let qSign = (kOddBits ^ (rBits & isOddBits)) & signMask
        let xSign = unsafeBitCast(x, to: SIMD2<UInt64>.self) & signMask
        let exactSign = qSign ^ (xSign & ~isOddBits)

        let u = dR * dR
        let p = SIMD2<Double>(repeating: TanPiRationalPoly.n1)
            .addingProduct(
                u,
                SIMD2<Double>(repeating: TanPiRationalPoly.n2)
                    .addingProduct(u, SIMD2<Double>(repeating: TanPiRationalPoly.n3))
            )
        let pTail = SIMD2<Double>(repeating: MathConstants.piLo).addingProduct(u, p)
        let fp = (dR * pTail).addingProduct(dR, SIMD2<Double>(repeating: MathConstants.piHi))

        let dTail = SIMD2<Double>(repeating: TanPiRationalPoly.d1)
            .addingProduct(
                u,
                SIMD2<Double>(repeating: TanPiRationalPoly.d2)
                    .addingProduct(u, SIMD2<Double>(repeating: TanPiRationalPoly.d3))
            )
        let d = SIMD2<Double>(repeating: 1.0).addingProduct(u, dTail)

        let num = fp.replacing(with: -d, where: isOdd)
        let den = d.replacing(with: fp, where: isOdd)
        let out = num / den

        let isExactSign = unsafeBitCast(dR .== .zero, to: SIMD2<UInt64>.self) & signMask
        let outBits = unsafeBitCast(out, to: SIMD2<UInt64>.self)
        return unsafeBitCast((outBits & ~isExactSign) | (exactSign & isExactSign), to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `tan(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanpi(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: tanpi(x.lowHalf), highHalf: tanpi(x.highHalf))
    }

    /// Evaluates IEEE-754 `tan(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanpi(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: tanpi(x.lowHalf), highHalf: tanpi(x.highHalf))
    }

    /// Evaluates IEEE-754 simultaneous `sin(pi * x), cos(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let r = x - k
        let y2 = r + r
        let qHalf = y2.rounded(.toNearestOrAwayFromZero)
        let f = y2 - qHalf
        let (sinR, cosR) = evalPiQuarterSinCos(f)

        let isOdd = qHalf .!= .zero
        let halfK = k * SIMD2<Double>(repeating: 0.5)
        let kIsOdd = halfK .!= halfK.rounded(.down)
        let isBit1 = kIsOdd .!= (qHalf .< .zero)

        let rawSin = sinR.replacing(with: cosR, where: isOdd)
        let rawCos = cosR.replacing(with: sinR, where: isOdd)

        let signMask = SIMD2<UInt64>(repeating: IEEE754.signMask)
        let sinSign = unsafeBitCast(isBit1, to: SIMD2<UInt64>.self) & signMask
        let cosSign = unsafeBitCast(isBit1 .!= isOdd, to: SIMD2<UInt64>.self) & signMask

        let zero = SIMD2<Double>.zero
        let sinOut = unsafeBitCast(unsafeBitCast(rawSin, to: SIMD2<UInt64>.self) ^ sinSign, to: SIMD2<Double>.self)
            .replacing(with: x * zero, where: rawSin .== .zero)
        let cosOut =
            unsafeBitCast(unsafeBitCast(rawCos, to: SIMD2<UInt64>.self) ^ cosSign, to: SIMD2<Double>.self)
            + zero
        return (sinOut, cosOut)
    }

    /// Evaluates IEEE-754 simultaneous `sin(pi * x), cos(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: SIMD4<Double>) -> (sin: SIMD4<Double>, cos: SIMD4<Double>) {
        let lo = sincospi(x.lowHalf)
        let hi = sincospi(x.highHalf)
        return (SIMD4<Double>(lowHalf: lo.sin, highHalf: hi.sin), SIMD4<Double>(lowHalf: lo.cos, highHalf: hi.cos))
    }

    /// Evaluates IEEE-754 simultaneous `sin(pi * x), cos(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: SIMD8<Double>) -> (sin: SIMD8<Double>, cos: SIMD8<Double>) {
        let lo = sincospi(x.lowHalf)
        let hi = sincospi(x.highHalf)
        return (SIMD8<Double>(lowHalf: lo.sin, highHalf: hi.sin), SIMD8<Double>(lowHalf: lo.cos, highHalf: hi.cos))
    }

    // MARK: - Single-Polynomial sinpi / cospi Kernels (|x| < 2^51)

    /// Evaluates `sin(pi * f)` for `f in [-0.5, 0.5]` using an FMA-fused Estrin polynomial (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    static func evalSinPiHalf(_ f: SIMD2<Double>) -> SIMD2<Double> {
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
        let tail = (f * SIMD2<Double>(repeating: MathConstants.piLo))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD2<Double>(repeating: SinPiHalfPoly.c3))
        return mid.addingProduct(f, SIMD2<Double>(repeating: MathConstants.piHi))
    }

    @inlinable
    @inline(__always)
    static func evalPiQuarterSinCos(_ f: SIMD2<Double>) -> (SIMD2<Double>, SIMD2<Double>) {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4

        let halfPiHi = SIMD2<Double>(repeating: MathConstants.halfPiHi)
        let halfPiLo = SIMD2<Double>(repeating: MathConstants.halfPiLo)
        let s01 = SIMD2<Double>(repeating: PiQuarterPoly.s3)
            .addingProduct(f2, SIMD2<Double>(repeating: PiQuarterPoly.s5))
        let s23 = SIMD2<Double>(repeating: PiQuarterPoly.s7)
            .addingProduct(f2, SIMD2<Double>(repeating: PiQuarterPoly.s9))
        let s45 = SIMD2<Double>(repeating: PiQuarterPoly.s11)
            .addingProduct(f2, SIMD2<Double>(repeating: PiQuarterPoly.s13))
        let ps = s01.addingProduct(f4, s23).addingProduct(f8, s45)
        let sinTail = (f * halfPiLo).addingProduct(f3, ps)
        let sinR = sinTail.addingProduct(f, halfPiHi)

        let c01 = SIMD2<Double>(repeating: PiQuarterPoly.c2)
            .addingProduct(f2, SIMD2<Double>(repeating: PiQuarterPoly.c4))
        let c23 = SIMD2<Double>(repeating: PiQuarterPoly.c6)
            .addingProduct(f2, SIMD2<Double>(repeating: PiQuarterPoly.c8))
        let c45 = SIMD2<Double>(repeating: PiQuarterPoly.c10)
            .addingProduct(f2, SIMD2<Double>(repeating: PiQuarterPoly.c12))
        let c6 = SIMD2<Double>(repeating: PiQuarterPoly.c14)
        let pc = c01.addingProduct(f4, c23).addingProduct(f8, c45.addingProduct(f4, c6))
        let cosR = SIMD2<Double>(repeating: 1.0).addingProduct(f2, pc)
        return (sinR, cosR)
    }
}
