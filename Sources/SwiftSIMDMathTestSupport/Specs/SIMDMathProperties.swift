public import _SIMDTesting

// MARK: - Shared Mathematical Property Constants

enum SIMDMathPropertyConfig {
    static let stridedSampleCap = 256
    static let inverseBracketFloor: UInt64 = 4
    static let roundTripPad = 4
    static let complementPad: UInt64 = 4
    static let betaReflectionTolerancePad: UInt64 = 8
    static let pythagoreanMaxULP: UInt64 = 4
    static let eulerReflectionRelTol = 1.0e-12
    static let anchorDenseRadius = 32
}

// MARK: - Generic Law Context, Law & Properties Containers

/// Shared evaluation context passed to `SIMDMathProperties.verifyAll` and every `SIMDMathLaw`.
public struct SIMDMathLawContext<Input: Sendable, Output: Sendable>: Sendable {
    public let opName: String
    public let maxULP: UInt64
    public let domains: [SIMDScalarDomain]
    public let samples: [Input]
    public let pointsOfInterest: [Input]
    public let evaluateLanes: @Sendable (SIMDEvaluationWidth, [Input]) -> [Output]
    package let containsOutput: @Sendable (Output) -> Bool

    public init(
        opName: String,
        maxULP: UInt64,
        domains: [SIMDScalarDomain],
        samples: [Input],
        pointsOfInterest: [Input],
        containsOutput: @escaping @Sendable (Output) -> Bool = { _ in true },
        evaluateLanes: @escaping @Sendable (SIMDEvaluationWidth, [Input]) -> [Output]
    ) {
        self.opName = opName
        self.maxULP = maxULP
        self.domains = domains
        self.samples = samples
        self.pointsOfInterest = pointsOfInterest
        self.containsOutput = containsOutput
        self.evaluateLanes = evaluateLanes
    }

    func withOutputContainment(_ check: @escaping @Sendable (Output) -> Bool) -> Self {
        Self(
            opName: opName,
            maxULP: maxULP,
            domains: domains,
            samples: samples,
            pointsOfInterest: pointsOfInterest,
            containsOutput: check,
            evaluateLanes: evaluateLanes
        )
    }

    func forEachBatchAllWidths(
        inputs: [Input],
        body: (SIMDEvaluationWidth, [Input], [Output]) -> Void
    ) {
        SIMDEvaluationWidth.forEachWrappedBatchAllWidths(of: inputs) { width, batch, _ in
            let outputs = evaluateLanes(width, batch)
            body(width, batch, outputs)
        }
    }

    struct BranchBracket {
        let lo: Double
        let hi: Double
        let poleLo: Bool
        let poleHi: Bool
    }

    static func applyBranch(
        _ branch: SIMDInverseBranch,
        lo: Double,
        hi: Double
    ) -> BranchBracket {
        switch branch {
        case .unrestricted:
            BranchBracket(lo: lo, hi: hi, poleLo: false, poleHi: false)

        case .lowerBounded(let minVal):
            BranchBracket(lo: Swift.max(minVal, lo), hi: hi, poleLo: false, poleHi: false)

        case .clamped(let bounds):
            BranchBracket(
                lo: Swift.max(bounds.lowerBound, lo), hi: Swift.min(bounds.upperBound, hi),
                poleLo: false, poleHi: false
            )

        case .openPoles(let bounds):
            BranchBracket(
                lo: lo <= bounds.lowerBound ? 0.0 : lo,
                hi: hi >= bounds.upperBound ? 0.0 : hi,
                poleLo: lo <= bounds.lowerBound,
                poleHi: hi >= bounds.upperBound
            )
        }
    }

    static func verifyBracketedRoundTrip(
        u: Double,
        yLo: Double,
        yHi: Double,
        forwardMaxULP: UInt64,
        label: String,
        reportFailure: (String) -> Void
    ) {
        let rawLo = Swift.min(yLo, yHi)
        let rawHi = Swift.max(yLo, yHi)
        let pad = Int(forwardMaxULP) + SIMDMathPropertyConfig.roundTripPad
        let loBound = rawLo.isFinite ? SIMDIEEE754.stepULP(rawLo, by: -pad) : rawLo
        let hiBound = rawHi.isFinite ? SIMDIEEE754.stepULP(rawHi, by: pad) : rawHi
        if !(loBound <= u && u <= hiBound) {
            reportFailure("\(label): \(u) outside [\(loBound), \(hiBound)]")
        }
    }

    static func strideSelect<T>(_ items: [T], maxCount: Int) -> [T] {
        guard items.count > maxCount, maxCount > 0 else { return items }
        let strideStep = Swift.max(1, items.count / maxCount)
        return stride(from: 0, to: items.count, by: strideStep).prefix(maxCount).map { items[$0] }
    }
}

/// Exhaustive catalog of every mathematical law kind supported by `SIMDMathLaw`.
///
/// Adding a new law factory requires adding a case here, which triggers compile-time exhaustive
/// checks in `SIMDMathPropertyTests` and `SIMDMathPropertiesSelfTests` (zero `default:` branches).
public enum SIMDMathLawKind: String, Sendable, CaseIterable {
    case monotonicityNonDecreasing
    case monotonicityNonIncreasing
    case parityOdd
    case parityEven
    case commutativity
    case inverseUnrestricted
    case inverseLowerBounded
    case inverseClamped
    case inverseOpenPoles
    case unitComplement
    case pointwiseIdentities
    case dualComponentConsistency
    case eulerReflection
    case clampBoundsAndIdempotence
    case betaReflection
    case betaSymmetricMidpoint
    case pythagoreanIdentity
}

/// Self-describing mathematical law verified across all `SIMDEvaluationWidth.allCases`.
///
/// Has no public initializer; all laws are constructed exclusively via static factory methods.
public struct SIMDMathLaw<Input: Sendable, Output: Sendable>: Sendable {
    public let kind: SIMDMathLawKind
    private let detail: String?
    private let verifier: @Sendable (SIMDMathLawContext<Input, Output>, (String) -> Void) -> Void

    public var name: String {
        if let detail {
            "\(kind.rawValue)(\(detail))"
        } else {
            kind.rawValue
        }
    }

    private init(
        kind: SIMDMathLawKind,
        detail: String? = nil,
        verify: @escaping @Sendable (SIMDMathLawContext<Input, Output>, (String) -> Void) -> Void
    ) {
        self.kind = kind
        self.detail = detail
        self.verifier = verify
    }

    public func verify(_ context: SIMDMathLawContext<Input, Output>, reportFailure: (String) -> Void) {
        verifier(context, reportFailure)
    }
}

/// Universal domain/codomain contract plus runnable algebraic laws for any operation arity.
public struct SIMDMathProperties<
    Domain: SIMDDomainContract,
    Codomain: SIMDCodomainContract
>: Sendable {
    public let domain: Domain
    public let codomain: Codomain
    public let laws: [SIMDMathLaw<Domain.Input, Codomain.Output>]

    public init(
        domain: Domain,
        codomain: Codomain,
        laws: [SIMDMathLaw<Domain.Input, Codomain.Output>] = []
    ) {
        self.domain = domain
        self.codomain = codomain
        self.laws = laws
    }

    public func containsInput(_ input: Domain.Input) -> Bool {
        domain.contains(input)
    }

    public func containsOutput(_ output: Codomain.Output) -> Bool {
        codomain.contains(output)
    }

    /// Runs the universal codomain check across all evaluation widths, followed by every declared law.
    public func verifyAll(
        _ context: SIMDMathLawContext<Domain.Input, Codomain.Output>,
        reportFailure: (String) -> Void
    ) {
        guard !context.samples.isEmpty else {
            reportFailure("\(context.opName) samples must not be empty")
            return
        }
        context.forEachBatchAllWidths(inputs: context.samples) { width, batch, outputs in
            for lane in 0..<width.laneCount where !containsOutput(outputs[lane]) {
                reportFailure(
                    "\(context.opName) codomain violated [\(width.swiftTypeName)] at \(batch[lane]): \(outputs[lane])"
                )
            }
        }
        let lawContext = context.withOutputContainment { output in containsOutput(output) }
        for law in laws {
            law.verify(lawContext, reportFailure: reportFailure)
        }
    }
}

public typealias UnaryMathProperties = SIMDMathProperties<SIMDScalarDomain, SIMDCodomain>
public typealias BinaryMathProperties = SIMDMathProperties<BinaryDomain, SIMDCodomain>
public typealias TernaryMathProperties = SIMDMathProperties<TernaryDomain, SIMDCodomain>
public typealias DualUnaryMathProperties = SIMDMathProperties<SIMDScalarDomain, DualCodomain>

// MARK: - Monotonicity, Parity & Inverse Branch Contracts

public enum SIMDMonotonicity: Sendable {
    case nonDecreasing
    case nonIncreasing
}

public enum SIMDParity: Sendable {
    case odd
    case even
}

/// Branch restriction applied when bracketing an inverse operation's output before re-evaluating its forward op.
public enum SIMDInverseBranch: Sendable, Equatable {
    case unrestricted
    case lowerBounded(Double)
    case clamped(ClosedRange<Double>)
    case openPoles(ClosedRange<Double>)
}

// MARK: - Universal Reusable Law Factories

extension SIMDMathLaw where Output == Double {
    public static func pointwiseIdentities(
        _ checks: @escaping @Sendable () -> [(Input, ExpectedIEEE754Result)]
    ) -> Self {
        Self(kind: .pointwiseIdentities) { context, reportFailure in
            let cases = checks()
            guard !cases.isEmpty else { return }
            let inputs = cases.map(\.0)
            SIMDEvaluationWidth.forEachWrappedBatchAllWidths(of: inputs) { width, batch, indices in
                let outputs = context.evaluateLanes(width, batch)
                for lane in 0..<width.laneCount where !cases[indices[lane]].1.matches(outputs[lane]) {
                    reportFailure(
                        "\(context.opName) [\(width.swiftTypeName)] identity failed at \(batch[lane]) -> \(outputs[lane])"
                    )
                }
            }
        }
    }

    static func inverseRoundTrip(
        forwardName: String,
        forwardMaxULP: UInt64,
        branch: SIMDInverseBranch,
        containsInput: @escaping @Sendable ([SIMDScalarDomain], Input) -> Bool,
        extractScalar: @escaping @Sendable (Input) -> Double,
        replaceScalar: @escaping @Sendable (Input, Double) -> Input,
        evaluateForward: @escaping @Sendable (SIMDEvaluationWidth, [Input]) -> [Double]
    ) -> Self {
        let kind: SIMDMathLawKind =
            switch branch {
            case .unrestricted: .inverseUnrestricted
            case .lowerBounded: .inverseLowerBounded
            case .clamped: .inverseClamped
            case .openPoles: .inverseOpenPoles
            }
        return Self(kind: kind, detail: forwardName) { context, reportFailure in
            let valid = SIMDMathLawContext<Input, Double>.strideSelect(
                context.samples.filter { containsInput(context.domains, $0) },
                maxCount: SIMDMathPropertyConfig.stridedSampleCap
            )
            guard !valid.isEmpty else { return }
            let bracketSteps = Int(Swift.max(context.maxULP, SIMDMathPropertyConfig.inverseBracketFloor))
            context.forEachBatchAllWidths(inputs: valid) { width, batch, invOutputs in
                var loBatch: [Input] = []
                var hiBatch: [Input] = []
                var poleLo: [Bool] = []
                var poleHi: [Bool] = []
                loBatch.reserveCapacity(width.laneCount)
                hiBatch.reserveCapacity(width.laneCount)
                poleLo.reserveCapacity(width.laneCount)
                poleHi.reserveCapacity(width.laneCount)
                for lane in 0..<width.laneCount {
                    let rawLo = SIMDIEEE754.stepULP(invOutputs[lane], by: -bracketSteps)
                    let rawHi = SIMDIEEE754.stepULP(invOutputs[lane], by: bracketSteps)
                    let adjusted = SIMDMathLawContext<Input, Double>.applyBranch(branch, lo: rawLo, hi: rawHi)
                    loBatch.append(replaceScalar(batch[lane], adjusted.lo))
                    hiBatch.append(replaceScalar(batch[lane], adjusted.hi))
                    poleLo.append(adjusted.poleLo)
                    poleHi.append(adjusted.poleHi)
                }
                let yLoBatch = evaluateForward(width, loBatch)
                let yHiBatch = evaluateForward(width, hiBatch)
                for lane in 0..<width.laneCount where invOutputs[lane].isFinite {
                    SIMDMathLawContext<Input, Double>.verifyBracketedRoundTrip(
                        u: extractScalar(batch[lane]),
                        yLo: poleLo[lane] ? -.infinity : yLoBatch[lane],
                        yHi: poleHi[lane] ? .infinity : yHiBatch[lane],
                        forwardMaxULP: forwardMaxULP,
                        label: "\(forwardName)(\(context.opName)(\(batch[lane]))) [\(width.swiftTypeName)]",
                        reportFailure: reportFailure
                    )
                }
            }
        }
    }

    static func unitComplementEngine(
        partnerName: String,
        partnerMaxULP: UInt64,
        toleranceScale: UInt64,
        filter: @escaping @Sendable ([SIMDScalarDomain], Input) -> Bool,
        evaluatePartner: @escaping @Sendable (SIMDEvaluationWidth, [Input]) -> [Double]
    ) -> Self {
        Self(kind: .unitComplement, detail: partnerName) { context, reportFailure in
            let valid = SIMDMathLawContext<Input, Double>.strideSelect(
                context.samples.filter { filter(context.domains, $0) },
                maxCount: SIMDMathPropertyConfig.stridedSampleCap
            )
            guard !valid.isEmpty else { return }
            let tol = (context.maxULP + partnerMaxULP) * toleranceScale + SIMDMathPropertyConfig.complementPad
            context.forEachBatchAllWidths(inputs: valid) { width, batch, outputs in
                let partnerOutputs = evaluatePartner(width, batch)
                for lane in 0..<width.laneCount {
                    let sum = outputs[lane] + partnerOutputs[lane]
                    if SIMDIEEE754.ulpDistance(sum, 1.0) > tol {
                        reportFailure(
                            "\(context.opName)+\(partnerName) at \(batch[lane]) [\(width.swiftTypeName)] = \(sum)"
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Unary Law Factories

extension SIMDMathLaw where Input == Double, Output == Double {
    public static func monotonicity(_ direction: SIMDMonotonicity) -> Self {
        let kind: SIMDMathLawKind =
            direction == .nonDecreasing ? .monotonicityNonDecreasing : .monotonicityNonIncreasing
        return Self(kind: kind) { context, reportFailure in
            if context.pointsOfInterest.isEmpty {
                reportFailure("\(context.opName) monotonic op must declare pointsOfInterest")
                return
            }
            if let domain = context.domains.first {
                for anchor in context.pointsOfInterest where domain.contains(anchor) {
                    let window = SIMDIEEE754.anchorULPNeighborhood(
                        around: anchor,
                        denseRadius: SIMDMathPropertyConfig.anchorDenseRadius,
                        includePrimeStrides: true
                    ).filter { domain.contains($0) }.sorted()
                    Self.verifySortedMonotonicity(
                        context, sortedInputs: window, direction: direction, checkCodomain: true,
                        reportFailure: reportFailure
                    )
                }
            }
            Self.verifySortedMonotonicity(
                context,
                sortedInputs: context.samples.filter(\.isFinite).sorted(),
                direction: direction,
                checkCodomain: false,
                reportFailure: reportFailure
            )
        }
    }

    private static func verifySortedMonotonicity(
        _ context: SIMDMathLawContext<Double, Double>,
        sortedInputs: [Double],
        direction: SIMDMonotonicity,
        checkCodomain: Bool,
        reportFailure: (String) -> Void
    ) {
        let count = sortedInputs.count
        guard count >= 2 else { return }
        for width in SIMDEvaluationWidth.allCases {
            let lanes = width.laneCount
            var outputs: [Double] = []
            outputs.reserveCapacity(count)
            for base in stride(from: 0, to: count, by: lanes) {
                let batch = (0..<lanes).map { lane in sortedInputs[Swift.min(base + lane, count - 1)] }
                let out = context.evaluateLanes(width, batch)
                for lane in 0..<lanes where base + lane < count {
                    if checkCodomain, !context.containsOutput(out[lane]) {
                        reportFailure(
                            "\(context.opName) codomain violated [\(width.swiftTypeName)] at x=\(batch[lane]): \(out[lane])"
                        )
                    }
                    outputs.append(out[lane])
                }
            }
            for idx in 1..<outputs.count {
                let ok =
                    direction == .nonDecreasing
                    ? outputs[idx - 1] <= outputs[idx]
                    : outputs[idx - 1] >= outputs[idx]
                if !ok {
                    reportFailure(
                        "\(context.opName) monotonicity [\(width.swiftTypeName)] violated: f(\(sortedInputs[idx - 1]))=\(outputs[idx - 1]) vs f(\(sortedInputs[idx]))=\(outputs[idx])"
                    )
                }
            }
        }
    }

    public static func parity(_ parity: SIMDParity) -> Self {
        let kind: SIMDMathLawKind = parity == .odd ? .parityOdd : .parityEven
        return Self(kind: kind) { context, reportFailure in
            context.forEachBatchAllWidths(inputs: context.samples) { width, batch, pos in
                let neg = context.evaluateLanes(width, batch.map { -$0 })
                for lane in 0..<width.laneCount {
                    let expected = parity == .odd ? -pos[lane] : pos[lane]
                    if neg[lane] != expected {
                        reportFailure(
                            "\(context.opName) \(parity) parity [\(width.swiftTypeName)] failed at x=\(batch[lane])"
                        )
                    }
                }
            }
        }
    }

    public static func inverse(
        of forward: SIMDUnaryOperation,
        branch: SIMDInverseBranch = .unrestricted
    ) -> Self {
        Self.inverseRoundTrip(
            forwardName: forward.rawValue,
            forwardMaxULP: forward.spec.maxULP,
            branch: branch,
            containsInput: { domains, value in domains.first?.contains(value) ?? true },
            extractScalar: { $0 },
            replaceScalar: { _, value in value },
            evaluateForward: { width, batch in forward.evaluateLanes(at: width, inputs: batch) }
        )
    }

    public static func unitComplement(of partner: SIMDUnaryOperation) -> Self {
        Self.unitComplementEngine(
            partnerName: partner.rawValue,
            partnerMaxULP: partner.spec.maxULP,
            toleranceScale: 1,
            filter: { domains, value in
                (domains.first?.contains(value) ?? true) && partner.spec.mathProperties.domain.contains(value)
            },
            evaluatePartner: { width, batch in partner.evaluateLanes(at: width, inputs: batch) }
        )
    }

    /// Euler's reflection identity for `lgamma`: `lgamma(x) + lgamma(1 - x) == log(π / |sinpi(x)|)`.
    public static func eulerReflection() -> Self {
        Self(kind: .eulerReflection) { context, reportFailure in
            let valid = context.samples.filter { x in
                x < 0.0 && x > -1.0e12 && Swift.abs(x - x.rounded()) > 1.0e-6
            }
            guard !valid.isEmpty else { return }
            context.forEachBatchAllWidths(inputs: valid) { width, batch, lgX in
                let lg1mX = context.evaluateLanes(width, batch.map { 1.0 - $0 })
                let sinPi = SIMDUnaryOperation.sinpi.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<width.laneCount {
                    let sinMag = Swift.abs(sinPi[lane])
                    guard sinMag > 0.0 else { continue }
                    let lhs = lgX[lane] + lg1mX[lane]
                    let rhs = SIMDUnaryOperation.log.evaluate(Double.pi / sinMag)
                    guard lhs.isFinite, rhs.isFinite else { continue }
                    let scale = Swift.max(
                        1.0,
                        Swift.max(Swift.abs(lgX[lane]), Swift.max(Swift.abs(lg1mX[lane]), Swift.abs(rhs)))
                    )
                    if Swift.abs(lhs - rhs) > SIMDMathPropertyConfig.eulerReflectionRelTol * scale {
                        reportFailure(
                            "\(context.opName) Euler reflection [\(width.swiftTypeName)] failed at x=\(batch[lane]): \(lhs) vs \(rhs)"
                        )
                    }
                }
            }
        }
    }
}

// MARK: - Binary Law Factories

extension SIMDMathLaw where Input == BinaryInput, Output == Double {
    public static func commutativity() -> Self {
        Self(kind: .commutativity) { context, reportFailure in
            context.forEachBatchAllWidths(inputs: context.samples) { width, batch, ab in
                let swapped = batch.map { BinaryInput(a: $0.b, b: $0.a) }
                let ba = context.evaluateLanes(width, swapped)
                for lane in 0..<width.laneCount
                where !SIMDIEEE754.bitIdenticalOrBothNaN(ab[lane], ba[lane]) {
                    reportFailure(
                        "\(context.opName) commutativity [\(width.swiftTypeName)] failed for (\(batch[lane].a), \(batch[lane].b))"
                    )
                }
            }
        }
    }

    public static func inverse(
        of forward: SIMDBinaryOperation,
        branch: SIMDInverseBranch = .unrestricted
    ) -> Self {
        Self.inverseRoundTrip(
            forwardName: forward.rawValue,
            forwardMaxULP: forward.spec.maxULP,
            branch: branch,
            containsInput: { domains, input in
                domains.count < 2 || (domains[0].contains(input.a) && domains[1].contains(input.b))
            },
            extractScalar: \.a,
            replaceScalar: { input, value in BinaryInput(a: value, b: input.b) },
            evaluateForward: { width, batch in forward.evaluateLanes(at: width, inputs: batch) }
        )
    }

    public static func unitComplement(of partner: SIMDBinaryOperation) -> Self {
        Self.unitComplementEngine(
            partnerName: partner.rawValue,
            partnerMaxULP: partner.spec.maxULP,
            toleranceScale: 2,
            filter: { _, _ in true },
            evaluatePartner: { width, batch in partner.evaluateLanes(at: width, inputs: batch) }
        )
    }
}

// MARK: - Ternary Law Factories

extension SIMDMathLaw where Input == TernaryInput, Output == Double {
    public static func inverse(
        of forward: SIMDTernaryOperation,
        branch: SIMDInverseBranch = .unrestricted
    ) -> Self {
        Self.inverseRoundTrip(
            forwardName: forward.rawValue,
            forwardMaxULP: forward.spec.maxULP,
            branch: branch,
            containsInput: { domains, input in
                domains.count < 3
                    || (domains[0].contains(input.a) && domains[1].contains(input.b)
                        && domains[2].contains(input.c))
            },
            extractScalar: \.a,
            replaceScalar: { input, value in TernaryInput(a: value, b: input.b, c: input.c) },
            evaluateForward: { width, batch in forward.evaluateLanes(at: width, inputs: batch) }
        )
    }

    /// Verifies `clamp(clamp(x, lo, hi), lo, hi) == clamp(x, lo, hi)` and `lo <= out <= hi` when `lo <= hi`.
    public static func clampBoundsAndIdempotence() -> Self {
        Self(kind: .clampBoundsAndIdempotence) { context, reportFailure in
            context.forEachBatchAllWidths(inputs: context.samples) { width, batch, out in
                let reapplied = (0..<width.laneCount).map { lane in
                    TernaryInput(a: out[lane], b: batch[lane].b, c: batch[lane].c)
                }
                let idem = context.evaluateLanes(width, reapplied)
                for lane in 0..<width.laneCount {
                    if !SIMDIEEE754.bitIdenticalOrBothNaN(idem[lane], out[lane]) {
                        reportFailure(
                            "\(context.opName) idempotence [\(width.swiftTypeName)] failed at \(batch[lane])"
                        )
                    }
                    if batch[lane].b <= batch[lane].c, !out[lane].isNaN,
                        !(out[lane] >= batch[lane].b && out[lane] <= batch[lane].c)
                    {
                        reportFailure(
                            "\(context.opName) bounds [\(width.swiftTypeName)] failed at \(batch[lane]): \(out[lane])"
                        )
                    }
                }
            }
        }
    }

    /// Beta symmetry/reflection identity: `I_x(a, b) + I_{1 - x}(b, a) == 1`.
    public static func betaReflection() -> Self {
        Self(kind: .betaReflection) { context, reportFailure in
            let valid = SIMDMathLawContext<TernaryInput, Double>.strideSelect(
                context.samples.compactMap { trip -> (TernaryInput, TernaryInput)? in
                    guard trip.a > 0.0, trip.a < 1.0, trip.b > 0.0, trip.c > 0.0, trip.b.isFinite, trip.c.isFinite
                    else { return nil }
                    let y = 1.0 - trip.a
                    let xExact = 1.0 - y
                    guard y > 0.0, y < 1.0, xExact > 0.0, xExact < 1.0 else { return nil }
                    return (
                        TernaryInput(a: xExact, b: trip.b, c: trip.c),
                        TernaryInput(a: y, b: trip.c, c: trip.b)
                    )
                },
                maxCount: SIMDMathPropertyConfig.stridedSampleCap
            )
            guard !valid.isEmpty else { return }
            let tol = context.maxULP * 4 + SIMDMathPropertyConfig.betaReflectionTolerancePad
            SIMDEvaluationWidth.forEachWrappedBatchAllWidths(of: valid) { width, batch, _ in
                let lhsBatch = batch.map(\.0)
                let rhsBatch = batch.map(\.1)
                let lhs = context.evaluateLanes(width, lhsBatch)
                let rhs = context.evaluateLanes(width, rhsBatch)
                for lane in 0..<width.laneCount {
                    let sum = lhs[lane] + rhs[lane]
                    if SIMDIEEE754.ulpDistance(sum, 1.0) > tol {
                        reportFailure(
                            "\(context.opName) beta reflection [\(width.swiftTypeName)] at \(lhsBatch[lane]) = \(sum)"
                        )
                    }
                }
            }
        }
    }

    /// Beta inverse symmetric midpoint identity: `I_{0.5}^{-1}(a, a) == 0.5`.
    public static func betaSymmetricMidpoint() -> Self {
        Self(kind: .betaSymmetricMidpoint) { context, reportFailure in
            guard context.domains.count >= 2 else { return }
            let shapeInputs = context.domains[1].sampleStratifiedCorpus(
                count: SIMDMathPropertyConfig.stridedSampleCap,
                seed: 0xC300_5555,
                focusRange: nil,
                pointsOfInterest: context.pointsOfInterest.map(\.b)
            ).filter { $0 > 0.0 && $0.isFinite }.map { shape in
                TernaryInput(a: 0.5, b: shape, c: shape)
            }
            guard !shapeInputs.isEmpty else { return }
            context.forEachBatchAllWidths(inputs: shapeInputs) { width, batch, out in
                for lane in 0..<width.laneCount where out[lane] != 0.5 {
                    reportFailure(
                        "\(context.opName) midpoint [\(width.swiftTypeName)] at a=\(batch[lane].b) = \(out[lane])"
                    )
                }
            }
        }
    }
}

// MARK: - Dual-Unary Law Factories

extension SIMDMathLaw where Input == Double, Output == DualOutput {
    private static func declaredParity(of op: SIMDUnaryOperation) -> SIMDParity? {
        for law in op.spec.mathProperties.laws {
            if law.kind == .parityOdd { return .odd }
            if law.kind == .parityEven { return .even }
        }
        return nil
    }

    private static func expandedDualInputs(
        _ context: SIMDMathLawContext<Double, DualOutput>
    ) -> [Double] {
        var inputs = context.samples
        guard let domain = context.domains.first else { return inputs }
        for anchor in context.pointsOfInterest {
            inputs.append(
                contentsOf: SIMDIEEE754.anchorULPNeighborhood(
                    around: anchor,
                    denseRadius: SIMDMathPropertyConfig.anchorDenseRadius,
                    includePrimeStrides: true
                ).filter { domain.contains($0) })
        }
        return inputs
    }

    public static func dualComponentConsistency(
        first: SIMDUnaryOperation,
        second: SIMDUnaryOperation
    ) -> Self {
        let detail = "\(first.rawValue),\(second.rawValue)"
        return Self(kind: .dualComponentConsistency, detail: detail) { context, reportFailure in
            let inputs = Self.expandedDualInputs(context)
            let firstTol = Swift.max(context.maxULP, first.spec.maxULP)
            let secondTol = Swift.max(context.maxULP, second.spec.maxULP)
            let firstParity = Self.declaredParity(of: first)
            let secondParity = Self.declaredParity(of: second)
            context.forEachBatchAllWidths(inputs: inputs) { width, batch, dualOut in
                let negOut = context.evaluateLanes(width, batch.map { -$0 })
                let firstRef = first.evaluateLanes(at: width, inputs: batch)
                let secondRef = second.evaluateLanes(at: width, inputs: batch)
                for lane in 0..<width.laneCount {
                    if let firstParity {
                        let expected = firstParity == .odd ? -dualOut[lane].first : dualOut[lane].first
                        if negOut[lane].first != expected {
                            reportFailure(
                                "\(context.opName).first \(firstParity) parity [\(width.swiftTypeName)] failed at x=\(batch[lane])"
                            )
                        }
                    }
                    if let secondParity {
                        let expected = secondParity == .odd ? -dualOut[lane].second : dualOut[lane].second
                        if negOut[lane].second != expected {
                            reportFailure(
                                "\(context.opName).second \(secondParity) parity [\(width.swiftTypeName)] failed at x=\(batch[lane])"
                            )
                        }
                    }
                    if !ExpectedIEEE754Result.fromOracle(firstRef[lane], maxULP: firstTol).matches(
                        dualOut[lane].first
                    ) {
                        reportFailure(
                            "\(context.opName).first != \(first.rawValue) [\(width.swiftTypeName)] at x=\(batch[lane])"
                        )
                    }
                    if !ExpectedIEEE754Result.fromOracle(secondRef[lane], maxULP: secondTol).matches(
                        dualOut[lane].second
                    ) {
                        reportFailure(
                            "\(context.opName).second != \(second.rawValue) [\(width.swiftTypeName)] at x=\(batch[lane])"
                        )
                    }
                }
            }
        }
    }

    /// Pythagorean identity for dual sine/cosine operations: `first² + second² ≈ 1`.
    public static func pythagoreanIdentity() -> Self {
        Self(kind: .pythagoreanIdentity) { context, reportFailure in
            let inputs = Self.expandedDualInputs(context)
            context.forEachBatchAllWidths(inputs: inputs) { width, batch, out in
                for lane in 0..<width.laneCount {
                    let norm2 = out[lane].first * out[lane].first + out[lane].second * out[lane].second
                    if SIMDIEEE754.ulpDistance(norm2, 1.0) > SIMDMathPropertyConfig.pythagoreanMaxULP {
                        reportFailure(
                            "\(context.opName) norm2=\(norm2) [\(width.swiftTypeName)] at x=\(batch[lane])"
                        )
                    }
                }
            }
        }
    }
}
