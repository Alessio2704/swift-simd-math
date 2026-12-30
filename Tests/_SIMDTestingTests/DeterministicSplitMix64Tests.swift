import Testing
import _SIMDTesting

@Suite("DeterministicSplitMix64: Reproducibility & IEEE-754 Sampling Bounds")
struct DeterministicSplitMix64Tests {
    @Test("DeterministicSplitMix64 is reproducible and stays within declared numeric bounds")
    func verifySplitMix64ReproducibilityAndBounds() {
        var rngA = DeterministicSplitMix64(seed: 0xDEAD_BEEF_1234_5678)
        var rngB = DeterministicSplitMix64(seed: 0xDEAD_BEEF_1234_5678)

        for _ in 0..<256 {
            #expect(rngA.nextUInt64() == rngB.nextUInt64())
            let unit = rngA.nextUnitDouble()
            #expect(unit >= 0.0 && unit < 1.0)
            let signedUnit = rngA.nextSignedUnitDouble()
            #expect(signedUnit >= -1.0 && signedUnit < 1.0)
            _ = rngB.nextUnitDouble()
            _ = rngB.nextSignedUnitDouble()
        }
    }

    @Test("nextSignificand stays strictly within [1.0, 2.0)")
    func verifyNextSignificandBounds() {
        var rng = DeterministicSplitMix64(seed: 0xCAFE_BABE_0001_0002)
        for _ in 0..<256 {
            let sig = rng.nextSignificand()
            #expect(sig >= 1.0 && sig < 2.0 && sig.isFinite)
        }
    }

    @Test("nextFiniteDouble hits every exact subnormal and normal binary exponent")
    func verifyNextFiniteDoubleExponents() {
        var rng = DeterministicSplitMix64(seed: 0x1357_9BDF_2468_ACE0)
        for exp in -1074...(-1023) {
            for _ in 0..<8 {
                let val = rng.nextFiniteDouble(exponent: exp)
                #expect(val.isSubnormal && val > 0.0)
                let leadingBit = 63 - val.bitPattern.leadingZeroBitCount
                #expect(leadingBit == exp + 1074, "Expected subnormal lead bit \(exp + 1074), got \(leadingBit)")
            }
        }
        for exp in -1022...1023 {
            let val = rng.nextFiniteDouble(exponent: exp)
            #expect(val.isNormal && val > 0.0 && val.exponent == exp)
        }
    }

    @Test("nextExponentDouble respects exponent bounds and signed flag")
    func verifyNextExponentDoubleBoundsAndSign() {
        var rng = DeterministicSplitMix64(seed: 0x243F_6A88_85A3_08D3)
        var sawSubnormal = false
        var sawNormal = false
        for _ in 0..<512 {
            let val = rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false)
            #expect(val.isFinite && val > 0.0)
            if val.isSubnormal { sawSubnormal = true }
            if val.isNormal { sawNormal = true }
        }
        #expect(sawSubnormal && sawNormal)

        var sawPositive = false
        var sawNegative = false
        for _ in 0..<512 {
            let val = rng.nextExponentDouble(minExp: -20, maxExp: 20, signed: true)
            #expect(val.isFinite && val.exponent >= -20 && val.exponent <= 20)
            if val > 0.0 { sawPositive = true }
            if val < 0.0 { sawNegative = true }
        }
        #expect(sawPositive && sawNegative)
    }
}
