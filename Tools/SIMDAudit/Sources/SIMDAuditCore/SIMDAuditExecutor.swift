import Foundation
public import SwiftSIMDMathTestSupport
package import _SIMDTesting

// MARK: - Generic Arity Input & Output Abstractions

package struct SIMDAuditQuarters<V2> {
    package let ll: V2
    package let lh: V2
    package let hl: V2
    package let hh: V2
}

package struct SIMDAuditRawBits {
    package let b0: UInt64
    package let b1: UInt64
    package let b2: UInt64
}

package protocol SIMDAuditInputKind: Sendable {
    associatedtype Scalar: Sendable
    associatedtype V2
    associatedtype V4
    associatedtype V8

    static var arity: Int { get }
    static func load8(_ items: ArraySlice<Scalar>, at base: Int) -> V8
    static func lane(_ v8: V8, at index: Int) -> Scalar
    static func halves(_ v8: V8) -> (V4, V4)
    static func quarters(_ v8: V8) -> SIMDAuditQuarters<V2>
    static func regimeKey(_ input: Scalar) -> Int
    static func rawBits(_ input: Scalar) -> SIMDAuditRawBits
    static func bitPatterns(_ input: Scalar) -> [UInt64]
    static func describe(_ input: Scalar) -> String
    static func isNegative(_ input: Scalar) -> Bool
}

package protocol SIMDAuditOutputKind: Sendable {
    associatedtype Scalar: Sendable
    associatedtype Expected: Sendable
    associatedtype V2
    associatedtype V4
    associatedtype V8

    static func lane(_ v8: V8, at index: Int) -> Scalar
    static func pack2(_ q: SIMDAuditQuarters<V2>) -> V8
    static func pack4(_ lo: V4, _ hi: V4) -> V8
    static func bitIdentical(_ lhs: Scalar, _ rhs: Scalar) -> Bool
    static func countLaneMismatches(_ lhs: V8, _ rhs: V8, lanes: Int) -> Int
    static func compare(actual: Scalar, expected: Scalar) -> (isSpecialMismatch: Bool, ulp: UInt64)
    static func matchesExpected(_ expected: Expected, actual: Scalar) -> Bool
    static func inNearZeroWindow(expected: Scalar, threshold: Double) -> Bool
    static func absError(actual: Scalar, expected: Scalar) -> Double
}

package struct SIMDAuditEvaluators<Input: SIMDAuditInputKind, Output: SIMDAuditOutputKind>: Sendable {
    package let eval1: @Sendable (Input.Scalar) -> Output.Scalar
    package let eval2: @Sendable (Input.V2) -> Output.V2
    package let eval4: @Sendable (Input.V4) -> Output.V4
    package let eval8: @Sendable (Input.V8) -> Output.V8

    package init(
        eval1: @escaping @Sendable (Input.Scalar) -> Output.Scalar,
        eval2: @escaping @Sendable (Input.V2) -> Output.V2,
        eval4: @escaping @Sendable (Input.V4) -> Output.V4,
        eval8: @escaping @Sendable (Input.V8) -> Output.V8
    ) {
        self.eval1 = eval1
        self.eval2 = eval2
        self.eval4 = eval4
        self.eval8 = eval8
    }
}

package typealias SIMDUnaryAuditEvaluators = SIMDAuditEvaluators<UnaryAuditInput, SingleAuditOutput>
package typealias SIMDBinaryAuditEvaluators = SIMDAuditEvaluators<BinaryAuditInput, SingleAuditOutput>
package typealias SIMDTernaryAuditEvaluators = SIMDAuditEvaluators<TernaryAuditInput, SingleAuditOutput>
package typealias SIMDDualUnaryAuditEvaluators = SIMDAuditEvaluators<UnaryAuditInput, DualAuditOutput>

// MARK: - Concrete Input Kinds (Unary, Binary, Ternary)

@inline(__always)
private func loadLaneSIMD8<Element>(
    _ items: ArraySlice<Element>,
    at base: Int,
    extract: (Element) -> Double
) -> SIMD8<Double> {
    if base + 8 <= items.endIndex {
        return SIMD8(
            extract(items[base]), extract(items[base + 1]),
            extract(items[base + 2]), extract(items[base + 3]),
            extract(items[base + 4]), extract(items[base + 5]),
            extract(items[base + 6]), extract(items[base + 7])
        )
    }
    let start = items.startIndex
    let count = items.count
    let rel = base - start
    return SIMD8(
        extract(items[start + rel % count]), extract(items[start + (rel + 1) % count]),
        extract(items[start + (rel + 2) % count]), extract(items[start + (rel + 3) % count]),
        extract(items[start + (rel + 4) % count]), extract(items[start + (rel + 5) % count]),
        extract(items[start + (rel + 6) % count]), extract(items[start + (rel + 7) % count])
    )
}

package enum UnaryAuditInput: SIMDAuditInputKind {
    package typealias Scalar = Double
    package typealias V2 = SIMD2<Double>
    package typealias V4 = SIMD4<Double>
    package typealias V8 = SIMD8<Double>

    package static let arity = 1

    @inline(__always)
    package static func load8(_ items: ArraySlice<Double>, at base: Int) -> SIMD8<Double> {
        loadLaneSIMD8(items, at: base) { $0 }
    }

    @inline(__always)
    package static func lane(_ v8: SIMD8<Double>, at index: Int) -> Double { v8[index] }

    @inline(__always)
    package static func halves(_ v8: SIMD8<Double>) -> (SIMD4<Double>, SIMD4<Double>) {
        (v8.lowHalf, v8.highHalf)
    }

    @inline(__always)
    package static func quarters(_ v8: SIMD8<Double>) -> SIMDAuditQuarters<SIMD2<Double>> {
        SIMDAuditQuarters(
            ll: v8.lowHalf.lowHalf, lh: v8.lowHalf.highHalf, hl: v8.highHalf.lowHalf, hh: v8.highHalf.highHalf)
    }

    @inline(__always)
    package static func regimeKey(_ input: Double) -> Int {
        SIMDAuditRegimeWorstTracker.unaryRegimeKey(input.bitPattern)
    }

    @inline(__always)
    package static func rawBits(_ input: Double) -> SIMDAuditRawBits {
        SIMDAuditRawBits(b0: input.bitPattern, b1: 0, b2: 0)
    }

    @inline(__always)
    package static func bitPatterns(_ input: Double) -> [UInt64] { [input.bitPattern] }

    @inline(__always)
    package static func describe(_ input: Double) -> String {
        "x=\(input) (\(formatHexBits(input.bitPattern)))"
    }

    @inline(__always)
    package static func isNegative(_ input: Double) -> Bool { input < 0.0 }
}

package enum BinaryAuditInput: SIMDAuditInputKind {
    package typealias Scalar = (Double, Double)
    package typealias V2 = (SIMD2<Double>, SIMD2<Double>)
    package typealias V4 = (SIMD4<Double>, SIMD4<Double>)
    package typealias V8 = (SIMD8<Double>, SIMD8<Double>)

    package static let arity = 2

    @inline(__always)
    package static func load8(_ items: ArraySlice<(Double, Double)>, at base: Int) -> V8 {
        (loadLaneSIMD8(items, at: base) { $0.0 }, loadLaneSIMD8(items, at: base) { $0.1 })
    }

    @inline(__always)
    package static func lane(_ v8: V8, at index: Int) -> Scalar { (v8.0[index], v8.1[index]) }

    @inline(__always)
    package static func halves(_ v8: V8) -> (V4, V4) {
        ((v8.0.lowHalf, v8.1.lowHalf), (v8.0.highHalf, v8.1.highHalf))
    }

    @inline(__always)
    package static func quarters(_ v8: V8) -> SIMDAuditQuarters<V2> {
        SIMDAuditQuarters(
            ll: (v8.0.lowHalf.lowHalf, v8.1.lowHalf.lowHalf),
            lh: (v8.0.lowHalf.highHalf, v8.1.lowHalf.highHalf),
            hl: (v8.0.highHalf.lowHalf, v8.1.highHalf.lowHalf),
            hh: (v8.0.highHalf.highHalf, v8.1.highHalf.highHalf)
        )
    }

    @inline(__always)
    package static func regimeKey(_ input: Scalar) -> Int {
        SIMDAuditRegimeWorstTracker.binaryRegimeKey(input.0.bitPattern, input.1.bitPattern)
    }

    @inline(__always)
    package static func rawBits(_ input: Scalar) -> SIMDAuditRawBits {
        SIMDAuditRawBits(b0: input.0.bitPattern, b1: input.1.bitPattern, b2: 0)
    }

    @inline(__always)
    package static func bitPatterns(_ input: Scalar) -> [UInt64] { [input.0.bitPattern, input.1.bitPattern] }

    @inline(__always)
    package static func describe(_ input: Scalar) -> String {
        "(\(formatHexBits(input.0.bitPattern)), \(formatHexBits(input.1.bitPattern)))"
    }

    @inline(__always)
    package static func isNegative(_: Scalar) -> Bool { false }
}

package enum TernaryAuditInput: SIMDAuditInputKind {
    package typealias Scalar = (Double, Double, Double)
    package typealias V2 = (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)
    package typealias V4 = (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>)
    package typealias V8 = (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>)

    package static let arity = 3

    @inline(__always)
    package static func load8(_ items: ArraySlice<(Double, Double, Double)>, at base: Int) -> V8 {
        (
            loadLaneSIMD8(items, at: base) { $0.0 },
            loadLaneSIMD8(items, at: base) { $0.1 },
            loadLaneSIMD8(items, at: base) { $0.2 }
        )
    }

    @inline(__always)
    package static func lane(_ v8: V8, at index: Int) -> Scalar { (v8.0[index], v8.1[index], v8.2[index]) }

    @inline(__always)
    package static func halves(_ v8: V8) -> (V4, V4) {
        ((v8.0.lowHalf, v8.1.lowHalf, v8.2.lowHalf), (v8.0.highHalf, v8.1.highHalf, v8.2.highHalf))
    }

    @inline(__always)
    package static func quarters(_ v8: V8) -> SIMDAuditQuarters<V2> {
        SIMDAuditQuarters(
            ll: (v8.0.lowHalf.lowHalf, v8.1.lowHalf.lowHalf, v8.2.lowHalf.lowHalf),
            lh: (v8.0.lowHalf.highHalf, v8.1.lowHalf.highHalf, v8.2.lowHalf.highHalf),
            hl: (v8.0.highHalf.lowHalf, v8.1.highHalf.lowHalf, v8.2.highHalf.lowHalf),
            hh: (v8.0.highHalf.highHalf, v8.1.highHalf.highHalf, v8.2.highHalf.highHalf)
        )
    }

    @inline(__always)
    package static func regimeKey(_ input: Scalar) -> Int {
        SIMDAuditRegimeWorstTracker.ternaryRegimeKey(input.0.bitPattern, input.1.bitPattern, input.2.bitPattern)
    }

    @inline(__always)
    package static func rawBits(_ input: Scalar) -> SIMDAuditRawBits {
        SIMDAuditRawBits(b0: input.0.bitPattern, b1: input.1.bitPattern, b2: input.2.bitPattern)
    }

    @inline(__always)
    package static func bitPatterns(_ input: Scalar) -> [UInt64] {
        [input.0.bitPattern, input.1.bitPattern, input.2.bitPattern]
    }

    @inline(__always)
    package static func describe(_ input: Scalar) -> String { "(\(input.0), \(input.1), \(input.2))" }

    @inline(__always)
    package static func isNegative(_: Scalar) -> Bool { false }
}

// MARK: - Concrete Output Kinds (Single & Dual)

package enum SingleAuditOutput: SIMDAuditOutputKind {
    package typealias Scalar = Double
    package typealias Expected = ExpectedIEEE754Result
    package typealias V2 = SIMD2<Double>
    package typealias V4 = SIMD4<Double>
    package typealias V8 = SIMD8<Double>

    @inline(__always)
    package static func lane(_ v8: SIMD8<Double>, at index: Int) -> Double { v8[index] }

    @inline(__always)
    package static func pack2(_ q: SIMDAuditQuarters<SIMD2<Double>>) -> SIMD8<Double> {
        SIMD8(lowHalf: SIMD4(lowHalf: q.ll, highHalf: q.lh), highHalf: SIMD4(lowHalf: q.hl, highHalf: q.hh))
    }

    @inline(__always)
    package static func pack4(_ lo: SIMD4<Double>, _ hi: SIMD4<Double>) -> SIMD8<Double> {
        SIMD8(lowHalf: lo, highHalf: hi)
    }

    @inline(__always)
    package static func bitIdentical(_ lhs: Double, _ rhs: Double) -> Bool {
        SIMDIEEE754.bitIdenticalOrBothNaN(lhs, rhs)
    }

    @inline(__always)
    package static func countLaneMismatches(_ lhs: SIMD8<Double>, _ rhs: SIMD8<Double>, lanes: Int) -> Int {
        var errors = 0
        for lane in 0..<lanes where !SIMDIEEE754.bitIdenticalOrBothNaN(lhs[lane], rhs[lane]) {
            errors += 1
        }
        return errors
    }

    @inline(__always)
    package static func compare(actual: Double, expected: Double) -> (isSpecialMismatch: Bool, ulp: UInt64) {
        SIMDIEEE754.matchesSpecialOrFinite(actual: actual, expected: expected)
    }

    @inline(__always)
    package static func matchesExpected(_ expected: ExpectedIEEE754Result, actual: Double) -> Bool {
        expected.matches(actual)
    }

    @inline(__always)
    package static func inNearZeroWindow(expected: Double, threshold: Double) -> Bool {
        expected.isFinite && Swift.abs(expected) < threshold
    }

    @inline(__always)
    package static func absError(actual: Double, expected: Double) -> Double {
        Swift.abs(actual - expected)
    }
}

package enum DualAuditOutput: SIMDAuditOutputKind {
    package typealias Scalar = (first: Double, second: Double)
    package typealias Expected = DualExpectedIEEE754Result
    package typealias V2 = (first: SIMD2<Double>, second: SIMD2<Double>)
    package typealias V4 = (first: SIMD4<Double>, second: SIMD4<Double>)
    package typealias V8 = (first: SIMD8<Double>, second: SIMD8<Double>)

    @inline(__always)
    package static func lane(_ v8: V8, at index: Int) -> Scalar {
        (first: v8.first[index], second: v8.second[index])
    }

    @inline(__always)
    package static func pack2(_ q: SIMDAuditQuarters<V2>) -> V8 {
        (
            first: SingleAuditOutput.pack2(
                SIMDAuditQuarters(ll: q.ll.first, lh: q.lh.first, hl: q.hl.first, hh: q.hh.first)),
            second: SingleAuditOutput.pack2(
                SIMDAuditQuarters(ll: q.ll.second, lh: q.lh.second, hl: q.hl.second, hh: q.hh.second))
        )
    }

    @inline(__always)
    package static func pack4(_ lo: V4, _ hi: V4) -> V8 {
        (first: SIMD8(lowHalf: lo.first, highHalf: hi.first), second: SIMD8(lowHalf: lo.second, highHalf: hi.second))
    }

    @inline(__always)
    package static func bitIdentical(_ lhs: Scalar, _ rhs: Scalar) -> Bool {
        SIMDIEEE754.bitIdenticalOrBothNaN(lhs.first, rhs.first)
            && SIMDIEEE754.bitIdenticalOrBothNaN(lhs.second, rhs.second)
    }

    @inline(__always)
    package static func countLaneMismatches(_ lhs: V8, _ rhs: V8, lanes: Int) -> Int {
        var errors = 0
        for lane in 0..<lanes where !Self.bitIdentical(Self.lane(lhs, at: lane), Self.lane(rhs, at: lane)) {
            errors += 1
        }
        return errors
    }

    @inline(__always)
    package static func compare(actual: Scalar, expected: Scalar) -> (isSpecialMismatch: Bool, ulp: UInt64) {
        let c1 = SIMDIEEE754.matchesSpecialOrFinite(actual: actual.first, expected: expected.first)
        let c2 = SIMDIEEE754.matchesSpecialOrFinite(actual: actual.second, expected: expected.second)
        return (c1.isSpecialMismatch || c2.isSpecialMismatch, Swift.max(c1.ulp, c2.ulp))
    }

    @inline(__always)
    package static func matchesExpected(_ expected: DualExpectedIEEE754Result, actual: Scalar) -> Bool {
        expected.matches(DualOutput(first: actual.first, second: actual.second))
    }

    @inline(__always)
    package static func inNearZeroWindow(expected: Scalar, threshold: Double) -> Bool {
        SingleAuditOutput.inNearZeroWindow(expected: expected.first, threshold: threshold)
            || SingleAuditOutput.inNearZeroWindow(expected: expected.second, threshold: threshold)
    }

    @inline(__always)
    package static func absError(actual: Scalar, expected: Scalar) -> Double {
        Swift.max(
            SingleAuditOutput.absError(actual: actual.first, expected: expected.first),
            SingleAuditOutput.absError(actual: actual.second, expected: expected.second)
        )
    }
}

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 Accuracy Audit Executor

public enum SIMDAuditExecutor: Sendable {
    /// Resolves requested operation names against the catalog, returning valid filter entries and unknowns.
    public static func resolveOperationFilter(_ requested: [String]) -> (filter: Set<String>, unknown: [String]) {
        let known = Set(SIMDOperationCategory.allCases.flatMap(\.operationNames))
        var filter: Set<String> = []
        var unknown: [String] = []
        var seenUnknown: Set<String> = []
        for name in requested {
            if known.contains(name) {
                filter.insert(name)
            } else if seenUnknown.insert(name).inserted {
                unknown.append(name)
            }
        }
        return (filter, unknown)
    }

    private static func filterOperations<Op: RawRepresentable>(
        _ ops: [Op],
        by filter: Set<String>
    ) -> [Op] where Op.RawValue == String {
        guard !filter.isEmpty else { return ops }
        return ops.filter { filter.contains($0.rawValue) }
    }

    /// Runs parallel accuracy certification across every operation in `category` (zero `default:` branches).
    public static func auditCategory(
        _ category: SIMDOperationCategory,
        samplesPerOp: Int,
        operationFilter: Set<String> = []
    ) async -> [SIMDAuditOperationScorecard] {
        switch category {
        case .unary:
            await Self.auditCategoryOperations(
                Self.filterOperations(Array(SIMDUnaryOperation.allCases), by: operationFilter)
            ) { op in
                await Self.auditOperation(
                    operationName: op.rawValue,
                    qualityBaseline: op.spec.qualityBaseline,
                    profile: op.auditProfile,
                    ieee754Cases: op.spec.ieee754Spec.classMatrixCases(for: op.spec.mathProperties.domain),
                    samplesPerOp: samplesPerOp,
                    evaluators: SIMDUnaryAuditEvaluators(
                        eval1: { op.evaluate($0) },
                        eval2: { op.evaluate($0) },
                        eval4: { op.evaluate($0) },
                        eval8: { op.evaluate($0) }
                    )
                )
            }

        case .binary:
            await Self.auditCategoryOperations(
                Self.filterOperations(Array(SIMDBinaryOperation.allCases), by: operationFilter)
            ) { op in
                await Self.auditOperation(
                    operationName: op.rawValue,
                    qualityBaseline: op.spec.qualityBaseline,
                    profile: op.auditProfile,
                    ieee754Cases: op.spec.ieee754Spec.classMatrixCases(for: op.spec.mathProperties.domain)
                        .map { (($0.0.a, $0.0.b), $0.1) },
                    samplesPerOp: samplesPerOp,
                    evaluators: SIMDBinaryAuditEvaluators(
                        eval1: { op.evaluate($0.0, $0.1) },
                        eval2: { op.evaluate($0.0, $0.1) },
                        eval4: { op.evaluate($0.0, $0.1) },
                        eval8: { op.evaluate($0.0, $0.1) }
                    )
                )
            }

        case .ternary:
            await Self.auditCategoryOperations(
                Self.filterOperations(Array(SIMDTernaryOperation.allCases), by: operationFilter)
            ) { op in
                await Self.auditOperation(
                    operationName: op.rawValue,
                    qualityBaseline: op.spec.qualityBaseline,
                    profile: op.auditProfile,
                    ieee754Cases: op.spec.ieee754Spec.classMatrixCases(for: op.spec.mathProperties.domain)
                        .map { (($0.0.a, $0.0.b, $0.0.c), $0.1) },
                    samplesPerOp: samplesPerOp,
                    evaluators: SIMDTernaryAuditEvaluators(
                        eval1: { op.evaluate($0.0, $0.1, $0.2) },
                        eval2: { op.evaluate($0.0, $0.1, $0.2) },
                        eval4: { op.evaluate($0.0, $0.1, $0.2) },
                        eval8: { op.evaluate($0.0, $0.1, $0.2) }
                    )
                )
            }

        case .dualUnary:
            await Self.auditCategoryOperations(
                Self.filterOperations(Array(SIMDDualUnaryOperation.allCases), by: operationFilter)
            ) { op in
                await Self.auditOperation(
                    operationName: op.rawValue,
                    qualityBaseline: op.spec.qualityBaseline,
                    profile: op.auditProfile,
                    ieee754Cases: op.spec.ieee754Spec.classMatrixCases(for: op.spec.mathProperties.domain),
                    samplesPerOp: samplesPerOp,
                    evaluators: SIMDDualUnaryAuditEvaluators(
                        eval1: { op.evaluate($0) },
                        eval2: { op.evaluate($0) },
                        eval4: { op.evaluate($0) },
                        eval8: { op.evaluate($0) }
                    )
                )
            }
        }
    }

    package static func auditWithEvaluators<Input: SIMDAuditInputKind, Output: SIMDAuditOutputKind>(
        operationName: String,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        items: [Input.Scalar],
        profile: SIMDAuditProfile<Input.Scalar, Output.Scalar>,
        evaluators: SIMDAuditEvaluators<Input, Output>,
        chunkSize: Int? = nil
    ) async -> SIMDAuditOperationScorecard {
        await Self.runChunked(
            operationName: operationName,
            qualityBaseline: qualityBaseline,
            contractMaxULP: profile.maxULP,
            arity: Input.arity,
            items: items,
            chunkSize: chunkSize
        ) { chunk in
            Self.auditChunk(chunk, profile: profile, evaluators: evaluators)
        }
    }

    package static func invalidProfileScorecard(
        operationName: String,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        contractMaxULP: UInt64
    ) -> SIMDAuditOperationScorecard {
        SIMDAuditOperationScorecard(
            operationName: operationName,
            qualityBaseline: qualityBaseline,
            contractMaxULP: contractMaxULP,
            totalEvaluations: 0,
            observedMaxULP: 0,
            exactZeroULPCount: 0,
            crossWidthMismatchCount: 0,
            specialValueMismatchCount: 1,
            worstInputDescription: "INVALID_PROFILE empty goldenAnchors or insufficient samples",
            worstInputBitPatterns: [],
            topWorstInputBitPatterns: []
        )
    }
}

// MARK: - Generic Parallel Chunking, Scorecard Reduction & Chunk Audit Loop

extension SIMDAuditExecutor {
    private struct ChunkResult: Sendable {
        let evaluations: Int
        let exactZeroULPCount: Int
        let crossWidthMismatchCount: Int
        let specialValueMismatchCount: Int
        let observedMaxULP: UInt64
        let worstInputDescription: String
        let worstInputBitPatterns: [UInt64]
        let regimeTracker: SIMDAuditRegimeWorstTracker
    }

    private struct ChunkAccumulator {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var hasSpecialWorst = false
        var regimeTracker: SIMDAuditRegimeWorstTracker

        init(arity: Int) {
            self.regimeTracker = SIMDAuditRegimeWorstTracker(arity: arity)
        }

        @inline(__always)
        mutating func recordSpecial(
            description: @autoclosure () -> String,
            bits: @autoclosure () -> [UInt64]
        ) {
            specialErrors += 1
            if !hasSpecialWorst {
                hasSpecialWorst = true
                worstDesc = description()
                worstBits = bits()
            }
        }

        @inline(__always)
        mutating func recordExactZeroULP() {
            exactCount += 1
        }

        @inline(__always)
        mutating func recordULP(
            _ ulp: UInt64,
            regimeKey: Int,
            rawBits: SIMDAuditRawBits,
            description: @autoclosure () -> String,
            bits: @autoclosure () -> [UInt64]
        ) {
            if ulp == 0 { exactCount += 1 }
            if ulp >= regimeTracker.minThreshold {
                regimeTracker.record(
                    ulp: ulp, regimeKey: regimeKey, b0: rawBits.b0, b1: rawBits.b1, b2: rawBits.b2)
            }
            let improved = ulp > maxULP
            if improved { maxULP = ulp }
            if !hasSpecialWorst, improved || worstBits.isEmpty {
                worstDesc = description()
                worstBits = bits()
            }
        }

        func finish(evaluations: Int) -> ChunkResult {
            ChunkResult(
                evaluations: evaluations,
                exactZeroULPCount: exactCount,
                crossWidthMismatchCount: crossWidthErrors,
                specialValueMismatchCount: specialErrors,
                observedMaxULP: maxULP,
                worstInputDescription: worstDesc,
                worstInputBitPatterns: worstBits,
                regimeTracker: regimeTracker
            )
        }
    }

    private static let minParallelChunkSize = 1024
    private static let maxParallelChunkSize = 131_072

    private static func adaptiveChunkSize(
        for itemCount: Int,
        processorCount: Int = ProcessInfo.processInfo.activeProcessorCount
    ) -> Int {
        let targetChunks = Swift.max(1, processorCount) * 2
        let raw = itemCount / targetChunks
        let clamped = Swift.min(Self.maxParallelChunkSize, Swift.max(Self.minParallelChunkSize, raw))
        return Swift.max(8, (clamped / 8) * 8)
    }

    private static func auditCategoryOperations<Op>(
        _ operations: [Op],
        run: (Op) async -> SIMDAuditOperationScorecard
    ) async -> [SIMDAuditOperationScorecard] {
        var cards: [SIMDAuditOperationScorecard] = []
        cards.reserveCapacity(operations.count)
        for op in operations {
            cards.append(await run(op))
        }
        return cards
    }

    package static func verifyIEEE754SpecOracle<Input: SIMDAuditInputKind, Output: SIMDAuditOutputKind>(
        input _: Input.Type = Input.self,
        output _: Output.Type = Output.self,
        cases: [(Input.Scalar, Output.Expected)],
        oracle: @Sendable (Input.Scalar) -> Output.Scalar
    ) -> (mismatches: Int, firstFailure: String?, bits: [UInt64]) {
        var mismatches = 0
        var firstFailure: String?
        var bits: [UInt64] = []
        for (input, expected) in cases {
            let ref = oracle(input)
            if !Output.matchesExpected(expected, actual: ref) {
                mismatches += 1
                if firstFailure == nil {
                    firstFailure = "SPEC_DRIFT \(Input.describe(input)) oracle=\(ref)"
                    bits = Input.bitPatterns(input)
                }
            }
        }
        return (mismatches, firstFailure, bits)
    }

    private static func auditOperation<Input: SIMDAuditInputKind, Output: SIMDAuditOutputKind>(
        operationName: String,
        qualityBaseline: SIMDQualityBaseline,
        profile: SIMDAuditProfile<Input.Scalar, Output.Scalar>,
        ieee754Cases: [(Input.Scalar, Output.Expected)],
        samplesPerOp: Int,
        evaluators: SIMDAuditEvaluators<Input, Output>
    ) async -> SIMDAuditOperationScorecard {
        let anchors = profile.goldenAnchors
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !anchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(
                operationName: operationName,
                qualityBaseline: qualityBaseline,
                contractMaxULP: profile.maxULP
            )
        }
        let specCheck = Self.verifyIEEE754SpecOracle(
            input: Input.self, output: Output.self, cases: ieee754Cases, oracle: profile.referenceEvaluator
        )
        let card = await Self.auditWithEvaluators(
            operationName: operationName,
            qualityBaseline: qualityBaseline,
            items: anchors + samples,
            profile: profile,
            evaluators: evaluators
        )
        guard specCheck.mismatches > 0 else { return card }
        return SIMDAuditOperationScorecard(
            operationName: card.operationName,
            qualityBaseline: card.qualityBaseline,
            contractMaxULP: card.contractMaxULP,
            totalEvaluations: card.totalEvaluations,
            observedMaxULP: card.observedMaxULP,
            exactZeroULPCount: card.exactZeroULPCount,
            crossWidthMismatchCount: card.crossWidthMismatchCount,
            specialValueMismatchCount: card.specialValueMismatchCount + specCheck.mismatches,
            worstInputDescription: specCheck.firstFailure ?? card.worstInputDescription,
            worstInputBitPatterns: specCheck.bits,
            topWorstInputBitPatterns: card.topWorstInputBitPatterns,
            topWorstRegimes: card.topWorstRegimes
        )
    }

    private static func runChunked<Element: Sendable>(
        operationName: String,
        qualityBaseline: SIMDQualityBaseline,
        contractMaxULP: UInt64,
        arity: Int,
        items: [Element],
        chunkSize: Int? = nil,
        auditChunk: @escaping @Sendable (ArraySlice<Element>) -> ChunkResult
    ) async -> SIMDAuditOperationScorecard {
        guard !items.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName,
                qualityBaseline: qualityBaseline,
                contractMaxULP: contractMaxULP,
                chunkResults: [],
                arity: arity
            )
        }
        let requestedChunkSize = chunkSize ?? Self.adaptiveChunkSize(for: items.count)
        let alignedSize = Swift.max(8, (requestedChunkSize / 8) * 8)
        if items.count <= alignedSize {
            let result = auditChunk(items[...])
            return Self.buildScorecard(
                operationName: operationName,
                qualityBaseline: qualityBaseline,
                contractMaxULP: contractMaxULP,
                chunkResults: [result],
                arity: arity
            )
        }
        var chunks: [ArraySlice<Element>] = []
        chunks.reserveCapacity((items.count + alignedSize - 1) / alignedSize)
        var offset = 0
        while offset < items.count {
            let end = Swift.min(offset + alignedSize, items.count)
            chunks.append(items[offset..<end])
            offset = end
        }
        let results = await withTaskGroup(of: (Int, ChunkResult).self) { group in
            for (idx, chunk) in chunks.enumerated() {
                group.addTask { (idx, auditChunk(chunk)) }
            }
            var ordered = [ChunkResult?](repeating: nil, count: chunks.count)
            for await (idx, result) in group {
                ordered[idx] = result
            }
            return ordered.compactMap { $0 }
        }
        return Self.buildScorecard(
            operationName: operationName,
            qualityBaseline: qualityBaseline,
            contractMaxULP: contractMaxULP,
            chunkResults: results,
            arity: arity
        )
    }

    private static func buildScorecard(
        operationName: String,
        qualityBaseline: SIMDQualityBaseline,
        contractMaxULP: UInt64,
        chunkResults: [ChunkResult],
        arity: Int
    ) -> SIMDAuditOperationScorecard {
        var totalEvaluations = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var maxULP: UInt64 = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var hasSpecialWorst = false
        var mergedTracker = SIMDAuditRegimeWorstTracker(arity: arity)

        for result in chunkResults {
            totalEvaluations += result.evaluations
            exactCount += result.exactZeroULPCount
            crossWidthErrors += result.crossWidthMismatchCount
            specialErrors += result.specialValueMismatchCount
            mergedTracker.merge(result.regimeTracker)

            let hasSpecial = result.specialValueMismatchCount > 0 && !result.worstInputBitPatterns.isEmpty
            if hasSpecial {
                if !hasSpecialWorst {
                    hasSpecialWorst = true
                    worstDesc = result.worstInputDescription
                    worstBits = result.worstInputBitPatterns
                }
            } else if !hasSpecialWorst, result.observedMaxULP > maxULP || worstBits.isEmpty {
                if !result.worstInputBitPatterns.isEmpty {
                    worstDesc = result.worstInputDescription
                    worstBits = result.worstInputBitPatterns
                }
            }
            maxULP = Swift.max(maxULP, result.observedMaxULP)
        }

        return SIMDAuditOperationScorecard(
            operationName: operationName,
            qualityBaseline: qualityBaseline,
            contractMaxULP: contractMaxULP,
            totalEvaluations: totalEvaluations,
            observedMaxULP: maxULP,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            topWorstInputBitPatterns: mergedTracker.topBitPatterns(includingPrimary: worstBits),
            topWorstRegimes: mergedTracker.topEntries()
        )
    }

    private static func auditChunk<Input: SIMDAuditInputKind, Output: SIMDAuditOutputKind>(
        _ chunk: ArraySlice<Input.Scalar>,
        profile: SIMDAuditProfile<Input.Scalar, Output.Scalar>,
        evaluators: SIMDAuditEvaluators<Input, Output>
    ) -> ChunkResult {
        var acc = ChunkAccumulator(arity: Input.arity)
        for base in stride(from: chunk.startIndex, to: chunk.endIndex, by: 8) {
            let v8 = Input.load8(chunk, at: base)
            let out8 = evaluators.eval8(v8)
            let lanes = Swift.min(8, chunk.endIndex - base)
            acc.crossWidthErrors += Self.countCrossWidthErrors(
                v8: v8, out8: out8, lanes: lanes, evaluators: evaluators)
            for lane in 0..<lanes {
                let input = Input.lane(v8, at: lane)
                let actual = Output.lane(out8, at: lane)
                let expected = profile.referenceEvaluator(input)
                let check = Output.compare(actual: actual, expected: expected)
                if check.isSpecialMismatch {
                    acc.recordSpecial(
                        description: "SPECIAL \(Input.describe(input)) got=\(actual) exp=\(expected)",
                        bits: Input.bitPatterns(input)
                    )
                } else if let nearZero = profile.nearZeroNegativeAbsTolerance,
                    Input.isNegative(input),
                    Output.inNearZeroWindow(expected: expected, threshold: nearZero.absThreshold)
                {
                    let absErr = Output.absError(actual: actual, expected: expected)
                    if absErr > nearZero.absTolerance {
                        acc.recordSpecial(
                            description: "ABSERR \(Input.describe(input)) absErr=\(absErr)",
                            bits: Input.bitPatterns(input)
                        )
                    } else if check.ulp == 0 {
                        acc.recordExactZeroULP()
                    }
                } else {
                    acc.recordULP(
                        check.ulp,
                        regimeKey: Input.regimeKey(input),
                        rawBits: Input.rawBits(input),
                        description: Input.describe(input),
                        bits: Input.bitPatterns(input)
                    )
                }
            }
        }
        return acc.finish(evaluations: chunk.count)
    }

    @inline(__always)
    private static func countCrossWidthErrors<Input: SIMDAuditInputKind, Output: SIMDAuditOutputKind>(
        v8: Input.V8,
        out8: Output.V8,
        lanes: Int,
        evaluators: SIMDAuditEvaluators<Input, Output>
    ) -> Int {
        var errors = 0
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for lane in 0..<lanes
                where !Output.bitIdentical(
                    Output.lane(out8, at: lane), evaluators.eval1(Input.lane(v8, at: lane)))
                {
                    errors += 1
                }

            case .vector(.lanes2):
                let q = Input.quarters(v8)
                let r2 = Output.pack2(
                    SIMDAuditQuarters(
                        ll: evaluators.eval2(q.ll),
                        lh: evaluators.eval2(q.lh),
                        hl: evaluators.eval2(q.hl),
                        hh: evaluators.eval2(q.hh)
                    ))
                errors += Output.countLaneMismatches(out8, r2, lanes: lanes)

            case .vector(.lanes4):
                let (lo, hi) = Input.halves(v8)
                let r4 = Output.pack4(evaluators.eval4(lo), evaluators.eval4(hi))
                errors += Output.countLaneMismatches(out8, r4, lanes: lanes)

            case .vector(.lanes8):
                break
            }
        }
        return errors
    }
}
