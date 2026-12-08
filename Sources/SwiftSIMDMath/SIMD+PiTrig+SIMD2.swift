// MARK: - SIMD2 Pi-Scaled Trig: Native 2-Lane sincospi Kernel

extension SIMDMath {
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
}
