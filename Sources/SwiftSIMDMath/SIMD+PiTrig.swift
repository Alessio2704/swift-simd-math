// MARK: - SIMD Pi-Scaled Trigonometric Math: sinpi, cospi, tanpi, sincospi (<= 2 ULP)

extension SIMDMath {
    // MARK: - Public API: sinpi, cospi, tanpi, sincospi

    /// Evaluates IEEE-754 `sin(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: SIMD2<Double>) -> SIMD2<Double> {
        sinpi(SIMD4<Double>(lowHalf: x, highHalf: x)).lowHalf
    }

    /// Evaluates IEEE-754 `sin(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4320_0000_0000_0000)) {
            return sinpiCold(x)
        }
        return sinpiFast(x)
    }

    /// Evaluates IEEE-754 `sin(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinpi(_ x: SIMD8<Double>) -> SIMD8<Double> {
        let lo = x.lowHalf
        let hi = x.highHalf
        let absLo = unsafeBitCast(lo, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let absHi = unsafeBitCast(hi, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any((absLo .>= 0x4320_0000_0000_0000) .| (absHi .>= 0x4320_0000_0000_0000))) {
            return SIMD8<Double>(lowHalf: sinpi(lo), highHalf: sinpi(hi))
        }
        return SIMD8<Double>(lowHalf: sinpiFast(lo), highHalf: sinpiFast(hi))
    }

    /// Evaluates IEEE-754 `cos(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cospi(_ x: SIMD2<Double>) -> SIMD2<Double> {
        cospi(SIMD4<Double>(lowHalf: x, highHalf: x)).lowHalf
    }

    /// Evaluates IEEE-754 `cos(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cospi(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4320_0000_0000_0000)) {
            return cospiCold(x)
        }
        return cospiFast(x)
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
        tanpi(SIMD4<Double>(lowHalf: x, highHalf: x)).lowHalf
    }

    /// Evaluates IEEE-754 `tan(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanpi(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4310_0000_0000_0000)) {
            return tanpiCold(x)
        }
        return tanpiFast(x)
    }

    /// Evaluates IEEE-754 `tan(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanpi(_ x: SIMD8<Double>) -> SIMD8<Double> {
        let lo = x.lowHalf
        let hi = x.highHalf
        let absLo = unsafeBitCast(lo, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let absHi = unsafeBitCast(hi, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any((absLo .>= 0x4310_0000_0000_0000) .| (absHi .>= 0x4310_0000_0000_0000))) {
            return SIMD8<Double>(lowHalf: tanpi(lo), highHalf: tanpi(hi))
        }
        return SIMD8<Double>(lowHalf: tanpiFast(lo), highHalf: tanpiFast(hi))
    }

    /// Evaluates IEEE-754 simultaneous `sin(pi * x), cos(pi * x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4310_0000_0000_0000)) {
            return sincospiCold(x)
        }
        return sincospiFast(x)
    }

    /// Evaluates IEEE-754 simultaneous `sin(pi * x), cos(pi * x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: SIMD4<Double>) -> (sin: SIMD4<Double>, cos: SIMD4<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4310_0000_0000_0000)) {
            return sincospiCold(x)
        }
        return sincospiFast(x)
    }

    /// Evaluates IEEE-754 simultaneous `sin(pi * x), cos(pi * x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincospi(_ x: SIMD8<Double>) -> (sin: SIMD8<Double>, cos: SIMD8<Double>) {
        let lo = x.lowHalf
        let hi = x.highHalf
        let absLo = unsafeBitCast(lo, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let absHi = unsafeBitCast(hi, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any((absLo .>= 0x4310_0000_0000_0000) .| (absHi .>= 0x4310_0000_0000_0000))) {
            let (s0, c0) = sincospi(lo)
            let (s1, c1) = sincospi(hi)
            return (SIMD8<Double>(lowHalf: s0, highHalf: s1), SIMD8<Double>(lowHalf: c0, highHalf: c1))
        }
        let (s0, c0) = sincospiFast(lo)
        let (s1, c1) = sincospiFast(hi)
        return (SIMD8<Double>(lowHalf: s0, highHalf: s1), SIMD8<Double>(lowHalf: c0, highHalf: c1))
    }

    // MARK: - Single-Polynomial sinpi / cospi Kernels (|x| < 2^51)

    /// Evaluates `sin(pi * f)` for `f in [-0.5, 0.5]` using an FMA-fused Estrin polynomial (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    static func evalSinPiHalf(_ f: SIMD4<Double>) -> SIMD4<Double> {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4

        let r01 = SIMD4<Double>(repeating: 2.55016403987734508e+00)
            .addingProduct(f2, SIMD4<Double>(repeating: -5.99264529320726380e-01))
        let r23 = SIMD4<Double>(repeating: 8.21458866069244426e-02)
            .addingProduct(f2, SIMD4<Double>(repeating: -7.37043084476165806e-03))
        let r46 = SIMD4<Double>(repeating: 4.66301650775197856e-04)
            .addingProduct(f2, SIMD4<Double>(repeating: -2.19085642294756898e-05))
            .addingProduct(f4, SIMD4<Double>(repeating: 7.75374162400719320e-07))
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let tail = (f * SIMD4<Double>(repeating: 1.22464679914735321e-16))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD4<Double>(repeating: -5.16771278004997026e+00))
        return mid.addingProduct(f, SIMD4<Double>(repeating: 3.14159265358979312e+00))
    }

    @inlinable
    @inline(__always)
    static func sinpiFast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let f = x - k
        let s = evalSinPiHalf(f)
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let kInt = unsafeBitCast(k + magic, to: SIMD4<Int64>.self)
        let sign = (kInt & SIMD4<Int64>(repeating: 1)) &<< 63
        let out = unsafeBitCast(unsafeBitCast(s, to: SIMD4<Int64>.self) ^ sign, to: SIMD4<Double>.self)
        return out.replacing(with: x * SIMD4<Double>.zero, where: f .== 0.0)
    }

    @inlinable
    @inline(__always)
    static func cospiFast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let fAbsBits = unsafeBitCast(x - k, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let g = SIMD4<Double>(repeating: 0.5) - unsafeBitCast(fAbsBits, to: SIMD4<Double>.self)
        let c = evalSinPiHalf(g)
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let kInt = unsafeBitCast(k + magic, to: SIMD4<Int64>.self)
        let sign = (kInt & SIMD4<Int64>(repeating: 1)) &<< 63
        let out = unsafeBitCast(unsafeBitCast(c, to: SIMD4<Int64>.self) ^ sign, to: SIMD4<Double>.self)
        return out + SIMD4<Double>.zero
    }

    // MARK: - [4/3] Minimax Rational tanpi Kernel (|x| < 2^50)

    @inlinable
    @inline(__always)
    static func tanpiFast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let y = x + x
        let q = y.rounded(.toNearestOrAwayFromZero)
        let f = y - q
        let u = f * f
        let u2 = u * u

        let p12 = SIMD4<Double>(repeating: -5.07708173989868450e-01)
            .addingProduct(u, SIMD4<Double>(repeating: 2.98221559234535111e-02))
        let p34 = SIMD4<Double>(repeating: -2.63272600658293336e-04)
            .addingProduct(u, SIMD4<Double>(repeating: -1.04189930484432556e-06))
        let pTail = SIMD4<Double>(repeating: 6.12323399573676604e-17)
            .addingProduct(u, p12.addingProduct(u2, p34))
        let halfPiHi = SIMD4<Double>(repeating: 1.57079632679489656e+00)
        let pHi = f * halfPiHi
        let pErr = (-pHi).addingProduct(f, halfPiHi)
        let fp = pHi + pErr.addingProduct(f, pTail)

        let dTail = SIMD4<Double>(repeating: -1.14568409557870354e+00)
            .addingProduct(
                u,
                SIMD4<Double>(repeating: 1.49530348163951055e-01)
                    .addingProduct(u, SIMD4<Double>(repeating: -3.84625256963672590e-03))
            )
        let d = SIMD4<Double>(repeating: 1.0).addingProduct(u, dTail)

        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD4<Int64>.self)
        let isOdd = (qInt & SIMD4<Int64>(repeating: 1)) .!= .zero

        let num = fp.replacing(with: -d, where: isOdd)
        let den = d.replacing(with: fp, where: isOdd)
        var out = num / den

        let isExact = f .== 0.0
        if any(isExact) {
            let signMask = SIMD4<Int64>(repeating: Int64(bitPattern: 0x8000_0000_0000_0000))
            let xSign = unsafeBitCast(x, to: SIMD4<Int64>.self) & signMask
            let qSign = (qInt & SIMD4<Int64>(repeating: 2)) &<< 62
            let zeroVal = unsafeBitCast(xSign ^ qSign, to: SIMD4<Double>.self)
            let infBits = SIMD4<Int64>(repeating: Int64(bitPattern: 0x7FF0_0000_0000_0000))
            let infVal = unsafeBitCast(infBits ^ qSign, to: SIMD4<Double>.self)
            out = out.replacing(with: zeroVal.replacing(with: infVal, where: isOdd), where: isExact)
        }
        return out
    }

    @inlinable
    @inline(__always)
    static func sincospiFast(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let y = x + x
        let q = y.rounded(.toNearestOrAwayFromZero)
        let f = y - q
        let (sinR, cosR) = evalPiQuarterSinCos(f)

        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let swapMask = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let rawSin = sinR.replacing(with: cosR, where: swapMask)
        let rawCos = cosR.replacing(with: sinR, where: swapMask)

        let two = SIMD2<Int64>(repeating: 2)
        let sinSign = (qInt & two) &<< 62
        let cosSign = ((qInt &+ 1) & two) &<< 62

        let zero = SIMD2<Double>.zero
        let sinOut = unsafeBitCast(unsafeBitCast(rawSin, to: SIMD2<Int64>.self) ^ sinSign, to: SIMD2<Double>.self)
            .replacing(with: x * zero, where: rawSin .== 0.0)
        let cosOut =
            unsafeBitCast(unsafeBitCast(rawCos, to: SIMD2<Int64>.self) ^ cosSign, to: SIMD2<Double>.self)
            + zero
        return (sinOut, cosOut)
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

    @usableFromInline
    @inline(never)
    static func sincospiCold(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = absBits .< 0x4310_0000_0000_0000
        var sinOut = SIMD2<Double>.zero
        var cosOut = SIMD2<Double>.zero
        if any(isFast) {
            let safeX = x.replacing(with: 0.0, where: .!isFast)
            (sinOut, cosOut) = sincospiFast(safeX)
        }
        for lane in 0..<2 where !isFast[lane] {
            let v = x[lane]
            if !v.isFinite {
                let nan = v - v
                sinOut[lane] = nan
                cosOut[lane] = nan
            } else if Swift.abs(v) >= 0x1.0p53 {
                sinOut[lane] = v * 0.0
                cosOut[lane] = 1.0
            } else {
                let (s, c) = sincospiLargeExact(v)
                sinOut[lane] = s
                cosOut[lane] = c
            }
        }
        return (sinOut, cosOut)
    }

    @inlinable
    @inline(__always)
    static func sincospiFast(_ x: SIMD4<Double>) -> (sin: SIMD4<Double>, cos: SIMD4<Double>) {
        let y = x + x
        let q = y.rounded(.toNearestOrAwayFromZero)
        let f = y - q
        let (sinR, cosR) = evalPiQuarterSinCos(f)

        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD4<Int64>.self)
        let swapMask = (qInt & SIMD4<Int64>(repeating: 1)) .!= .zero

        let rawSin = sinR.replacing(with: cosR, where: swapMask)
        let rawCos = cosR.replacing(with: sinR, where: swapMask)

        let two = SIMD4<Int64>(repeating: 2)
        let sinSign = (qInt & two) &<< 62
        let cosSign = ((qInt &+ 1) & two) &<< 62

        let zero = SIMD4<Double>.zero
        let sinOut = unsafeBitCast(unsafeBitCast(rawSin, to: SIMD4<Int64>.self) ^ sinSign, to: SIMD4<Double>.self)
            .replacing(with: x * zero, where: rawSin .== 0.0)
        let cosOut =
            unsafeBitCast(unsafeBitCast(rawCos, to: SIMD4<Int64>.self) ^ cosSign, to: SIMD4<Double>.self)
            + zero
        return (sinOut, cosOut)
    }

    @inlinable
    @inline(__always)
    static func evalPiQuarterSinCos(_ f: SIMD4<Double>) -> (SIMD4<Double>, SIMD4<Double>) {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4

        let halfPiHi = SIMD4<Double>(repeating: 1.57079632679489656e+00)
        let halfPiLo = SIMD4<Double>(repeating: 6.12323399573676604e-17)
        let s01 = SIMD4<Double>(repeating: -6.45964097506246171e-01)
            .addingProduct(f2, SIMD4<Double>(repeating: 7.96926262461442325e-02))
        let s23 = SIMD4<Double>(repeating: -4.68175413425420735e-03)
            .addingProduct(f2, SIMD4<Double>(repeating: 1.60441166614094230e-04))
        let s45 = SIMD4<Double>(repeating: -3.59870295097351049e-06)
            .addingProduct(f2, SIMD4<Double>(repeating: 5.64222536916352820e-08))
        let ps = s01.addingProduct(f4, s23).addingProduct(f8, s45)
        let sinTail = (f * halfPiLo).addingProduct(f3, ps)
        let sinR = sinTail.addingProduct(f, halfPiHi)

        let c01 = SIMD4<Double>(repeating: -1.23370055013616975e+00)
            .addingProduct(f2, SIMD4<Double>(repeating: 2.53669507901047808e-01))
        let c23 = SIMD4<Double>(repeating: -2.08634807633407728e-02)
            .addingProduct(f2, SIMD4<Double>(repeating: 9.19260274546844654e-04))
        let c45 = SIMD4<Double>(repeating: -2.52020390280291777e-05)
            .addingProduct(f2, SIMD4<Double>(repeating: 4.71067840550522707e-07))
        let c6 = SIMD4<Double>(repeating: -6.32939634496742380e-09)
        let pc = c01.addingProduct(f4, c23).addingProduct(f8, c45.addingProduct(f4, c6))
        let cosR = SIMD4<Double>(repeating: 1.0).addingProduct(f2, pc)
        return (sinR, cosR)
    }

    // MARK: - Cold Paths (|x| >= 2^50 / 2^51, +/-Infinity, NaN)

    @usableFromInline
    @inline(never)
    static func sinpiCold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = absBits .< 0x4320_0000_0000_0000
        let safeX = x.replacing(with: 0.0, where: .!isFast)
        var out = sinpiFast(safeX)
        for lane in 0..<4 where !isFast[lane] {
            let v = x[lane]
            if !v.isFinite {
                out[lane] = v - v
            } else if Swift.abs(v) >= 0x1.0p53 {
                out[lane] = v * 0.0
            } else {
                out[lane] = sincospiLargeExact(v).0
            }
        }
        return out
    }

    @usableFromInline
    @inline(never)
    static func cospiCold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = absBits .< 0x4320_0000_0000_0000
        let safeX = x.replacing(with: 0.0, where: .!isFast)
        var out = cospiFast(safeX)
        for lane in 0..<4 where !isFast[lane] {
            let v = x[lane]
            if !v.isFinite {
                out[lane] = v - v
            } else if Swift.abs(v) >= 0x1.0p53 {
                out[lane] = 1.0
            } else {
                out[lane] = sincospiLargeExact(v).1
            }
        }
        return out
    }

    @usableFromInline
    @inline(never)
    static func sincospiCold(_ x: SIMD4<Double>) -> (sin: SIMD4<Double>, cos: SIMD4<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = absBits .< 0x4310_0000_0000_0000
        let safeX = x.replacing(with: 0.0, where: .!isFast)
        var (sinOut, cosOut) = sincospiFast(safeX)
        for lane in 0..<4 where !isFast[lane] {
            let v = x[lane]
            if !v.isFinite {
                let nan = v - v
                sinOut[lane] = nan
                cosOut[lane] = nan
            } else if Swift.abs(v) >= 0x1.0p53 {
                sinOut[lane] = v * 0.0
                cosOut[lane] = 1.0
            } else {
                let (s, c) = sincospiLargeExact(v)
                sinOut[lane] = s
                cosOut[lane] = c
            }
        }
        return (sinOut, cosOut)
    }

    @usableFromInline
    @inline(never)
    static func tanpiCold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = absBits .< 0x4310_0000_0000_0000
        let safeX = x.replacing(with: 0.0, where: .!isFast)
        var out = tanpiFast(safeX)
        for lane in 0..<4 where !isFast[lane] {
            let v = x[lane]
            if !v.isFinite {
                out[lane] = v - v
            } else if Swift.abs(v) >= 0x1.0p53 {
                out[lane] = v * 0.0
            } else {
                out[lane] = tanpiLargeExact(v)
            }
        }
        return out
    }

    private static func sincospiLargeExact(_ v: Double) -> (Double, Double) {
        let y = v * 2.0
        let qF = y.rounded(.toNearestOrAwayFromZero)
        let q = Int64(qF)
        let f = y - qF
        let (sinV, cosV) = evalPiQuarterSinCos(SIMD4<Double>(repeating: f))
        let swap = (q & 1) != 0
        let rawS = swap ? cosV[0] : sinV[0]
        let rawC = swap ? sinV[0] : cosV[0]
        let sSign = UInt64(bitPattern: (q & 2) << 62)
        let cSign = UInt64(bitPattern: ((q &+ 1) & 2) << 62)
        let s = Double(bitPattern: rawS.bitPattern ^ sSign)
        let c = Double(bitPattern: rawC.bitPattern ^ cSign)
        return (s == 0.0 ? v * 0.0 : s, c == 0.0 ? 0.0 : c)
    }

    private static func tanpiLargeExact(_ v: Double) -> Double {
        let y = v * 2.0
        let qF = y.rounded(.toNearestOrAwayFromZero)
        let q = Int64(qF)
        let f = y - qF
        let isOdd = (q & 1) != 0
        if f == 0.0 {
            let qSign = UInt64(bitPattern: (q & 2) << 62)
            if isOdd {
                return Double(bitPattern: 0x7FF0_0000_0000_0000 ^ qSign)
            }
            let xSign = v.bitPattern & 0x8000_0000_0000_0000
            return Double(bitPattern: xSign ^ qSign)
        }
        let (sinV, cosV) = evalPiQuarterSinCos(SIMD4<Double>(repeating: f))
        return isOdd ? (-cosV[0] / sinV[0]) : (sinV[0] / cosV[0])
    }
}
