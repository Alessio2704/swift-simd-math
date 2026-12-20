import SwiftSIMDMath
import Testing

@Suite("SIMDMath Error-Free Transformations (EFT) Invariants")
struct SIMDMathErrorFreeTransformsTests {
    private static let scalarPairs: [(Double, Double)] = [
        (1.0 + 0x1.0p-27, 1.0 + 0x1.0p-26),
        (Double.pi, Double.pi),
        (Double.pi, -0.5772156649015329),
        (1.0, 0x1.0p-53),
        (1.0, -0x1.0p-53),
        (1.0 + 0x1.0p-52, 0x1.0p-53),
        (-1.0, 0.5),
        (0.0, 0x1.0p-100),
        (0x1.0p100, 0x1.0p-100),
        (0x1.0p-100, 0x1.0p100),
        (1.2345678901234567, -1.2345678901234565),
        (0x1.8p+52, 0.375),
        (0.375, 0x1.8p+52),
        (-1.0, 0x1.0p-52)
    ]

    @Test("twoProd matches IEEE-754 product + exact FMA residual for Double and SIMD2<Double>")
    func verifyTwoProd() {
        for (a, b) in Self.scalarPairs {
            let (hi, lo) = SIMDMath.twoProd(a, b)
            #expect(hi.bitPattern == (a * b).bitPattern)
            #expect((hi + lo).bitPattern == hi.bitPattern)
            #expect(lo.bitPattern == (-hi).addingProduct(a, b).bitPattern)

            let va = SIMD2<Double>(a, b)
            let vb = SIMD2<Double>(b, a)
            let (vHi, vLo) = SIMDMath.twoProd(va, vb)
            let (hi2, lo2) = SIMDMath.twoProd(b, a)
            #expect(vHi[0].bitPattern == hi.bitPattern)
            #expect(vLo[0].bitPattern == lo.bitPattern)
            #expect(vHi[1].bitPattern == hi2.bitPattern)
            #expect(vLo[1].bitPattern == lo2.bitPattern)
        }

        // Exact known rounding tail: (1 + 2^-27) * (1 + 2^-26) = 1 + 2^-26 + 2^-27 + 2^-53
        let (hi, lo) = SIMDMath.twoProd(1.0 + 0x1.0p-27, 1.0 + 0x1.0p-26)
        #expect(hi == 1.0 + 0x1.0p-26 + 0x1.0p-27)
        #expect(lo == 0x1.0p-53)
    }

    @Test("fastTwoSum is exact for |a| >= |b| and a == 0 on Double and SIMD2<Double>")
    func verifyFastTwoSum() {
        for (a, b) in Self.scalarPairs where a == 0.0 || abs(a) >= abs(b) {
            let (hi, lo) = SIMDMath.fastTwoSum(a, b)
            let (kHi, kLo) = SIMDMath.twoSum(a, b)
            #expect(hi.bitPattern == (a + b).bitPattern)
            #expect(hi.bitPattern == kHi.bitPattern)
            #expect(lo.bitPattern == kLo.bitPattern)
            #expect((hi + lo).bitPattern == hi.bitPattern)

            let (vHi, vLo) = SIMDMath.fastTwoSum(SIMD2<Double>(a, -a), SIMD2<Double>(b, -b))
            let (nHi, nLo) = SIMDMath.fastTwoSum(-a, -b)
            #expect(vHi[0].bitPattern == hi.bitPattern)
            #expect(vLo[0].bitPattern == lo.bitPattern)
            #expect(vHi[1].bitPattern == nHi.bitPattern)
            #expect(vLo[1].bitPattern == nLo.bitPattern)
        }

        let (hi, lo) = SIMDMath.fastTwoSum(1.0, 0x1.0p-53)
        #expect(hi == 1.0)
        #expect(lo == 0x1.0p-53)
    }

    @Test("twoSum is bit-identically commutative and exact for arbitrary magnitudes")
    func verifyTwoSum() {
        for (a, b) in Self.scalarPairs {
            let (hi1, lo1) = SIMDMath.twoSum(a, b)
            let (hi2, lo2) = SIMDMath.twoSum(b, a)
            #expect(hi1.bitPattern == (a + b).bitPattern)
            #expect(hi1.bitPattern == hi2.bitPattern)
            #expect(lo1.bitPattern == lo2.bitPattern)
            #expect((hi1 + lo1).bitPattern == hi1.bitPattern)

            let (vHi, vLo) = SIMDMath.twoSum(SIMD2<Double>(a, b), SIMD2<Double>(b, a))
            #expect(vHi[0].bitPattern == hi1.bitPattern)
            #expect(vLo[0].bitPattern == lo1.bitPattern)
            #expect(vHi[1].bitPattern == hi2.bitPattern)
            #expect(vLo[1].bitPattern == lo2.bitPattern)
        }

        let (hi, lo) = SIMDMath.twoSum(0x1.0p-100, 1.0)
        #expect(hi == 1.0)
        #expect(lo == 0x1.0p-100)
    }

    @Test("twoDiff matches twoSum(a, -b) bit-identically on Double and SIMD2<Double>")
    func verifyTwoDiff() {
        for (a, b) in Self.scalarPairs {
            let (dHi, dLo) = SIMDMath.twoDiff(a, b)
            let (sHi, sLo) = SIMDMath.twoSum(a, -b)
            #expect(dHi.bitPattern == (a - b).bitPattern)
            #expect(dHi.bitPattern == sHi.bitPattern)
            #expect(dLo.bitPattern == sLo.bitPattern)
            #expect((dHi + dLo).bitPattern == dHi.bitPattern)

            let (vHi, vLo) = SIMDMath.twoDiff(SIMD2<Double>(a, b), SIMD2<Double>(b, a))
            let (rHi, rLo) = SIMDMath.twoDiff(b, a)
            #expect(vHi[0].bitPattern == dHi.bitPattern)
            #expect(vLo[0].bitPattern == dLo.bitPattern)
            #expect(vHi[1].bitPattern == rHi.bitPattern)
            #expect(vLo[1].bitPattern == rLo.bitPattern)
        }
    }
}
