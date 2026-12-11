// MARK: - Shared PRNG & Stratified ULP Neighborhood Utilities

/// Deterministic SplitMix64 generator for reproducible multi-million-point audits and invariant sweeps.
public struct DeterministicSplitMix64: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func nextUnitDouble() -> Double {
        Double(nextUInt64() >> 11) * 0x1.0p-53
    }

    public mutating func nextSignedUnitDouble() -> Double {
        nextUnitDouble() * 2.0 - 1.0
    }

    public mutating func nextSignificand() -> Double {
        1.0 + Double(nextUInt64() >> 12) * 0x1.0p-52
    }

    public mutating func nextFiniteDouble(exponent exp: Int) -> Double {
        if exp < -1022 {
            let subBit = Swift.max(0, Swift.min(51, exp + 1074))
            let lead = UInt64(1) << subBit
            return Double(bitPattern: lead | (nextUInt64() & (lead - 1)))
        }
        return Double(sign: .plus, exponent: exp, significand: nextSignificand())
    }

    public mutating func nextExponentDouble(minExp: Int, maxExp: Int, signed: Bool) -> Double {
        let span = UInt64(maxExp - minExp + 1)
        let exp = minExp + Int(nextUInt64() % span)
        let magnitude = nextFiniteDouble(exponent: exp)
        if signed, (nextUInt64() & 1) != 0 {
            return -magnitude
        }
        return magnitude
    }
}

/// Shared critical anchors and ULP neighborhood generators for both `SwiftSIMDMathTests` and `Tools/MPFRAudit`.
public enum SIMDDomainSamplers: Sendable {
    /// Kahan's hardest Binary64 near-multiples of `pi/2` plus extreme magnitudes up to `greatestFiniteMagnitude`.
    public static let trigCriticalAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e200, -1.0e100, -1.0e22,
        -Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        -524_288.0.nextUp, -524_288.0, -524_288.0.nextDown,
        -Double.pi * 2.0, -Double.pi, -Double.pi * 0.5, -Double.pi * 0.25,
        -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
        Double.pi * 0.25, Double.pi * 0.5, Double.pi, Double.pi * 2.0,
        524_288.0.nextDown, 524_288.0, 524_288.0.nextUp,
        Double(bitPattern: 0x4164_5525_B1B6_F85C),
        7.43570781478630000e+13, 2.14112296674652000e+14,
        5.92078722874239300e+15, 6.13489952541704500e+15,
        Double(bitPattern: 0x43CE_3957_08F0_5C22),
        Double(bitPattern: 0x4679_397E_307C_D3AA),
        5.319372648326541e+255,
        Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        Double(bitPattern: 0x7506_AC5B_262C_A1FF),
        Double(bitPattern: 0x7FE9_21FB_5444_2D18),
        1.0e22, 1.0e100, 1.0e200, 1.0e300, Double.greatestFiniteMagnitude
    ]

    public static let piTrigCriticalAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
        -0x1.0p52 + 0.5, -2.5, -1.5, -1.0, -0.5, -0.25, -Double.leastNonzeroMagnitude,
        -0.0, 0.0, Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.5,
        0x1.0p50.nextDown, 0x1.0p50, 0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0,
        0x1.0p53, Double.greatestFiniteMagnitude
    ]

    public static func denseULPWindow(around center: Double, radius: Int = 16) -> [Double] {
        guard center.isFinite else { return [center] }
        var values: [Double] = [center]
        values.reserveCapacity(radius * 2 + 1)
        var up = center
        var down = center
        for _ in 0..<radius {
            up = up.nextUp
            down = down.nextDown
            if up.isFinite { values.append(up) }
            if down.isFinite { values.append(down) }
        }
        return values
    }

    public static func anchorULPNeighborhood(
        around center: Double,
        denseRadius: Int = 8,
        includePrimeStrides: Bool
    ) -> [Double] {
        var values = Self.denseULPWindow(around: center, radius: denseRadius)
        guard includePrimeStrides, center.isFinite else { return values }

        let maxOrdered = Int64(Double.greatestFiniteMagnitude.bitPattern)
        let centerOrdered: Int64 =
            center < 0.0
            ? -Int64(center.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)
            : Int64(center.bitPattern & 0x7FFF_FFFF_FFFF_FFFF)

        func doubleFromOrdered(_ ord: Int64) -> Double {
            let clamped = Swift.min(Swift.max(ord, -maxOrdered), maxOrdered)
            if clamped < 0 {
                return Double(bitPattern: UInt64(-clamped) | 0x8000_0000_0000_0000)
            }
            return Double(bitPattern: UInt64(clamped))
        }

        if denseRadius < 32 {
            for offset in Int64(denseRadius + 1)...Int64(32) {
                values.append(doubleFromOrdered(centerOrdered + offset))
                values.append(doubleFromOrdered(centerOrdered - offset))
            }
        }
        for step in stride(from: Int64(93), through: Int64(24_576), by: 61) {
            values.append(doubleFromOrdered(centerOrdered + step))
            values.append(doubleFromOrdered(centerOrdered - step))
        }
        return values
    }
}
