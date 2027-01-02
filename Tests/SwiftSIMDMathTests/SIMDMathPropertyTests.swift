import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDMath Mathematical Properties & Algebraic Identities")
struct SIMDMathPropertyTests {
    private static let defaultSampleCount = 2048

    @Test(
        "Mathematical properties, codomain, and algebraic laws across all widths",
        arguments: SIMDOperation.allCases
    )
    func verifyMathProperties(op: SIMDOperation) {
        let seedOffset = UInt64(op.rawValue.utf8.reduce(0) { sum, byte in sum &+ Int(byte) })
        switch op {
        case .unary(let u):
            let spec = u.spec
            let context = SIMDMathLawContext<Double, Double>(
                opName: u.rawValue,
                maxULP: spec.maxULP,
                domains: [spec.mathProperties.domain],
                samples: Self.sampleInputs(for: spec, seed: 0xA100_0000 &+ seedOffset),
                pointsOfInterest: spec.pointsOfInterest
            ) { width, inputs in u.evaluateLanes(at: width, inputs: inputs) }
            Self.verifyOperationMathProperties(spec.mathProperties, context: context)

        case .binary(let b):
            let spec = b.spec
            let context = SIMDMathLawContext<BinaryInput, Double>(
                opName: b.rawValue,
                maxULP: spec.maxULP,
                domains: spec.mathProperties.domain.axes,
                samples: Self.sampleInputs(for: spec, seed: 0xB200_0000 &+ seedOffset),
                pointsOfInterest: spec.pointsOfInterest.map { point in BinaryInput(a: point.0, b: point.1) }
            ) { width, inputs in b.evaluateLanes(at: width, inputs: inputs) }
            Self.verifyOperationMathProperties(spec.mathProperties, context: context)

        case .ternary(let t):
            let spec = t.spec
            let context = SIMDMathLawContext<TernaryInput, Double>(
                opName: t.rawValue,
                maxULP: spec.maxULP,
                domains: spec.mathProperties.domain.axes,
                samples: Self.sampleInputs(for: spec, seed: 0xC300_0000 &+ seedOffset),
                pointsOfInterest: spec.pointsOfInterest.map { point in
                    TernaryInput(a: point.0, b: point.1, c: point.2)
                }
            ) { width, inputs in t.evaluateLanes(at: width, inputs: inputs) }
            Self.verifyOperationMathProperties(spec.mathProperties, context: context)

        case .dualUnary(let d):
            let spec = d.spec
            let context = SIMDMathLawContext<Double, DualOutput>(
                opName: d.rawValue,
                maxULP: spec.maxULP,
                domains: [spec.mathProperties.domain],
                samples: Self.sampleInputs(for: spec, seed: 0xD400_0000 &+ seedOffset),
                pointsOfInterest: spec.pointsOfInterest
            ) { width, inputs in d.evaluateLanes(at: width, inputs: inputs) }
            Self.verifyOperationMathProperties(spec.mathProperties, context: context)
        }
    }

    // MARK: - Compile-Time Exhaustive Category Coverage Gate (Zero default: Branches)

    @Test(
        "Every operation in every category has exhaustive mathematical property coverage",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCategoryMathPropertyCoverage(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                #expect(!Self.sampleInputs(for: op.spec, seed: 1, count: 64).isEmpty)
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                #expect(!Self.sampleInputs(for: op.spec, seed: 2, count: 64).isEmpty)
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                #expect(!Self.sampleInputs(for: op.spec, seed: 3, count: 64).isEmpty)
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                #expect(!Self.sampleInputs(for: op.spec, seed: 4, count: 64).isEmpty)
            }
        }
    }

    private static let exercisedLawKinds: Set<SIMDMathLawKind> = {
        var exercised = Set<SIMDMathLawKind>()
        for op in SIMDOperation.allCases {
            switch op {
            case .unary(let u):
                exercised.formUnion(u.spec.mathProperties.laws.map(\.kind))

            case .binary(let b):
                exercised.formUnion(b.spec.mathProperties.laws.map(\.kind))

            case .ternary(let t):
                exercised.formUnion(t.spec.mathProperties.laws.map(\.kind))

            case .dualUnary(let d):
                exercised.formUnion(d.spec.mathProperties.laws.map(\.kind))
            }
        }
        return exercised
    }()

    @Test(
        "Every SIMDMathLawKind is exercised by at least one catalog operation",
        arguments: SIMDMathLawKind.allCases
    )
    func verifyLawKindIsExercised(kind: SIMDMathLawKind) {
        #expect(
            Self.exercisedLawKinds.contains(kind),
            "Unexercised SIMDMathLawKind: \(kind.rawValue)"
        )
    }

    private static func verifyOperationMathProperties<
        Domain: SIMDDomainContract,
        Codomain: SIMDCodomainContract
    >(
        _ properties: SIMDMathProperties<Domain, Codomain>,
        context: SIMDMathLawContext<Domain.Input, Codomain.Output>
    ) {
        #expect(!context.samples.isEmpty, "\(context.opName) samples must not be empty")
        #expect(
            context.samples.allSatisfy { properties.containsInput($0) },
            "\(context.opName) sampled input violated declared domain"
        )
        let names = properties.laws.map(\.name)
        #expect(names.allSatisfy { !$0.isEmpty }, "\(context.opName) has empty law name")
        #expect(Set(names).count == names.count, "\(context.opName) has duplicate law names: \(names)")
        let kinds = Set(properties.laws.map(\.kind))
        #expect(
            !(kinds.contains(.monotonicityNonDecreasing) && kinds.contains(.monotonicityNonIncreasing)),
            "\(context.opName) declares contradictory monotonicity laws"
        )
        #expect(
            !(kinds.contains(.parityOdd) && kinds.contains(.parityEven)),
            "\(context.opName) declares contradictory parity laws"
        )
        properties.verifyAll(context) { failure in
            Issue.record(Comment(rawValue: failure))
        }
    }
}

// MARK: - Spec-Derived Axis Sampling Helpers

extension SIMDMathPropertyTests {
    private static func sampleAxes<Input>(
        domains: [SIMDScalarDomain],
        cutoffs: [[SIMDThresholdProbe]],
        pointsOfInterest: [[Double]],
        seed: UInt64,
        count: Int,
        makeInput: ([Double]) -> Input
    ) -> [Input] {
        let salts: [UInt64] = [0, 0x9E37_79B9_7F4A_7C15, 0xBF58_476D_1CE4_E5B9]
        let perAxisSamples: [[Double]] = domains.enumerated().map { axis, domain in
            domain.sampleStratifiedCorpus(
                count: count,
                seed: seed &+ salts[axis % salts.count],
                focusRange: cutoffs[axis].derivedFocusRange,
                pointsOfInterest: pointsOfInterest[axis]
            )
        }
        let total = perAxisSamples.map(\.count).max() ?? 0
        return (0..<total).map { idx in
            makeInput(perAxisSamples.map { axis in axis[idx % axis.count] })
        }
    }

    private static func sampleInputs(
        for spec: SIMDUnarySpec,
        seed: UInt64,
        count: Int = defaultSampleCount
    ) -> [Double] {
        Self.sampleAxes(
            domains: [spec.mathProperties.domain],
            cutoffs: [spec.allCutoffs],
            pointsOfInterest: [spec.pointsOfInterest],
            seed: seed,
            count: count
        ) { values in values[0] }
    }

    private static func sampleInputs(
        for spec: SIMDBinarySpec,
        seed: UInt64,
        count: Int = defaultSampleCount
    ) -> [BinaryInput] {
        let cutoffs = spec.allCutoffs
        let points = spec.pointsOfInterest
        return Self.sampleAxes(
            domains: spec.mathProperties.domain.axes,
            cutoffs: [cutoffs.0, cutoffs.1],
            pointsOfInterest: [points.map(\.0), points.map(\.1)],
            seed: seed,
            count: count
        ) { values in BinaryInput(a: values[0], b: values[1]) }
    }

    private static func sampleInputs(
        for spec: SIMDTernarySpec,
        seed: UInt64,
        count: Int = defaultSampleCount
    ) -> [TernaryInput] {
        let cutoffs = spec.allCutoffs
        let points = spec.pointsOfInterest
        return Self.sampleAxes(
            domains: spec.mathProperties.domain.axes,
            cutoffs: [cutoffs.0, cutoffs.1, cutoffs.2],
            pointsOfInterest: [points.map(\.0), points.map(\.1), points.map(\.2)],
            seed: seed,
            count: count
        ) { values in TernaryInput(a: values[0], b: values[1], c: values[2]) }
    }

    private static func sampleInputs(
        for spec: SIMDDualUnarySpec,
        seed: UInt64,
        count: Int = defaultSampleCount
    ) -> [Double] {
        Self.sampleAxes(
            domains: [spec.mathProperties.domain],
            cutoffs: [spec.allCutoffs],
            pointsOfInterest: [spec.pointsOfInterest],
            seed: seed,
            count: count
        ) { values in values[0] }
    }
}
