// MARK: - Deterministic SplitMix64 PRNG

/// Deterministic SplitMix64 generator for reproducible multi-million-point audits and invariant sweeps.
public struct DeterministicSplitMix64: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public mutating func nextUInt64() -> UInt64 {
        self.state &+= 0x9E37_79B9_7F4A_7C15
        var z = self.state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func nextUnitDouble() -> Double {
        Double(self.nextUInt64() >> 11) * 0x1.0p-53
    }

    public mutating func nextSignedUnitDouble() -> Double {
        self.nextUnitDouble() * 2.0 - 1.0
    }

    public mutating func nextSignificand() -> Double {
        1.0 + Double(self.nextUInt64() >> 12) * 0x1.0p-52
    }

    public mutating func nextFiniteDouble(exponent exp: Int) -> Double {
        if exp < -1022 {
            let subBit = Swift.max(0, Swift.min(51, exp + 1074))
            let lead = UInt64(1) << subBit
            return Double(bitPattern: lead | (self.nextUInt64() & (lead - 1)))
        }
        return Double(sign: .plus, exponent: exp, significand: self.nextSignificand())
    }

    public mutating func nextExponentDouble(minExp: Int, maxExp: Int, signed: Bool) -> Double {
        let span = UInt64(maxExp - minExp + 1)
        let exp = minExp + Int(self.nextUInt64() % span)
        let magnitude = self.nextFiniteDouble(exponent: exp)
        if signed, (self.nextUInt64() & 1) != 0 {
            return -magnitude
        }
        return magnitude
    }
}
