import Foundation

enum SIMDBenchDivergentTables {
    private static let tableCount = 1024
    static let tableMask = 1023

    private struct SplitMix64 {
        private var state: UInt64

        init(seed: UInt64) {
            state = seed
        }

        mutating func nextUInt64() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        mutating func nextUnit() -> Double {
            Double(nextUInt64() >> 11) * (1.0 / 9_007_199_254_740_992.0)
        }

        mutating func nextUniform(_ lo: Double, _ hi: Double) -> Double {
            lo + (hi - lo) * nextUnit()
        }

        mutating func nextSigned(_ mag: Double) -> Double {
            (nextUInt64() & 1) == 0 ? nextUniform(0.0, mag) : -nextUniform(0.0, mag)
        }

        mutating func nextLogUniform(_ lo: Double, _ hi: Double) -> Double {
            Foundation.exp(nextUniform(Foundation.log(lo), Foundation.log(hi)))
        }
    }

    private static func buildTable(seed: UInt64, laneGen: (inout SplitMix64, Int) -> Double) -> [SIMD8<Double>] {
        var rng = SplitMix64(seed: seed)
        var table: [SIMD8<Double>] = []
        table.reserveCapacity(tableCount)
        for idx in 0..<tableCount {
            var v = SIMD8<Double>.zero
            for lane in 0..<8 {
                v[lane] = laneGen(&rng, idx &* 8 &+ lane)
            }
            table.append(v)
        }
        return table
    }

    static let expTable: [SIMD8<Double>] = buildTable(seed: 0x1111_2222_3333_4444) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: rng.nextSigned(0.25)
        case 1: rng.nextSigned(4.0)
        case 2: rng.nextSigned(25.0)
        default: rng.nextSigned(100.0)
        }
    }

    static let logTable: [SIMD8<Double>] = buildTable(seed: 0x2222_3333_4444_5555) { rng, _ in
        switch rng.nextUInt64() % 3 {
        case 0: rng.nextUniform(0.5, 2.0)
        case 1: rng.nextLogUniform(1.0e-6, 1.0e6)
        default: rng.nextLogUniform(1.0e-100, 1.0e100)
        }
    }

    static let unitSignedTable: [SIMD8<Double>] = buildTable(seed: 0x3333_4444_5555_6666) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: return rng.nextSigned(1.0e-4)
        case 1: return rng.nextSigned(0.25)

        case 2:
            return rng.nextSigned(0.85)

        default:
            let sign = (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
            return sign * rng.nextUniform(0.85, 0.9999)
        }
    }

    static let trigTable: [SIMD8<Double>] = buildTable(seed: 0x4444_5555_6666_7777) { rng, _ in
        let raw: Double =
            switch rng.nextUInt64() & 3 {
            case 0: rng.nextSigned(0.78)
            case 1: rng.nextSigned(10.0)
            case 2: rng.nextSigned(1.0e4)
            default: rng.nextSigned(1.0e5)
            }
        // Keep lanes clear of half-integer poles (tanpi) and odd pi/2 multiples (tan).
        let distHalf = Swift.abs(raw - (raw - 0.5).rounded() - 0.5)
        let kPi = (raw / (.pi * 0.5)).rounded()
        let distPiHalf =
            Swift.abs(kPi).truncatingRemainder(dividingBy: 2.0) == 1.0
            ? Swift.abs(raw - kPi * (.pi * 0.5)) : 1.0
        if distHalf < 0.05 || distPiHalf < 0.05 {
            return raw + 0.13
        }
        return raw
    }

    static let acoshTable: [SIMD8<Double>] = buildTable(seed: 0x5555_6666_7777_8888) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: rng.nextUniform(1.0001, 1.5)
        case 1: rng.nextUniform(1.5, 10.0)
        case 2: rng.nextLogUniform(10.0, 1.0e4)
        default: rng.nextLogUniform(1.0e4, 1.0e10)
        }
    }

    static let erfTable: [SIMD8<Double>] = buildTable(seed: 0x6666_7777_8888_9999) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: return rng.nextSigned(0.85)
        case 1: return rng.nextSigned(4.0)

        case 2:
            let sign = (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
            return sign * rng.nextUniform(4.0, 12.0)

        default: return rng.nextUniform(12.0, 26.8)
        }
    }

    static let gammaTable: [SIMD8<Double>] = buildTable(seed: 0x7777_8888_9999_AAAA) { rng, _ in
        switch rng.nextUInt64() % 5 {
        case 0:
            let k = Double((rng.nextUInt64() % 4) + 1)
            return -(k - rng.nextUniform(0.12, 0.88))

        case 1: return rng.nextUniform(0.15, 1.0)
        case 2: return rng.nextUniform(1.0, 3.0)
        case 3: return rng.nextUniform(3.0, 12.0)
        default: return rng.nextUniform(12.0, 100.0)
        }
    }

    static let powBaseTable: [SIMD8<Double>] = buildTable(seed: 0x8888_9999_AAAA_BBBB) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: rng.nextUniform(0.05, 0.95)
        case 1: rng.nextUniform(0.95, 1.05)
        case 2: rng.nextUniform(1.05, 8.0)
        default: rng.nextUniform(8.0, 50.0)
        }
    }

    static let powExpTable: [SIMD8<Double>] = buildTable(seed: 0x9999_AAAA_BBBB_CCCC) { rng, _ in
        rng.nextSigned(8.0)
    }

    static let binaryBTable: [SIMD8<Double>] = buildTable(seed: 0xAAAA_BBBB_CCCC_DDDD) { rng, _ in
        rng.nextSigned(50.0)
    }

    static let ternaryLoTable: [SIMD8<Double>] = buildTable(seed: 0xBBBB_CCCC_DDDD_EEEE) { rng, _ in
        rng.nextUniform(-10.0, 0.0)
    }

    static let ternaryHiTable: [SIMD8<Double>] = buildTable(seed: 0xCCCC_DDDD_EEEE_FFFF) { rng, i in
        ternaryLoTable[i >> 3][i & 7] + rng.nextUniform(1.0, 20.0)
    }

    static let ternaryTTable: [SIMD8<Double>] = buildTable(seed: 0xDDDD_EEEE_FFFF_0000) { rng, _ in
        rng.nextUnit()
    }

    static func coherentTable(from initV: SIMD8<Double>) -> [SIMD8<Double>] {
        var table: [SIMD8<Double>] = []
        table.reserveCapacity(tableCount)
        for idx in 0..<tableCount {
            table.append(initV + SIMD8<Double>(repeating: Double(idx) * 1.0e-9))
        }
        return table
    }

    static func constantTable(from value: SIMD8<Double>) -> [SIMD8<Double>] {
        [SIMD8<Double>](repeating: value, count: tableCount)
    }

    static func flatten(_ table: [SIMD8<Double>]) -> [Double] {
        var flat: [Double] = []
        flat.reserveCapacity(table.count * 8)
        for v in table {
            for lane in 0..<8 {
                flat.append(v[lane])
            }
        }
        return flat
    }
}
