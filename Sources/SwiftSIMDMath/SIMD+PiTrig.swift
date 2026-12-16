// MARK: - SIMD Pi-Scaled Trigonometric Math: sinpi, cospi, tanpi, sincospi (<= 2 ULP)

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
            unsafeBitCast(isOdd, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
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
            unsafeBitCast(x - k, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        let g = SIMD2<Double>(repeating: 0.5) - unsafeBitCast(fAbsBits, to: SIMD2<Double>.self)
        let c = evalSinPiHalf(g)
        let halfK = k * SIMD2<Double>(repeating: 0.5)
        let isOdd = halfK .!= halfK.rounded(.down)
        let sign =
            unsafeBitCast(isOdd, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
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
        let isOdd = Self.abs(r) .> SIMD2<Double>(repeating: 0.25)
        let signMask = SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
        let rBits = unsafeBitCast(r, to: SIMD2<UInt64>.self)
        let halfSigned = unsafeBitCast(
            (rBits & signMask) | SIMD2<UInt64>(repeating: 0x3FE0_0000_0000_0000),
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
        let p = SIMD2<Double>(repeating: -3.97756193405099179e+00)
            .addingProduct(
                u,
                SIMD2<Double>(repeating: 8.58632294988120659e-01)
                    .addingProduct(u, SIMD2<Double>(repeating: -2.25995271158801678e-02))
            )
        let pTail = SIMD2<Double>(repeating: 1.22464679914735321e-16).addingProduct(u, p)
        let fp = (dR * pTail).addingProduct(dR, SIMD2<Double>(repeating: 3.14159265358979312e+00))

        let dTail = SIMD2<Double>(repeating: -4.55596542021318296e+00)
            .addingProduct(
                u,
                SIMD2<Double>(repeating: 2.27395779773434592e+00)
                    .addingProduct(u, SIMD2<Double>(repeating: -2.00384394316310610e-01))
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

        let signMask = SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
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

        let r01 = SIMD2<Double>(repeating: 2.55016403987734508e+00)
            .addingProduct(f2, SIMD2<Double>(repeating: -5.99264529320726380e-01))
        let r23 = SIMD2<Double>(repeating: 8.21458866069244426e-02)
            .addingProduct(f2, SIMD2<Double>(repeating: -7.37043084476165806e-03))
        let r46 = SIMD2<Double>(repeating: 4.66301650775197856e-04)
            .addingProduct(f2, SIMD2<Double>(repeating: -2.19085642294756898e-05))
            .addingProduct(f4, SIMD2<Double>(repeating: 7.75374162400719320e-07))
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let tail = (f * SIMD2<Double>(repeating: 1.22464679914735321e-16))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD2<Double>(repeating: -5.16771278004997026e+00))
        return mid.addingProduct(f, SIMD2<Double>(repeating: 3.14159265358979312e+00))
    }

    @inlinable
    @inline(__always)
    static func evalPiQuarterSinCos(_ f: SIMD2<Double>) -> (SIMD2<Double>, SIMD2<Double>) {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4

        let halfPiHi = SIMD2<Double>(repeating: 1.57079632679489656e+00)
        let halfPiLo = SIMD2<Double>(repeating: 6.12323399573676604e-17)
        let s01 = SIMD2<Double>(repeating: -6.45964097506246171e-01)
            .addingProduct(f2, SIMD2<Double>(repeating: 7.96926262461442325e-02))
        let s23 = SIMD2<Double>(repeating: -4.68175413425420735e-03)
            .addingProduct(f2, SIMD2<Double>(repeating: 1.60441166614094230e-04))
        let s45 = SIMD2<Double>(repeating: -3.59870295097351049e-06)
            .addingProduct(f2, SIMD2<Double>(repeating: 5.64222536916352820e-08))
        let ps = s01.addingProduct(f4, s23).addingProduct(f8, s45)
        let sinTail = (f * halfPiLo).addingProduct(f3, ps)
        let sinR = sinTail.addingProduct(f, halfPiHi)

        let c01 = SIMD2<Double>(repeating: -1.23370055013616975e+00)
            .addingProduct(f2, SIMD2<Double>(repeating: 2.53669507901047808e-01))
        let c23 = SIMD2<Double>(repeating: -2.08634807633407728e-02)
            .addingProduct(f2, SIMD2<Double>(repeating: 9.19260274546844654e-04))
        let c45 = SIMD2<Double>(repeating: -2.52020390280291777e-05)
            .addingProduct(f2, SIMD2<Double>(repeating: 4.71067840550522707e-07))
        let c6 = SIMD2<Double>(repeating: -6.32939634496742380e-09)
        let pc = c01.addingProduct(f4, c23).addingProduct(f8, c45.addingProduct(f4, c6))
        let cosR = SIMD2<Double>(repeating: 1.0).addingProduct(f2, pc)
        return (sinR, cosR)
    }
}
