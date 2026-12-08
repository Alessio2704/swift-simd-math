// MARK: - SIMD2 Inverse Trig: Native 2-Lane atan2 Kernel

extension SIMDMath {
    @inlinable
    @inline(__always)
    static func atan2Fast(_ y: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> {
        let ySign = unsafeBitCast(y, to: SIMD2<UInt64>.self) & 0x8000_0000_0000_0000
        let xNeg = x .< .zero
        let ay = Self.abs(y)
        let ax = Self.abs(x)

        let swap = ay .> ax
        let hi = Self.max(ax, ay)
        let lo = Self.min(ax, ay)
        let useShift = lo .> hi * SIMD2<Double>(repeating: 4.14213562373095049e-01)

        let num = lo.replacing(with: lo - hi, where: useShift)
        let den = hi.replacing(with: lo + hi, where: useShift)
        let poly = atanReducedPoly(num / den)

        let negPoly = swap .!= xNeg
        let signedPoly = poly.replacing(with: -poly, where: negPoly)

        var offHi = SIMD2<Double>.zero.replacing(with: SIMD2<Double>(repeating: 3.14159265358979312e+00), where: xNeg)
        var offLo = SIMD2<Double>.zero.replacing(with: SIMD2<Double>(repeating: 1.22464679914735321e-16), where: xNeg)
        offHi = offHi.replacing(with: SIMD2<Double>(repeating: 1.57079632679489656e+00), where: swap)
        offLo = offLo.replacing(with: SIMD2<Double>(repeating: 6.12323399573676604e-17), where: swap)

        let shiftHi = SIMD2<Double>(repeating: 7.85398163397448279e-01)
            .replacing(with: SIMD2<Double>(repeating: 2.35619449019234484e+00), where: xNeg)
        let shiftLo = SIMD2<Double>(repeating: 3.06161699786838302e-17)
            .replacing(with: SIMD2<Double>(repeating: 9.18485099360514844e-17), where: xNeg)
        offHi = offHi.replacing(with: shiftHi, where: useShift)
        offLo = offLo.replacing(with: shiftLo, where: useShift)

        let mag = offHi + (signedPoly + offLo)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | ySign, to: SIMD2<Double>.self)
    }

    /// Evaluates `atan(z)` on `|z| <= sqrt(2) - 1` (`< 6e-18` relative error).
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

    @usableFromInline
    @inline(never)
    static func atan2Cold(_ y: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> {
        let yAbs = unsafeBitCast(y, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let xAbs = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let minNormal: UInt64 = 0x0010_0000_0000_0000
        let fastSpan: UInt64 = 0x7FC0_0000_0000_0000
        let isFast = ((yAbs &- minNormal) .< fastSpan) .& ((xAbs &- minNormal) .< fastSpan)
        var out = SIMD2<Double>.zero
        if any(isFast) {
            let safeY = y.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isFast)
            let safeX = x.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isFast)
            out = atan2Fast(safeY, safeX)
        }
        for lane in 0..<2 where !isFast[lane] {
            out[lane] = atan2ColdScalar(y[lane], x[lane])
        }
        return out
    }
}
