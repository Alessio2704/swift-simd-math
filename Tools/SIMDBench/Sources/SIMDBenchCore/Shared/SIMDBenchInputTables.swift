import Foundation
package import SwiftSIMDMathTestSupport

/// L1-resident 1,024-vector input tables for `SIMDBench`.
///
/// - `*Seed`: single starting `SIMD8<Double>` vectors expanded by `coherentTable(from:)` with `+ idx * 1e-9`
///   perturbations for `.coherent` fast-path sweeps.
/// - `*Table`: pre-built 1,024-vector arrays generated via `DeterministicSplitMix64` where each lane independently
///   samples multiple numerical regimes (including every finite cold path) for `.divergent` mixed-path benchmarks.
package enum SIMDBenchInputTables {
    private static let tableCount = 1024
    static let tableMask = 1023

    // MARK: - Coherent Mode Starting Vectors (*Seed)

    private static let boundedSignedSeed = SIMD8<Double>(-8.5, -3.2, -0.7, 0.1, 0.9, 2.4, 5.1, 11.3)
    private static let positiveRealSeed = SIMD8<Double>(0.01, 0.3, 0.9, 1.3, 1.7, 4.2, 18.5, 250.0)
    private static let trigPoleSafeSeed = SIMD8<Double>(-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5)
    private static let unitIntervalSeed = SIMD8<Double>(0.05, 0.18, 0.31, 0.44, 0.57, 0.69, 0.82, 0.94)
    private static let powBaseSeed = SIMD8<Double>(0.25, 0.7, 1.3, 2.1, 3.5, 5.0, 8.2, 14.0)
    private static let powExpSeed = SIMD8<Double>(-2.3, -0.5, 0.25, 0.5, 1.5, 2.0, 2.5, 3.0)
    private static let binaryRhsSeed = SIMD8<Double>(-4.0, 1.0, -1.0, 0.5, -0.5, 3.0, -2.0, 8.0)
    private static let openUnitSignedSeed = SIMD8<Double>(-0.92, -0.63, -0.31, -0.08, 0.12, 0.37, 0.68, 0.91)
    private static let aboveOneSeed = SIMD8<Double>(1.05, 1.3, 1.8, 2.7, 4.5, 9.2, 24.0, 110.0)
    private static let erfSeed = SIMD8<Double>(-2.6, -1.3, -0.5, -0.1, 0.2, 0.6, 1.4, 2.9)
    private static let gammaPoleSafeSeed = SIMD8<Double>(0.7, 1.2, 1.8, 2.6, 3.9, 5.4, 7.2, 12.5)
    private static let rangeLoSeed = SIMD8<Double>(repeating: -3.0)
    private static let rangeHiSeed = SIMD8<Double>(repeating: 4.0)

    private static func nextSign(_ rng: inout DeterministicSplitMix64) -> Double {
        (rng.nextUInt64() & 1) == 0 ? 1.0 : -1.0
    }

    private static func nextUniform(_ rng: inout DeterministicSplitMix64, _ lo: Double, _ hi: Double) -> Double {
        lo + (hi - lo) * rng.nextUnitDouble()
    }

    private static func nextSigned(_ rng: inout DeterministicSplitMix64, _ mag: Double) -> Double {
        Self.nextSign(&rng) * Self.nextUniform(&rng, 0.0, mag)
    }

    private static func nextLogUniform(_ rng: inout DeterministicSplitMix64, _ lo: Double, _ hi: Double) -> Double {
        Foundation.exp(Self.nextUniform(&rng, Foundation.log(lo), Foundation.log(hi)))
    }

    private static func nextSubnormal(_ rng: inout DeterministicSplitMix64) -> Double {
        rng.nextFiniteDouble(exponent: -1023 - Int(rng.nextUInt64() % 50))
    }

    private static func buildDivergentTable(
        _ rngSeed: UInt64,
        laneGen: (inout DeterministicSplitMix64, Int) -> Double
    ) -> [SIMD8<Double>] {
        var rng = DeterministicSplitMix64(seed: rngSeed)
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

    // MARK: - Coherent Table Builder

    private static func coherentTable(from initV: SIMD8<Double>) -> [SIMD8<Double>] {
        var table: [SIMD8<Double>] = []
        table.reserveCapacity(tableCount)
        for idx in 0..<tableCount {
            table.append(initV + SIMD8<Double>(repeating: Double(idx) * 1.0e-9))
        }
        return table
    }
}

// MARK: - Divergent Mode 1,024-Vector Tables (*Table)

extension SIMDBenchInputTables {
    private static let boundedSignedTable: [SIMD8<Double>] = Self.buildDivergentTable(0x1111_2222_3333_4444) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 25.0)
        default: Self.nextSigned(&rng, 100.0)
        }
    }

    private static let expColdTable: [SIMD8<Double>] = Self.buildDivergentTable(0x1212_2323_3434_4545) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 25.0)
        default: Self.nextUniform(&rng, -745.0, -708.0)
        }
    }

    private static let exp2Table: [SIMD8<Double>] = Self.buildDivergentTable(0x1313_2424_3535_4646) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 25.0)
        default: Self.nextUniform(&rng, -1074.0, -1022.0)
        }
    }

    private static let exp10Table: [SIMD8<Double>] = Self.buildDivergentTable(0x1414_2525_3636_4747) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 25.0)
        default: Self.nextUniform(&rng, -323.0, -307.0)
        }
    }

    private static let tanhTable: [SIMD8<Double>] = Self.buildDivergentTable(0x1515_2626_3737_4848) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 25.0)
        default: Self.nextSign(&rng) * Self.nextUniform(&rng, 352.0, 1000.0)
        }
    }

    private static let asinhTable: [SIMD8<Double>] = Self.buildDivergentTable(0x1616_2727_3838_4949) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 100.0)
        default: Self.nextSign(&rng) * Self.nextLogUniform(&rng, 3.0e8, 1.0e12)
        }
    }

    private static let cbrtTable: [SIMD8<Double>] = Self.buildDivergentTable(0x1717_2828_3939_4A4A) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.25)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSigned(&rng, 100.0)
        default: Self.nextSign(&rng) * Self.nextSubnormal(&rng)
        }
    }

    private static let positiveRealTable: [SIMD8<Double>] = Self.buildDivergentTable(0x2222_3333_4444_5555) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextUniform(&rng, 0.5, 2.0)
        case 1: Self.nextLogUniform(&rng, 1.0e-6, 1.0e6)
        case 2: Self.nextLogUniform(&rng, 1.0e-100, 1.0e100)
        default: Self.nextSubnormal(&rng)
        }
    }

    private static let openUnitSignedTable: [SIMD8<Double>] = Self.buildDivergentTable(
        0x3333_4444_5555_6666
    ) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 1.0e-4)
        case 1: Self.nextSigned(&rng, 0.25)
        case 2: Self.nextSigned(&rng, 0.85)
        default: Self.nextSign(&rng) * Self.nextUniform(&rng, 0.85, 0.9999)
        }
    }

    private static let trigPoleSafeTable: [SIMD8<Double>] = Self.buildDivergentTable(0x4444_5555_6666_7777) { rng, _ in
        let raw: Double =
            switch rng.nextUInt64() & 3 {
            case 0: Self.nextSigned(&rng, 0.78)
            case 1: Self.nextSigned(&rng, 10.0)
            case 2: Self.nextSigned(&rng, 1.0e4)
            default: Self.nextSign(&rng) * Self.nextLogUniform(&rng, 1.35e8, 2.0e9)
            }
        let kPi = (raw / (.pi * 0.5)).rounded()
        let distPiHalf =
            Swift.abs(kPi).truncatingRemainder(dividingBy: 2.0) == 1.0
            ? Swift.abs(raw - kPi * (.pi * 0.5)) : 1.0
        return distPiHalf < 0.05 ? raw + 0.13 : raw
    }

    private static let piTrigPoleSafeTable: [SIMD8<Double>] = Self.buildDivergentTable(
        0x4545_5656_6767_7878
    ) { rng, _ in
        let bucket = rng.nextUInt64() & 3
        if bucket == 3 {
            // Use [2^53, 2^55] where every representable Binary64 value is an even integer:
            // SLEEF's cospi_u05/sincospi_u05 assumes |x| >= 2^52 is even (+1), which is wrong on
            // odd integers in [2^52, 2^53). Odd integers in [2^52, 2^53) are still MPFR-tested.
            return Self.nextSign(&rng) * Self.nextUniform(&rng, 0x1.0p53, 0x1.0p55).rounded(.down)
        }
        let raw: Double =
            switch bucket {
            case 0: Self.nextSigned(&rng, 0.78)
            case 1: Self.nextSigned(&rng, 10.0)
            default: Self.nextSigned(&rng, 1.0e4)
            }
        let distHalf = Swift.abs(raw - (raw - 0.5).rounded() - 0.5)
        return distHalf < 0.05 ? raw + 0.13 : raw
    }

    private static let aboveOneTable: [SIMD8<Double>] = Self.buildDivergentTable(0x5555_6666_7777_8888) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextUniform(&rng, 1.0001, 1.5)
        case 1: Self.nextUniform(&rng, 1.5, 10.0)
        case 2: Self.nextLogUniform(&rng, 10.0, 1.0e4)
        default: Self.nextLogUniform(&rng, 1.0e4, 1.0e10)
        }
    }

    private static let erfTable: [SIMD8<Double>] = Self.buildDivergentTable(0x6666_7777_8888_9999) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: Self.nextSigned(&rng, 0.85)
        case 1: Self.nextSigned(&rng, 4.0)
        case 2: Self.nextSign(&rng) * Self.nextUniform(&rng, 4.0, 12.0)
        default: Self.nextUniform(&rng, 12.0, 26.8)
        }
    }

    private static let gammaPoleSafeTable: [SIMD8<Double>] = Self.buildDivergentTable(0x7777_8888_9999_AAAA) { rng, _ in
        switch rng.nextUInt64() % 5 {
        case 0:
            let k = Double((rng.nextUInt64() % 4) + 1)
            return -(k - Self.nextUniform(&rng, 0.12, 0.88))

        case 1: return Self.nextUniform(&rng, 0.15, 1.0)
        case 2: return Self.nextUniform(&rng, 1.0, 3.0)
        case 3: return Self.nextUniform(&rng, 3.0, 12.0)
        default: return Self.nextUniform(&rng, 12.0, 100.0)
        }
    }

    private static let powBaseTable: [SIMD8<Double>] = Self.buildDivergentTable(0x8888_9999_AAAA_BBBB) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: return Self.nextUniform(&rng, 0.05, 0.95)
        case 1: return Self.nextUniform(&rng, 0.95, 1.05)
        case 2: return Self.nextUniform(&rng, 1.05, 50.0)

        default:
            if (rng.nextUInt64() & 1) == 0 {
                return Self.nextUniform(&rng, -50.0, -0.05)
            }
            return Self.nextSubnormal(&rng)
        }
    }

    private static let powExpTable: [SIMD8<Double>] = Self.buildDivergentTable(0x9999_AAAA_BBBB_CCCC) { rng, i in
        let base = powBaseTable[i >> 3][i & 7]
        if base < 0.0 {
            let k = Int(rng.nextUInt64() % 8) - 4
            return Double(k == 0 ? 1 : k)
        }
        if base < Double.leastNormalMagnitude {
            return Self.nextUniform(&rng, 0.1, 0.5)
        }
        if base < 0.5, (rng.nextUInt64() & 3) == 0 {
            return 1040.0 / (-Foundation.log2(base))
        }
        return Self.nextSigned(&rng, 8.0)
    }

    private static let atan2YTable: [SIMD8<Double>] = Self.buildDivergentTable(0x9A9A_ABAB_BCBC_CDCD) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: return Self.nextSigned(&rng, 0.78)
        case 1: return Self.nextSigned(&rng, 10.0)
        case 2: return Self.nextSigned(&rng, 1.0e4)

        default:
            let mag = (rng.nextUInt64() & 1) == 0 ? Self.nextSubnormal(&rng) : Self.nextUniform(&rng, 5.0e307, 1.0e308)
            return Self.nextSign(&rng) * mag
        }
    }

    private static let hypotXTable: [SIMD8<Double>] = Self.buildDivergentTable(0x9B9B_ACAC_BDBD_CECE) { rng, _ in
        switch rng.nextUInt64() & 3 {
        case 0: return Self.nextSigned(&rng, 0.25)
        case 1: return Self.nextSigned(&rng, 10.0)
        case 2: return Self.nextSigned(&rng, 100.0)

        default:
            let mag =
                (rng.nextUInt64() & 1) == 0
                ? Self.nextLogUniform(&rng, 1.0e-220, 1.0e-150) : Self.nextLogUniform(&rng, 1.0e155, 1.0e170)
            return Self.nextSign(&rng) * mag
        }
    }

    private static let hypotYTable: [SIMD8<Double>] = Self.buildDivergentTable(0x9C9C_ADAD_BEBE_CFCF) { rng, i in
        let ax = Swift.abs(hypotXTable[i >> 3][i & 7])
        if ax < 0x1.0p-450 {
            return Self.nextSign(&rng) * Self.nextLogUniform(&rng, 1.0e-220, 1.0e-150)
        }
        if ax >= 0x1.0p500 {
            return Self.nextSign(&rng) * Self.nextLogUniform(&rng, 1.0e155, 1.0e170)
        }
        return Self.nextSigned(&rng, 50.0)
    }

    private static let binaryRhsTable: [SIMD8<Double>] = Self.buildDivergentTable(0xAAAA_BBBB_CCCC_DDDD) { rng, _ in
        Self.nextSigned(&rng, 50.0)
    }

    private static let rangeLoTable: [SIMD8<Double>] = Self.buildDivergentTable(0xBBBB_CCCC_DDDD_EEEE) { rng, _ in
        Self.nextUniform(&rng, -10.0, 0.0)
    }

    private static let rangeHiTable: [SIMD8<Double>] = Self.buildDivergentTable(0xCCCC_DDDD_EEEE_FFFF) { rng, i in
        rangeLoTable[i >> 3][i & 7] + Self.nextUniform(&rng, 1.0, 20.0)
    }

    private static let unitIntervalTable: [SIMD8<Double>] = Self.buildDivergentTable(0xDDDD_EEEE_FFFF_0000) { rng, _ in
        rng.nextUnitDouble()
    }
}

// MARK: - Operation Table Lookups

extension SIMDBenchInputTables {
    package static func divergentUnaryTable(for op: SIMDUnaryOperation) -> [SIMD8<Double>] {
        switch op {
        case .exp, .expm1: Self.expColdTable
        case .exp2: Self.exp2Table
        case .exp10: Self.exp10Table
        case .log, .log2, .log10: Self.positiveRealTable
        case .log1p, .asin, .acos, .atanh: Self.openUnitSignedTable
        case .sin, .cos, .tan: Self.trigPoleSafeTable
        case .sinpi, .cospi, .tanpi: Self.piTrigPoleSafeTable
        case .atan, .abs, .sign, .fract, .sinh, .cosh: Self.boundedSignedTable
        case .cbrt: Self.cbrtTable
        case .tanh: Self.tanhTable
        case .asinh: Self.asinhTable
        case .acosh: Self.aboveOneTable
        case .erf, .erfc: Self.erfTable
        case .tgamma, .lgamma: Self.gammaPoleSafeTable
        }
    }

    package static func divergentBinaryTables(for op: SIMDBinaryOperation) -> (a: [SIMD8<Double>], b: [SIMD8<Double>]) {
        switch op {
        case .pow: (Self.powBaseTable, Self.powExpTable)
        case .atan2: (Self.atan2YTable, Self.binaryRhsTable)
        case .hypot: (Self.hypotXTable, Self.hypotYTable)

        case .min, .max, .minimum, .maximum, .step:
            (Self.boundedSignedTable, Self.binaryRhsTable)
        }
    }

    package static func divergentTernaryTables(
        for op: SIMDTernaryOperation
    ) -> (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>]) {
        switch op {
        case .clamp, .clampPropagating, .smoothstep:
            (
                Self.boundedSignedTable,
                Self.rangeLoTable,
                Self.rangeHiTable
            )

        case .mix:
            (
                Self.boundedSignedTable,
                Self.binaryRhsTable,
                Self.unitIntervalTable
            )
        }
    }

    package static func divergentDualUnaryTable(for op: SIMDDualUnaryOperation) -> [SIMD8<Double>] {
        switch op {
        case .sincos: Self.trigPoleSafeTable
        case .sincospi: Self.piTrigPoleSafeTable
        }
    }

    package static func coherentUnaryTable(for op: SIMDUnaryOperation) -> [SIMD8<Double>] {
        let seed: SIMD8<Double> =
            switch op {
            case .exp, .exp2, .exp10, .expm1, .atan, .abs, .cbrt, .sign, .fract, .sinh, .cosh, .tanh, .asinh:
                Self.boundedSignedSeed

            case .log, .log2, .log10: Self.positiveRealSeed
            case .log1p, .asin, .acos, .atanh: Self.openUnitSignedSeed
            case .sin, .cos, .tan, .sinpi, .cospi, .tanpi: Self.trigPoleSafeSeed
            case .acosh: Self.aboveOneSeed
            case .erf, .erfc: Self.erfSeed
            case .tgamma, .lgamma: Self.gammaPoleSafeSeed
            }
        return Self.coherentTable(from: seed)
    }

    package static func coherentBinaryTables(for op: SIMDBinaryOperation) -> (a: [SIMD8<Double>], b: [SIMD8<Double>]) {
        let (seedA, seedB): (SIMD8<Double>, SIMD8<Double>) =
            switch op {
            case .pow: (Self.powBaseSeed, Self.powExpSeed)
            case .atan2: (Self.trigPoleSafeSeed, Self.binaryRhsSeed)

            case .hypot, .min, .max, .minimum, .maximum, .step:
                (Self.boundedSignedSeed, Self.binaryRhsSeed)
            }
        return (Self.coherentTable(from: seedA), Self.coherentTable(from: seedB))
    }

    package static func coherentTernaryTables(
        for op: SIMDTernaryOperation
    ) -> (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>]) {
        let (seedA, seedB, seedC): (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) =
            switch op {
            case .clamp, .clampPropagating, .smoothstep:
                (
                    Self.boundedSignedSeed,
                    Self.rangeLoSeed,
                    Self.rangeHiSeed
                )

            case .mix:
                (
                    Self.boundedSignedSeed,
                    Self.binaryRhsSeed,
                    Self.unitIntervalSeed
                )
            }
        return (
            Self.coherentTable(from: seedA),
            Self.coherentTable(from: seedB),
            Self.coherentTable(from: seedC)
        )
    }

    package static func coherentDualUnaryTable(for op: SIMDDualUnaryOperation) -> [SIMD8<Double>] {
        switch op {
        case .sincos, .sincospi:
            Self.coherentTable(from: Self.trigPoleSafeSeed)
        }
    }
}
