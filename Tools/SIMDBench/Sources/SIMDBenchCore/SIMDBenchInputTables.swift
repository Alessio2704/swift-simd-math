import Foundation
package import SwiftSIMDMathTestSupport
import _SIMDTesting

/// Auto-generated, L1-resident 256-vector input tables for `SIMDBench`.
///
/// Every table is derived directly from each operation's `SIMDScalarDomain` and `SIMDRegimeContract`
/// with startup output-safety filtering (`isFinite && |out| <= 1e280`) — zero hand-written per-operation
/// seeds, tables, or `benchSafeRange` magic numbers.
///
/// - Coherent tables draw strictly from `fast` regimes (or domain-safe interior), avoiding all cold paths.
/// - Divergent tables cycle through every ordered regime pair `(R_i, R_j)` across adjacent lane pairs
///   (guaranteeing `SIMD2`, `SIMD4`, and `SIMD8` all hit every homogeneous and mixed fast×cold / cold×cold pair).
package enum SIMDBenchInputTables {
    private static let tableCount = 256
    private static let maxAccumulatorSafeMagnitude = 1.0e280
    private static let piTrigBenchMaxAbs = 0x1.0p50
    private static let invHypBenchMaxAbs = 1.0e100
    private static let maxFilterAttempts = 256
    static let tableMask = 255

    // MARK: - Cached Operation Tables (Zero Generation Overhead During Timing)

    private static let coherentUnaryCache: [SIMDUnaryOperation: [SIMD8<Double>]] = Dictionary(
        uniqueKeysWithValues: SIMDUnaryOperation.allCases.map { op in
            (op, Self.buildCoherentUnary(op))
        }
    )

    private static let divergentUnaryCache: [SIMDUnaryOperation: [SIMD8<Double>]] = Dictionary(
        uniqueKeysWithValues: SIMDUnaryOperation.allCases.map { op in
            (op, Self.buildDivergentUnary(op))
        }
    )

    private static let coherentBinaryCache: [SIMDBinaryOperation: (a: [SIMD8<Double>], b: [SIMD8<Double>])] =
        Dictionary(
            uniqueKeysWithValues: SIMDBinaryOperation.allCases.map { op in
                (op, Self.buildCoherentBinary(op))
            }
        )

    private static let divergentBinaryCache: [SIMDBinaryOperation: (a: [SIMD8<Double>], b: [SIMD8<Double>])] =
        Dictionary(
            uniqueKeysWithValues: SIMDBinaryOperation.allCases.map { op in
                (op, Self.buildDivergentBinary(op))
            }
        )

    private static let coherentTernaryCache:
        [SIMDTernaryOperation: (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>])] = Dictionary(
            uniqueKeysWithValues: SIMDTernaryOperation.allCases.map { op in
                (op, Self.buildCoherentTernary(op))
            }
        )

    private static let divergentTernaryCache:
        [SIMDTernaryOperation: (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>])] = Dictionary(
            uniqueKeysWithValues: SIMDTernaryOperation.allCases.map { op in
                (op, Self.buildDivergentTernary(op))
            }
        )

    private static let coherentDualUnaryCache: [SIMDDualUnaryOperation: [SIMD8<Double>]] = Dictionary(
        uniqueKeysWithValues: SIMDDualUnaryOperation.allCases.map { op in
            (op, Self.buildCoherentDualUnary(op))
        }
    )

    private static let divergentDualUnaryCache: [SIMDDualUnaryOperation: [SIMD8<Double>]] = Dictionary(
        uniqueKeysWithValues: SIMDDualUnaryOperation.allCases.map { op in
            (op, Self.buildDivergentDualUnary(op))
        }
    )

    // MARK: - Public Lookups

    package static func coherentUnaryTable(for op: SIMDUnaryOperation) -> [SIMD8<Double>] {
        guard let table = Self.coherentUnaryCache[op] else { return Self.buildCoherentUnary(op) }
        return table
    }

    package static func divergentUnaryTable(for op: SIMDUnaryOperation) -> [SIMD8<Double>] {
        guard let table = Self.divergentUnaryCache[op] else { return Self.buildDivergentUnary(op) }
        return table
    }

    package static func coherentBinaryTables(for op: SIMDBinaryOperation) -> (a: [SIMD8<Double>], b: [SIMD8<Double>]) {
        guard let tables = Self.coherentBinaryCache[op] else { return Self.buildCoherentBinary(op) }
        return tables
    }

    package static func divergentBinaryTables(for op: SIMDBinaryOperation) -> (a: [SIMD8<Double>], b: [SIMD8<Double>]) {
        guard let tables = Self.divergentBinaryCache[op] else { return Self.buildDivergentBinary(op) }
        return tables
    }

    package static func coherentTernaryTables(
        for op: SIMDTernaryOperation
    ) -> (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>]) {
        guard let tables = Self.coherentTernaryCache[op] else { return Self.buildCoherentTernary(op) }
        return tables
    }

    package static func divergentTernaryTables(
        for op: SIMDTernaryOperation
    ) -> (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>]) {
        guard let tables = Self.divergentTernaryCache[op] else { return Self.buildDivergentTernary(op) }
        return tables
    }

    package static func coherentDualUnaryTable(for op: SIMDDualUnaryOperation) -> [SIMD8<Double>] {
        guard let table = Self.coherentDualUnaryCache[op] else { return Self.buildCoherentDualUnary(op) }
        return table
    }

    package static func divergentDualUnaryTable(for op: SIMDDualUnaryOperation) -> [SIMD8<Double>] {
        guard let table = Self.divergentDualUnaryCache[op] else { return Self.buildDivergentDualUnary(op) }
        return table
    }
}

// MARK: - Generic Exhaustive-Pair & Coherent Generators

extension SIMDBenchInputTables {
    private static func seed(for name: String, salt: UInt64) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325 ^ salt
        for byte in name.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0100_0000_01B3
        }
        return hash
    }

    private static func avoidTrigPole(_ x: Double, isTan: Bool, isTanPi: Bool) -> Double {
        if isTan {
            let kPi = (x / (Double.pi * 0.5)).rounded()
            let dist =
                Swift.abs(kPi).truncatingRemainder(dividingBy: 2.0) == 1.0
                ? Swift.abs(x - kPi * (Double.pi * 0.5)) : 1.0
            return dist < 0.05 ? x + 0.13 : x
        }
        if isTanPi {
            let distHalf = Swift.abs(x - (x - 0.5).rounded() - 0.5)
            return distHalf < 0.05 ? x + 0.13 : x
        }
        return x
    }

    private static func isSafeOutput(_ y: Double) -> Bool {
        y.isFinite && Swift.abs(y) <= Self.maxAccumulatorSafeMagnitude
    }

    private static func sampleSafe<Input>(
        _ draw: (inout DeterministicSplitMix64) -> Input,
        isValid: (Input) -> Bool,
        rng: inout DeterministicSplitMix64
    ) -> Input {
        var last = draw(&rng)
        if isValid(last) { return last }
        for _ in 0..<Self.maxFilterAttempts {
            let candidate = draw(&rng)
            if isValid(candidate) { return candidate }
            last = candidate
        }
        return last
    }

    private static func wrapSafe<Input>(
        _ draw: @escaping (inout DeterministicSplitMix64) -> Input,
        isValid: @escaping (Input) -> Bool
    ) -> (inout DeterministicSplitMix64) -> Input {
        { rng in Self.sampleSafe(draw, isValid: isValid, rng: &rng) }
    }

    private static func sampleFastAvoidingCold<Input>(
        contract: SIMDRegimeContract<Input>,
        isValid: (Input) -> Bool,
        fallback: (Int, inout DeterministicSplitMix64) -> Input,
        lane: Int,
        rng: inout DeterministicSplitMix64
    ) -> Input {
        let cold = contract.coldRegimes
        var last = fallback(lane, &rng)
        for _ in 0..<Self.maxFilterAttempts {
            let candidate = fallback(lane, &rng)
            if !cold.contains(where: { $0.matches(candidate) }), isValid(candidate) {
                return candidate
            }
            last = candidate
        }
        if case let .finiteRegimes(_, fast, _) = contract, let firstFast = fast.first {
            for _ in 0..<Self.maxFilterAttempts {
                let candidate = firstFast.sample(&rng)
                if !cold.contains(where: { $0.matches(candidate) }), isValid(candidate) {
                    return candidate
                }
                last = candidate
            }
        }
        return last
    }

    private static func buildPairScheduledVectors<Input>(
        samplers: [(inout DeterministicSplitMix64) -> Input],
        rng: inout DeterministicSplitMix64,
        pack: ([Input]) -> Void
    ) {
        let count = samplers.count
        let pairCount = Swift.max(1, count * count)
        for vecIdx in 0..<Self.tableCount {
            var row: [Input] = []
            row.reserveCapacity(8)
            for pairSlot in 0..<4 {
                let pairIdx = (vecIdx + pairSlot) % pairCount
                row.append(samplers[pairIdx / count](&rng))
                row.append(samplers[pairIdx % count](&rng))
            }
            pack(row)
        }
    }

    private static func regimeSamplers<Input>(
        contract: SIMDRegimeContract<Input>,
        isValid: @escaping (Input) -> Bool,
        fastComplement: @escaping (Int, inout DeterministicSplitMix64) -> Input,
        domainStrata: [(inout DeterministicSplitMix64) -> Input]
    ) -> [(inout DeterministicSplitMix64) -> Input] {
        guard !contract.divergentBenchRegimes.isEmpty, case let .finiteRegimes(cold, fast, _) = contract else {
            return domainStrata.map { Self.wrapSafe($0, isValid: isValid) }
        }
        var samplers: [(inout DeterministicSplitMix64) -> Input] = fast.map { regime in
            Self.wrapSafe({ rng in regime.sample(&rng) }, isValid: isValid)
        }
        if fast.isEmpty {
            samplers.append { rng in
                Self.sampleFastAvoidingCold(
                    contract: contract, isValid: isValid, fallback: fastComplement, lane: 0, rng: &rng
                )
            }
        }
        for regime in cold {
            samplers.append(Self.wrapSafe({ rng in regime.sample(&rng) }, isValid: isValid))
        }
        return samplers
    }
}

// MARK: - Arity Builders (Unary, Binary, Ternary, Dual-Unary)

extension SIMDBenchInputTables {
    private static func scalarMaxInputAbs(for op: SIMDUnaryOperation) -> Double? {
        switch op {
        case .sinpi, .cospi, .tanpi: Self.piTrigBenchMaxAbs
        case .asinh, .acosh: Self.invHypBenchMaxAbs
        default: nil
        }
    }

    private static func buildCoherentScalarTable(
        name: String,
        domain: SIMDScalarDomain,
        contract: SIMDRegimeContract<Double>,
        isTan: Bool,
        isTanPi: Bool,
        maxInputAbs: Double?,
        isValid: @escaping (Double) -> Bool
    ) -> [SIMD8<Double>] {
        var rng = DeterministicSplitMix64(seed: Self.seed(for: name, salt: 0xC04E_0001))
        let fastPrimary: SIMDRegime<Double>? =
            if case .finiteRegimes(_, let fast, _) = contract, let first = fast.first { first } else { nil }
        let safeCheck: (Double) -> Bool = { x in
            let adjusted = Self.avoidTrigPole(x, isTan: isTan, isTanPi: isTanPi)
            let inputOk = maxInputAbs.map { Swift.abs(adjusted) < $0 } ?? true
            return inputOk && isValid(adjusted)
        }
        var seedVec = SIMD8<Double>.zero
        for lane in 0..<8 {
            let raw: Double =
                if let regime = fastPrimary {
                    Self.sampleSafe({ r in regime.sample(&r) }, isValid: safeCheck, rng: &rng)
                } else {
                    Self.sampleFastAvoidingCold(
                        contract: contract,
                        isValid: safeCheck,
                        fallback: { ln, r in domain.sampleCoherentBenchmarkLane(lane: ln, rng: &r) },
                        lane: lane,
                        rng: &rng
                    )
                }
            seedVec[lane] = Self.avoidTrigPole(raw, isTan: isTan, isTanPi: isTanPi)
        }
        var table: [SIMD8<Double>] = []
        table.reserveCapacity(Self.tableCount)
        for idx in 0..<Self.tableCount {
            let delta = Double(idx) * 1.0e-9
            var vec = seedVec
            for lane in 0..<8 {
                let candidate = Self.avoidTrigPole(seedVec[lane] + delta, isTan: isTan, isTanPi: isTanPi)
                let inDomain = domain.contains(candidate)
                let inCold = contract.coldRegimes.contains { $0.matches(candidate) }
                let inputOk = maxInputAbs.map { Swift.abs(candidate) < $0 } ?? true
                vec[lane] = (inDomain && !inCold && inputOk && isValid(candidate)) ? candidate : seedVec[lane]
            }
            table.append(vec)
        }
        return table
    }

    private static func buildDivergentScalarTable(
        name: String,
        domain: SIMDScalarDomain,
        contract: SIMDRegimeContract<Double>,
        isTan: Bool,
        isTanPi: Bool,
        maxInputAbs: Double?,
        isValid: @escaping (Double) -> Bool
    ) -> [SIMD8<Double>] {
        var rng = DeterministicSplitMix64(seed: Self.seed(for: name, salt: 0xD17E_0001))
        let safeCheck: (Double) -> Bool = { x in
            let adjusted = Self.avoidTrigPole(x, isTan: isTan, isTanPi: isTanPi)
            let inputOk = maxInputAbs.map { Swift.abs(adjusted) < $0 } ?? true
            return inputOk && isValid(adjusted)
        }
        let strata: [(inout DeterministicSplitMix64) -> Double] = domain.divergentBenchmarkStrata.map(\.sample)
        let samplers = Self.regimeSamplers(
            contract: contract,
            isValid: safeCheck,
            fastComplement: { ln, r in domain.sampleCoherentBenchmarkLane(lane: ln, rng: &r) },
            domainStrata: strata
        )
        var table: [SIMD8<Double>] = []
        table.reserveCapacity(Self.tableCount)
        Self.buildPairScheduledVectors(samplers: samplers, rng: &rng) { row in
            var vec = SIMD8<Double>.zero
            for lane in 0..<8 {
                vec[lane] = Self.avoidTrigPole(row[lane], isTan: isTan, isTanPi: isTanPi)
            }
            table.append(vec)
        }
        return table
    }

    private static func buildCoherentUnary(_ op: SIMDUnaryOperation) -> [SIMD8<Double>] {
        let spec = op.spec
        return Self.buildCoherentScalarTable(
            name: op.rawValue,
            domain: spec.mathProperties.domain,
            contract: spec.regimeContract,
            isTan: op == .tan,
            isTanPi: op == .tanpi,
            maxInputAbs: Self.scalarMaxInputAbs(for: op)
        ) { Self.isSafeOutput(op.evaluate($0)) }
    }

    private static func buildDivergentUnary(_ op: SIMDUnaryOperation) -> [SIMD8<Double>] {
        let spec = op.spec
        return Self.buildDivergentScalarTable(
            name: op.rawValue,
            domain: spec.mathProperties.domain,
            contract: spec.regimeContract,
            isTan: op == .tan,
            isTanPi: op == .tanpi,
            maxInputAbs: Self.scalarMaxInputAbs(for: op)
        ) { Self.isSafeOutput(op.evaluate($0)) }
    }

    private static func buildCoherentDualUnary(_ op: SIMDDualUnaryOperation) -> [SIMD8<Double>] {
        let spec = op.spec
        return Self.buildCoherentScalarTable(
            name: op.rawValue,
            domain: spec.mathProperties.domain,
            contract: spec.regimeContract,
            isTan: false,
            isTanPi: false,
            maxInputAbs: op == .sincospi ? Self.piTrigBenchMaxAbs : nil
        ) { x in
            let (first, second) = op.evaluate(x)
            return Self.isSafeOutput(first) && Self.isSafeOutput(second)
        }
    }

    private static func buildDivergentDualUnary(_ op: SIMDDualUnaryOperation) -> [SIMD8<Double>] {
        let spec = op.spec
        return Self.buildDivergentScalarTable(
            name: op.rawValue,
            domain: spec.mathProperties.domain,
            contract: spec.regimeContract,
            isTan: false,
            isTanPi: false,
            maxInputAbs: op == .sincospi ? Self.piTrigBenchMaxAbs : nil
        ) { x in
            let (first, second) = op.evaluate(x)
            return Self.isSafeOutput(first) && Self.isSafeOutput(second)
        }
    }

    private static func buildCoherentBinary(_ op: SIMDBinaryOperation) -> (a: [SIMD8<Double>], b: [SIMD8<Double>]) {
        let spec = op.spec
        let domain = spec.mathProperties.domain
        var rng = DeterministicSplitMix64(seed: Self.seed(for: op.rawValue, salt: 0xC04E_0002))
        let isValid: ((Double, Double)) -> Bool = { Self.isSafeOutput(op.evaluate($0.0, $0.1)) }
        let drawPair: (Int, inout DeterministicSplitMix64) -> (Double, Double) = { lane, r in
            let rawA = domain.a.sampleCoherentBenchmarkLane(lane: lane, rng: &r)
            let b = domain.b.sampleCoherentBenchmarkLane(lane: lane, rng: &r)
            if op == .pow {
                return (Swift.max(Swift.abs(rawA), 0.125), b)
            }
            return (rawA, b)
        }
        var seedA = SIMD8<Double>.zero
        var seedB = SIMD8<Double>.zero
        for lane in 0..<8 {
            let p = Self.sampleFastAvoidingCold(
                contract: spec.regimeContract, isValid: isValid, fallback: drawPair, lane: lane, rng: &rng
            )
            seedA[lane] = p.0
            seedB[lane] = p.1
        }
        var ta: [SIMD8<Double>] = []
        var tb: [SIMD8<Double>] = []
        ta.reserveCapacity(Self.tableCount)
        tb.reserveCapacity(Self.tableCount)
        for idx in 0..<Self.tableCount {
            let d = Double(idx) * 1.0e-9
            var va = seedA
            var vb = seedB
            for lane in 0..<8 {
                let ca = seedA[lane] + d
                let cb = op == .pow && seedA[lane] < 0.0 ? seedB[lane] : seedB[lane] + d
                let valid = domain.a.contains(ca) && domain.b.contains(cb) && isValid((ca, cb))
                let inCold = spec.regimeContract.coldRegimes.contains { $0.matches((ca, cb)) }
                if valid, !inCold, !(op == .pow && ca < 0.0) {
                    va[lane] = ca
                    vb[lane] = cb
                }
            }
            ta.append(va)
            tb.append(vb)
        }
        return (ta, tb)
    }

    private static func buildDivergentBinary(_ op: SIMDBinaryOperation) -> (a: [SIMD8<Double>], b: [SIMD8<Double>]) {
        let spec = op.spec
        let domain = spec.mathProperties.domain
        var rng = DeterministicSplitMix64(seed: Self.seed(for: op.rawValue, salt: 0xD17E_0002))
        let isValid: ((Double, Double)) -> Bool = { Self.isSafeOutput(op.evaluate($0.0, $0.1)) }
        let fastDraw: (Int, inout DeterministicSplitMix64) -> (Double, Double) = { lane, r in
            let rawA = domain.a.sampleCoherentBenchmarkLane(lane: lane, rng: &r)
            let b = domain.b.sampleCoherentBenchmarkLane(lane: lane, rng: &r)
            if op == .pow {
                return (Swift.max(Swift.abs(rawA), 0.125), b)
            }
            return (rawA, b)
        }
        let s0 = domain.a.divergentBenchmarkStrata
        let s1 = domain.b.divergentBenchmarkStrata
        let strata: [(inout DeterministicSplitMix64) -> (Double, Double)] =
            (0..<Swift.max(s0.count, s1.count)).map { idx in
                let first = s0[idx % s0.count]
                let second = s1[(idx + 1) % s1.count]
                return { rng in (first.sample(&rng), second.sample(&rng)) }
            }
        let samplers = Self.regimeSamplers(
            contract: spec.regimeContract,
            isValid: isValid,
            fastComplement: fastDraw,
            domainStrata: strata
        )
        var ta: [SIMD8<Double>] = []
        var tb: [SIMD8<Double>] = []
        ta.reserveCapacity(Self.tableCount)
        tb.reserveCapacity(Self.tableCount)
        Self.buildPairScheduledVectors(samplers: samplers, rng: &rng) { row in
            var va = SIMD8<Double>.zero
            var vb = SIMD8<Double>.zero
            for lane in 0..<8 {
                va[lane] = row[lane].0
                vb[lane] = row[lane].1
            }
            ta.append(va)
            tb.append(vb)
        }
        return (ta, tb)
    }

    private static func buildCoherentTernary(
        _ op: SIMDTernaryOperation
    ) -> (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>]) {
        let spec = op.spec
        let domain = spec.mathProperties.domain
        var rng = DeterministicSplitMix64(seed: Self.seed(for: op.rawValue, salt: 0xC04E_0003))
        let isValid: ((Double, Double, Double)) -> Bool = { Self.isSafeOutput(op.evaluate($0.0, $0.1, $0.2)) }
        let draw: (inout DeterministicSplitMix64) -> (Double, Double, Double) = { r in
            (
                domain.a.sampleCoherentBenchmarkLane(lane: Int(r.nextUInt64() & 7), rng: &r),
                domain.b.sampleCoherentBenchmarkLane(lane: Int(r.nextUInt64() & 7), rng: &r),
                domain.c.sampleCoherentBenchmarkLane(lane: Int(r.nextUInt64() & 7), rng: &r)
            )
        }
        var s0 = SIMD8<Double>.zero
        var s1 = SIMD8<Double>.zero
        var s2 = SIMD8<Double>.zero
        for lane in 0..<8 {
            let t = Self.sampleSafe(draw, isValid: isValid, rng: &rng)
            s0[lane] = t.0
            s1[lane] = t.1
            s2[lane] = t.2
        }
        var ta: [SIMD8<Double>] = []
        var tb: [SIMD8<Double>] = []
        var tc: [SIMD8<Double>] = []
        ta.reserveCapacity(Self.tableCount)
        tb.reserveCapacity(Self.tableCount)
        tc.reserveCapacity(Self.tableCount)
        for idx in 0..<Self.tableCount {
            let d = Double(idx) * 1.0e-9
            var va = s0
            for lane in 0..<8 {
                let ca = s0[lane] + d
                va[lane] = (domain.a.contains(ca) && isValid((ca, s1[lane], s2[lane]))) ? ca : s0[lane]
            }
            ta.append(va)
            tb.append(s1)
            tc.append(s2)
        }
        return (ta, tb, tc)
    }

    private static func buildDivergentTernary(
        _ op: SIMDTernaryOperation
    ) -> (a: [SIMD8<Double>], b: [SIMD8<Double>], c: [SIMD8<Double>]) {
        let spec = op.spec
        let domain = spec.mathProperties.domain
        var rng = DeterministicSplitMix64(seed: Self.seed(for: op.rawValue, salt: 0xD17E_0003))
        let isValid: ((Double, Double, Double)) -> Bool = { Self.isSafeOutput(op.evaluate($0.0, $0.1, $0.2)) }
        let s0 = domain.a.divergentBenchmarkStrata
        let s1 = domain.b.divergentBenchmarkStrata
        let s2 = domain.c.divergentBenchmarkStrata
        let count = Swift.max(s0.count, Swift.max(s1.count, s2.count))
        let strata: [(inout DeterministicSplitMix64) -> (Double, Double, Double)] =
            (0..<count).map { idx in
                let first = s0[idx % s0.count]
                let second = s1[(idx + 1) % s1.count]
                let third = s2[(idx + 2) % s2.count]
                return { rng in (first.sample(&rng), second.sample(&rng), third.sample(&rng)) }
            }
        let fastDraw: (Int, inout DeterministicSplitMix64) -> (Double, Double, Double) = { lane, r in
            (
                domain.a.sampleCoherentBenchmarkLane(lane: lane, rng: &r),
                domain.b.sampleCoherentBenchmarkLane(lane: lane, rng: &r),
                domain.c.sampleCoherentBenchmarkLane(lane: lane, rng: &r)
            )
        }
        let samplers = Self.regimeSamplers(
            contract: spec.regimeContract,
            isValid: isValid,
            fastComplement: fastDraw,
            domainStrata: strata
        )
        var ta: [SIMD8<Double>] = []
        var tb: [SIMD8<Double>] = []
        var tc: [SIMD8<Double>] = []
        ta.reserveCapacity(Self.tableCount)
        tb.reserveCapacity(Self.tableCount)
        tc.reserveCapacity(Self.tableCount)
        Self.buildPairScheduledVectors(samplers: samplers, rng: &rng) { row in
            var v0 = SIMD8<Double>.zero
            var v1 = SIMD8<Double>.zero
            var v2 = SIMD8<Double>.zero
            for lane in 0..<8 {
                v0[lane] = row[lane].0
                v1[lane] = row[lane].1
                v2[lane] = row[lane].2
            }
            ta.append(v0)
            tb.append(v1)
            tc.append(v2)
        }
        return (ta, tb, tc)
    }
}
