// MARK: - SIMD Tangent Math: tan (<= 2 ULP, Cody-Waite + 1280-Bit Payne-Hanek)

extension SIMDMath {
    /// Evaluates IEEE-754 `tan(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD2<Double>) -> SIMD2<Double> {
        tan(SIMD4<Double>(lowHalf: x, highHalf: x)).lowHalf
    }

    /// Evaluates IEEE-754 `tan(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any((absBits &- 1) .>= 0x411F_FFFF_FFFF_FFFF)) {
            return tanCold(x)
        }
        return tanFast(x)
    }

    /// Evaluates IEEE-754 `tan(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: tan(x.lowHalf), highHalf: tan(x.highHalf))
    }

    // MARK: - Fast FMA Cody-Waite & Estrin r*cot(r) Kernel

    @inlinable
    @inline(__always)
    static func tanFast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let invHalfPi = SIMD4<Double>(repeating: 6.36619772367581382e-01)
        let halfPi1 = SIMD4<Double>(repeating: 1.57079632679489656e+00)
        let halfPi2 = SIMD4<Double>(repeating: 6.12323399573676604e-17)
        let halfPi3 = SIMD4<Double>(repeating: -1.49738490485916983e-33)

        let q = (x * invHalfPi).rounded(.toNearestOrAwayFromZero)
        let r = x.addingProduct(-q, halfPi1).addingProduct(-q, halfPi2).addingProduct(-q, halfPi3)

        let u = r * r
        let u2 = u * u
        let u4 = u2 * u2
        let p01 = SIMD4<Double>(repeating: -3.33333333333333315e-01)
            .addingProduct(u, SIMD4<Double>(repeating: -2.22222222222223792e-02))
        let p23 = SIMD4<Double>(repeating: -2.11640211639373479e-03)
            .addingProduct(u, SIMD4<Double>(repeating: -2.11640211813618619e-04))
        let p45 = SIMD4<Double>(repeating: -2.13777973369386974e-05)
            .addingProduct(u, SIMD4<Double>(repeating: -2.16441520973364275e-06))
        let p67 = SIMD4<Double>(repeating: -2.19219640324982525e-07)
            .addingProduct(u, SIMD4<Double>(repeating: -2.23039397371981415e-08))
        let p89 = SIMD4<Double>(repeating: -2.13117846969655881e-09)
            .addingProduct(u, SIMD4<Double>(repeating: -3.14084100006416884e-10))
        let q03 = p01.addingProduct(u2, p23)
        let q47 = p45.addingProduct(u2, p67)
        let qPoly = q03.addingProduct(u4, q47.addingProduct(u4, p89))
        let denR = SIMD4<Double>(repeating: 1.0).addingProduct(u, qPoly)

        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD4<Int64>.self)
        let isOdd = (qInt & SIMD4<Int64>(repeating: 1)) .!= .zero

        let num = r.replacing(with: -denR, where: isOdd)
        let den = denR.replacing(with: r, where: isOdd)
        return num / den
    }

    // MARK: - Cold Path (Zero, Infinity, NaN, and 1280-Bit Payne-Hanek for |x| >= 2^19)

    @usableFromInline
    @inline(never)
    static func tanCold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = (absBits &- 1) .< 0x411F_FFFF_FFFF_FFFF
        let safeX = x.replacing(with: SIMD4<Double>(repeating: 1.0), where: .!isFast)
        var out = tanFast(safeX)

        for lane in 0..<4 where !isFast[lane] {
            out[lane] = tanColdScalar(x[lane])
        }
        return out
    }

    private static func tanColdScalar(_ x: Double) -> Double {
        if x == 0.0 {
            return x
        }
        if !x.isFinite {
            return x - x
        }
        let (r, rLo, q) = payneHanekReduceHiLo(x)
        let r2 = r * r
        var ps = -7.58669711770691831e-13
        ps = (1.60585316189861469e-10).addingProduct(r2, ps)
        ps = (-2.50521062324475780e-08).addingProduct(r2, ps)
        ps = (2.75573192193391672e-06).addingProduct(r2, ps)
        ps = (-1.98412698412650653e-04).addingProduct(r2, ps)
        ps = (8.33333333333333148e-03).addingProduct(r2, ps)
        ps = (-1.66666666666666657e-01).addingProduct(r2, ps)
        let sinTerm = (r * r2) * ps
        let sHi0 = r + sinTerm
        let sLo0 = (r - sHi0) + sinTerm

        var pc = -1.13679986540224937e-11
        pc = (2.08758867380470521e-09).addingProduct(r2, pc)
        pc = (-2.75573155663418950e-07).addingProduct(r2, pc)
        pc = (2.48015872936934593e-05).addingProduct(r2, pc)
        pc = (-1.38888888888807752e-03).addingProduct(r2, pc)
        pc = (4.16666666666666366e-02).addingProduct(r2, pc)
        pc = (-5.00000000000000000e-01).addingProduct(r2, pc)
        let cosTerm = r2 * pc
        let cHi0 = 1.0 + cosTerm
        let cLo0 = (1.0 - cHi0) + cosTerm

        let sLo = sLo0.addingProduct(rLo, cHi0)
        let sHi = sHi0 + sLo
        let sRem = (sHi0 - sHi) + sLo

        let cLo = cLo0.addingProduct(-rLo, sHi0)
        let cHi = cHi0 + cLo
        let cRem = (cHi0 - cHi) + cLo

        let (numHi, numLo, denHi, denLo) =
            (q & 1) == 0 ? (sHi, sRem, cHi, cRem) : (-cHi, -cRem, sHi, sRem)
        let quotient = numHi / denHi
        let residual = numHi.addingProduct(-quotient, denHi) + numLo.addingProduct(-quotient, denLo)
        return quotient + residual / denHi
    }
}
