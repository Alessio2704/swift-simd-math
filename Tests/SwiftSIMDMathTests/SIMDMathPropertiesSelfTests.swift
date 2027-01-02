import Foundation
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDMathProperties & SIMDMathLaw Self-Tests: Exhaustive Red/Green Contracts")
struct SIMDMathPropertiesSelfTests {
    @Test("All 52 catalog operations resolve valid domains, codomains, and unique law names")
    func verifyCatalogResolvedProperties() {
        for op in SIMDOperation.allCases {
            switch op {
            case .unary(let u):
                let props = u.spec.mathProperties
                #expect(props.containsInput(props.domain.safeInteriorPoint))
                Self.verifyUniqueLawNames(op.rawValue, laws: props.laws)

            case .binary(let b):
                let props = b.spec.mathProperties
                let domain = props.domain
                #expect(
                    props.containsInput(
                        BinaryInput(a: domain.a.safeInteriorPoint, b: domain.b.safeInteriorPoint)
                    )
                )
                Self.verifyUniqueLawNames(op.rawValue, laws: props.laws)

            case .ternary(let t):
                let props = t.spec.mathProperties
                let domain = props.domain
                let sample = TernaryInput(
                    a: domain.a.safeInteriorPoint,
                    b: domain.b.safeInteriorPoint,
                    c: domain.c.safeInteriorPoint
                )
                #expect(props.containsInput(sample))
                Self.verifyUniqueLawNames(op.rawValue, laws: props.laws)

            case .dualUnary(let d):
                let props = d.spec.mathProperties
                #expect(props.containsInput(props.domain.safeInteriorPoint))
                Self.verifyUniqueLawNames(op.rawValue, laws: props.laws)
            }
        }
    }

    @Test("Universal codomain check passes valid outputs and catches SIMD8-only violations")
    func verifyUniversalCodomainRedGreen() {
        let props = UnaryMathProperties(domain: .allFinite, codomain: .closed(-1.0...1.0))
        let greenCtx = SIMDMathLawContext<Double, Double>(
            opName: "validBounded",
            maxULP: 0,
            domains: [.allFinite],
            samples: [-1.0, -0.5, 0.0, 0.5, 1.0],
            pointsOfInterest: [0.0]
        ) { _, inputs in inputs }
        #expect(Self.collectFailures(props: props, context: greenCtx).isEmpty)

        // Fault injected ONLY on SIMD8<Double> to prove all widths are evaluated.
        let redSIMD8Ctx = SIMDMathLawContext<Double, Double>(
            opName: "brokenBoundedSIMD8",
            maxULP: 0,
            domains: [.allFinite],
            samples: [-0.5, 0.0, 0.5],
            pointsOfInterest: [0.0]
        ) { width, inputs in
            width == .vector(.lanes8) ? inputs.map { _ in 2.0 } : inputs
        }
        #expect(!Self.collectFailures(props: props, context: redSIMD8Ctx).isEmpty)

        let dualProps = DualUnaryMathProperties(
            domain: .allFinite,
            codomain: DualCodomain(first: .closed(-1.0...1.0), second: .closed(-1.0...1.0)),
            laws: [.dualComponentConsistency(first: .sin, second: .cos)]
        )
        let dualRed = SIMDMathLawContext<Double, DualOutput>(
            opName: "brokenDualCodomain",
            maxULP: 2,
            domains: [.allFinite],
            samples: [0.0],
            pointsOfInterest: [0.0]
        ) { _, inputs in inputs.map { _ in DualOutput(first: 0.0, second: 2.0) } }
        #expect(!Self.collectFailures(props: dualProps, context: dualRed).isEmpty)
    }

    @Test(
        "Every SIMDMathLawKind passes valid evaluators and catches broken evaluators",
        arguments: SIMDMathLawKind.allCases
    )
    func verifyLawKindRedGreen(kind: SIMDMathLawKind) {
        switch kind {
        case .monotonicityNonDecreasing:
            Self.verifyMonotonicity(kind: kind, direction: .nonDecreasing)

        case .monotonicityNonIncreasing:
            Self.verifyMonotonicity(kind: kind, direction: .nonIncreasing)

        case .parityOdd:
            Self.verifyParity(kind: kind, parity: .odd)

        case .parityEven:
            Self.verifyParity(kind: kind, parity: .even)

        case .commutativity:
            Self.verifyCommutativity(kind: kind)

        case .inverseUnrestricted:
            Self.verifyUnaryInverse(kind: kind, forward: .sinh, domain: .allFinite, branch: .unrestricted) { x in
                Foundation.asinh(x)
            }

        case .inverseLowerBounded:
            Self.verifyGammaInverse(kind: kind)

        case .inverseClamped:
            Self.verifyUnaryInverse(
                kind: kind,
                forward: .sin,
                domain: .unitClosed,
                branch: .clamped((-Double.pi * 0.5)...(Double.pi * 0.5))
            ) { x in Foundation.asin(x) }

        case .inverseOpenPoles:
            Self.verifyUnaryInverse(
                kind: kind,
                forward: .tan,
                domain: .allFinite,
                branch: .openPoles((-Double.pi * 0.5)...(Double.pi * 0.5))
            ) { x in Foundation.atan(x) }

        case .unitComplement:
            Self.verifyUnitComplement(kind: kind)

        case .pointwiseIdentities:
            Self.verifyPointwiseIdentities(kind: kind)

        case .dualComponentConsistency:
            Self.verifyDualComponentConsistency(kind: kind)

        case .eulerReflection:
            Self.verifyEulerReflection(kind: kind)

        case .clampBoundsAndIdempotence:
            Self.verifyClampBoundsAndIdempotence(kind: kind)

        case .betaReflection:
            Self.verifyBetaReflection(kind: kind)

        case .betaSymmetricMidpoint:
            Self.verifyBetaSymmetricMidpoint(kind: kind)

        case .pythagoreanIdentity:
            Self.verifyPythagoreanIdentity(kind: kind)
        }
    }

    private static func verifyUniqueLawNames<Input: Sendable, Output: Sendable>(
        _ opName: String,
        laws: [SIMDMathLaw<Input, Output>]
    ) {
        let names = laws.map(\.name)
        #expect(names.allSatisfy { !$0.isEmpty }, "\(opName) has empty law name")
        #expect(Set(names).count == names.count, "\(opName) has duplicate law names: \(names)")
        let kinds = Set(laws.map(\.kind))
        #expect(
            !(kinds.contains(.monotonicityNonDecreasing) && kinds.contains(.monotonicityNonIncreasing)),
            "\(opName) declares contradictory monotonicity laws"
        )
        #expect(
            !(kinds.contains(.parityOdd) && kinds.contains(.parityEven)),
            "\(opName) declares contradictory parity laws"
        )
    }

    static func collectFailures<Domain: SIMDDomainContract, Codomain: SIMDCodomainContract>(
        props: SIMDMathProperties<Domain, Codomain>,
        context: SIMDMathLawContext<Domain.Input, Codomain.Output>
    ) -> [String] {
        var failures: [String] = []
        props.verifyAll(context) { failure in failures.append(failure) }
        return failures
    }

    static func collectLawFailures<Input: Sendable, Output: Sendable>(
        law: SIMDMathLaw<Input, Output>,
        context: SIMDMathLawContext<Input, Output>
    ) -> [String] {
        var failures: [String] = []
        law.verify(context) { failure in failures.append(failure) }
        return failures
    }
}

// MARK: - Per-Law-Kind Red/Green Verifiers

extension SIMDMathPropertiesSelfTests {
    private static func verifyMonotonicity(kind: SIMDMathLawKind, direction: SIMDMonotonicity) {
        let props = UnaryMathProperties(domain: .allFinite, codomain: .unbounded, laws: [.monotonicity(direction)])
        #expect(props.laws.contains { $0.kind == kind })
        let sign = direction == .nonDecreasing ? 1.0 : -1.0
        let green = SIMDMathLawContext<Double, Double>(
            opName: "monoGreen", maxULP: 0, domains: [.allFinite], samples: [-2.0, -0.5, 0.0, 0.5, 2.0],
            pointsOfInterest: [0.0]
        ) { _, inputs in inputs.map { sign * $0 } }
        let red = SIMDMathLawContext<Double, Double>(
            opName: "monoRed", maxULP: 0, domains: [.allFinite], samples: [-2.0, 0.0, 2.0],
            pointsOfInterest: [0.0]
        ) { width, inputs in
            inputs.map { x in width == .vector(.lanes8) ? -sign * x : sign * x }
        }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyParity(kind: SIMDMathLawKind, parity: SIMDParity) {
        let props = UnaryMathProperties(domain: .allFinite, codomain: .unbounded, laws: [.parity(parity)])
        #expect(props.laws.contains { $0.kind == kind })
        let green = SIMDMathLawContext<Double, Double>(
            opName: "parityGreen", maxULP: 0, domains: [.allFinite], samples: [-2.0, -0.5, 0.5, 2.0],
            pointsOfInterest: []
        ) { _, inputs in inputs.map { x in parity == .odd ? x : x * x } }
        let red = SIMDMathLawContext<Double, Double>(
            opName: "parityRed", maxULP: 0, domains: [.allFinite], samples: [-2.0, 0.5, 2.0],
            pointsOfInterest: []
        ) { _, inputs in inputs.map { x in parity == .odd ? x + 1.0 : x * x + x } }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyCommutativity(kind: SIMDMathLawKind) {
        let props = BinaryMathProperties(
            domain: BinaryDomain(.allFinite, .allFinite), codomain: .unbounded, laws: [.commutativity()]
        )
        #expect(props.laws.contains { $0.kind == kind })
        let samples = [BinaryInput(a: 1.0, b: 3.0), BinaryInput(a: -2.0, b: 5.0)]
        let green = SIMDMathLawContext<BinaryInput, Double>(
            opName: "add", maxULP: 0, domains: [.allFinite, .allFinite], samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { $0.a + $0.b } }
        let red = SIMDMathLawContext<BinaryInput, Double>(
            opName: "sub", maxULP: 0, domains: [.allFinite, .allFinite], samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { $0.a - $0.b } }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyUnaryInverse(
        kind: SIMDMathLawKind,
        forward: SIMDUnaryOperation,
        domain: SIMDScalarDomain,
        branch: SIMDInverseBranch,
        eval: @escaping @Sendable (Double) -> Double
    ) {
        let props = UnaryMathProperties(
            domain: domain, codomain: .unbounded, laws: [.inverse(of: forward, branch: branch)]
        )
        #expect(props.laws.contains { $0.kind == kind })
        let samples = [-0.75, -0.25, 0.0, 0.25, 0.75]
        let green = SIMDMathLawContext<Double, Double>(
            opName: "invGreen", maxULP: 2, domains: [domain], samples: samples, pointsOfInterest: [0.0]
        ) { _, inputs in inputs.map(eval) }
        let red = SIMDMathLawContext<Double, Double>(
            opName: "invRed", maxULP: 2, domains: [domain], samples: samples, pointsOfInterest: [0.0]
        ) { _, inputs in inputs.map { x in eval(x) + 0.5 } }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyGammaInverse(kind: SIMDMathLawKind) {
        let props = BinaryMathProperties(
            domain: BinaryDomain(.probabilityOpen, .positive),
            codomain: .nonNegative,
            laws: [.inverse(of: .regularizedLowerGamma, branch: .lowerBounded(0.0))]
        )
        #expect(props.laws.contains { $0.kind == kind })
        let op = SIMDBinaryOperation.regularizedLowerGammaInv
        let samples = [
            BinaryInput(a: 0.1, b: 0.5),
            BinaryInput(a: 0.25, b: 1.0),
            BinaryInput(a: 0.5, b: 2.0),
            BinaryInput(a: 0.75, b: 5.0),
            BinaryInput(a: 0.9, b: 10.0)
        ]
        let green = SIMDMathLawContext<BinaryInput, Double>(
            opName: op.rawValue, maxULP: op.spec.maxULP, domains: [.probabilityOpen, .positive],
            samples: samples, pointsOfInterest: []
        ) { width, inputs in op.evaluateLanes(at: width, inputs: inputs) }
        let red = SIMDMathLawContext<BinaryInput, Double>(
            opName: "brokenGammaInv", maxULP: op.spec.maxULP, domains: [.probabilityOpen, .positive],
            samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { _ in 0.0 } }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyUnitComplement(kind: SIMDMathLawKind) {
        let props = UnaryMathProperties(
            domain: .allFinite, codomain: .closed(0.0...2.0), laws: [.unitComplement(of: .erf)]
        )
        #expect(props.laws.contains { $0.kind == kind })
        let samples = [-2.0, -0.5, 0.0, 0.5, 2.0]
        let green = SIMDMathLawContext<Double, Double>(
            opName: "erfc", maxULP: 2, domains: [.allFinite], samples: samples, pointsOfInterest: []
        ) { width, inputs in SIMDUnaryOperation.erfc.evaluateLanes(at: width, inputs: inputs) }
        let red = SIMDMathLawContext<Double, Double>(
            opName: "brokenErfc", maxULP: 2, domains: [.allFinite], samples: samples, pointsOfInterest: []
        ) { width, inputs in SIMDUnaryOperation.erfc.evaluateLanes(at: width, inputs: inputs).map { $0 + 0.5 } }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyPointwiseIdentities(kind: SIMDMathLawKind) {
        let props = UnaryMathProperties(
            domain: .allFinite,
            codomain: .unbounded,
            laws: [
                .pointwiseIdentities {
                    [(0.0, .exact(0.0)), (2.0, .exact(4.0))]
                }
            ]
        )
        #expect(props.laws.contains { $0.kind == kind })
        let green = SIMDMathLawContext<Double, Double>(
            opName: "square", maxULP: 0, domains: [.allFinite], samples: [0.0, 2.0], pointsOfInterest: []
        ) { _, inputs in inputs.map { $0 * $0 } }
        let red = SIMDMathLawContext<Double, Double>(
            opName: "cube", maxULP: 0, domains: [.allFinite], samples: [0.0, 2.0], pointsOfInterest: []
        ) { _, inputs in inputs.map { $0 * $0 * $0 } }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }

    private static func verifyDualComponentConsistency(kind: SIMDMathLawKind) {
        let props = DualUnaryMathProperties(
            domain: .allFinite,
            codomain: DualCodomain(first: .closed(-1.0...1.0), second: .closed(-1.0...1.0)),
            laws: [.dualComponentConsistency(first: .sin, second: .cos)]
        )
        #expect(props.laws.contains { $0.kind == kind })
        let samples = [-1.0, 0.0, 0.5, 1.0]
        let green = SIMDMathLawContext<Double, DualOutput>(
            opName: "sincos", maxULP: 2, domains: [.allFinite], samples: samples, pointsOfInterest: []
        ) { width, inputs in SIMDDualUnaryOperation.sincos.evaluateLanes(at: width, inputs: inputs) }
        let red = SIMDMathLawContext<Double, DualOutput>(
            opName: "swappedSincos", maxULP: 2, domains: [.allFinite], samples: samples, pointsOfInterest: []
        ) { width, inputs in
            SIMDDualUnaryOperation.sincos.evaluateLanes(at: width, inputs: inputs).map { pair in
                DualOutput(first: pair.second, second: pair.first)
            }
        }
        #expect(Self.collectFailures(props: props, context: green).isEmpty)
        #expect(!Self.collectFailures(props: props, context: red).isEmpty)
    }
}

// MARK: - Op-Specific Law-Kind Red/Green Verifiers

extension SIMDMathPropertiesSelfTests {
    private static func verifyEulerReflection(kind: SIMDMathLawKind) {
        let law: SIMDMathLaw<Double, Double> = .eulerReflection()
        #expect(law.kind == kind)
        let green = SIMDMathLawContext<Double, Double>(
            opName: "lgamma", maxULP: 2, domains: [.nonPoleReal], samples: [-1.5, -2.25, -3.7], pointsOfInterest: []
        ) { _, inputs in inputs.map { Foundation.lgamma($0) } }
        let red = SIMDMathLawContext<Double, Double>(
            opName: "brokenLgamma", maxULP: 2, domains: [.nonPoleReal], samples: [-1.5, -2.25], pointsOfInterest: []
        ) { _, inputs in inputs.map { _ in 1.0 } }
        #expect(Self.collectLawFailures(law: law, context: green).isEmpty)
        #expect(!Self.collectLawFailures(law: law, context: red).isEmpty)
    }

    private static func verifyClampBoundsAndIdempotence(kind: SIMDMathLawKind) {
        let law: SIMDMathLaw<TernaryInput, Double> = .clampBoundsAndIdempotence()
        #expect(law.kind == kind)
        let samples = [TernaryInput(a: -5.0, b: 0.0, c: 5.0), TernaryInput(a: 10.0, b: 0.0, c: 5.0)]
        let green = SIMDMathLawContext<TernaryInput, Double>(
            opName: "clamp", maxULP: 0, domains: [.allFinite, .allFinite, .allFinite],
            samples: samples, pointsOfInterest: []
        ) { width, inputs in SIMDTernaryOperation.clamp.evaluateLanes(at: width, inputs: inputs) }
        let redBounds = SIMDMathLawContext<TernaryInput, Double>(
            opName: "brokenClampBounds", maxULP: 0, domains: [.allFinite, .allFinite, .allFinite],
            samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { $0.a + 1.0 } }
        let redIdem = SIMDMathLawContext<TernaryInput, Double>(
            opName: "brokenClampIdem", maxULP: 0, domains: [.allFinite, .allFinite, .allFinite],
            samples: [TernaryInput(a: 2.0, b: 0.0, c: 5.0)], pointsOfInterest: []
        ) { _, inputs in inputs.map { Swift.min($0.c, $0.a + 0.5) } }
        #expect(Self.collectLawFailures(law: law, context: green).isEmpty)
        #expect(!Self.collectLawFailures(law: law, context: redBounds).isEmpty)
        #expect(!Self.collectLawFailures(law: law, context: redIdem).isEmpty)
    }

    private static func verifyBetaReflection(kind: SIMDMathLawKind) {
        let law: SIMDMathLaw<TernaryInput, Double> = .betaReflection()
        #expect(law.kind == kind)
        let samples = [TernaryInput(a: 0.3, b: 2.0, c: 3.0), TernaryInput(a: 0.7, b: 1.5, c: 4.0)]
        let green = SIMDMathLawContext<TernaryInput, Double>(
            opName: "betaCDF", maxULP: 192, domains: [.probabilityClosed, .positive, .positive],
            samples: samples, pointsOfInterest: []
        ) { width, inputs in SIMDTernaryOperation.regularizedIncompleteBeta.evaluateLanes(at: width, inputs: inputs) }
        let red = SIMDMathLawContext<TernaryInput, Double>(
            opName: "brokenBeta", maxULP: 4, domains: [.probabilityClosed, .positive, .positive],
            samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { _ in 0.9 } }
        #expect(Self.collectLawFailures(law: law, context: green).isEmpty)
        #expect(!Self.collectLawFailures(law: law, context: red).isEmpty)
    }

    private static func verifyBetaSymmetricMidpoint(kind: SIMDMathLawKind) {
        let law: SIMDMathLaw<TernaryInput, Double> = .betaSymmetricMidpoint()
        #expect(law.kind == kind)
        let samples = [TernaryInput(a: 0.5, b: 2.0, c: 2.0)]
        let green = SIMDMathLawContext<TernaryInput, Double>(
            opName: "betaInv", maxULP: 128, domains: [.probabilityOpen, .positive, .positive],
            samples: samples, pointsOfInterest: []
        ) { width, inputs in
            SIMDTernaryOperation.regularizedIncompleteBetaInv.evaluateLanes(at: width, inputs: inputs)
        }
        let red = SIMDMathLawContext<TernaryInput, Double>(
            opName: "brokenBetaInv", maxULP: 4, domains: [.probabilityOpen, .positive, .positive],
            samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { _ in 0.25 } }
        #expect(Self.collectLawFailures(law: law, context: green).isEmpty)
        #expect(!Self.collectLawFailures(law: law, context: red).isEmpty)
    }

    private static func verifyPythagoreanIdentity(kind: SIMDMathLawKind) {
        let law: SIMDMathLaw<Double, DualOutput> = .pythagoreanIdentity()
        #expect(law.kind == kind)
        let samples = [-1.0, 0.0, 0.5, 1.0]
        let green = SIMDMathLawContext<Double, DualOutput>(
            opName: "sincos", maxULP: 2, domains: [.allFinite], samples: samples, pointsOfInterest: []
        ) { width, inputs in SIMDDualUnaryOperation.sincos.evaluateLanes(at: width, inputs: inputs) }
        let red = SIMDMathLawContext<Double, DualOutput>(
            opName: "brokenSincos", maxULP: 2, domains: [.allFinite], samples: samples, pointsOfInterest: []
        ) { _, inputs in inputs.map { _ in DualOutput(first: 1.0, second: 1.0) } }
        #expect(Self.collectLawFailures(law: law, context: green).isEmpty)
        #expect(!Self.collectLawFailures(law: law, context: red).isEmpty)
    }
}
