public import _SIMDTesting

// MARK: - Operation Spec Metadata & Tolerance Contracts

/// Shared metadata contract required on every operation category's spec type.
public protocol SIMDOperationSpecMetadata: Sendable {
    var maxULP: UInt64 { get }
    var hardwareComplexity: SIMDHardwareComplexity { get }
    var qualityBaseline: SIMDQualityBaseline { get }
    var performanceBaselineFamily: SIMDPerformanceBaselineFamily { get }
}

extension SIMDOperationSpecMetadata {
    public var isHardwareTrivial: Bool {
        hardwareComplexity == .hardwareTrivial
    }

    public var resolvedPerformanceBaseline: SIMDPerformanceBaseline {
        performanceBaselineFamily.resolvedBaseline()
    }
}

/// Optional absolute-error tolerance for negative arguments near a zero of the target function
/// (for example `lgamma(x)` near negative roots where relative ULP blows up).
public struct SIMDNearZeroNegativeAbsTolerance: Sendable, Equatable {
    public let absThreshold: Double
    public let absTolerance: Double

    public init(absThreshold: Double, absTolerance: Double) {
        self.absThreshold = absThreshold
        self.absTolerance = absTolerance
    }
}

// MARK: - Unified Per-Operation Spec Containers

/// Shared axis-generic contract unifying per-axis cutoff derivation and `pointsOfInterest`
/// synthesis identically across all operation arities.
private protocol SIMDOperationAxisSpec {
    associatedtype Input: Sendable
    var axisDomains: [SIMDScalarDomain] { get }
    var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { get }
    var regimeContract: SIMDRegimeContract<Input> { get }
    func makeInput(fromAxes values: [Double]) -> Input
    func bitPatternKey(for input: Input) -> [UInt64]
}

extension SIMDOperationAxisSpec {
    /// Union of branchless mask/clamp cutoffs and runtime-branched regime boundary cutoffs for `axis`.
    func axisAllCutoffs(axis: Int) -> [SIMDThresholdProbe] {
        axisBranchlessCutoffs[axis] + regimeContract.regimeCutoffs(axis: axis)
    }

    /// Single-source-of-truth in-domain points of interest derived identically for every arity:
    /// per-axis domain landmarks + cutoff seam probes (holding sibling axes at `safeInteriorPoint`),
    /// followed by each declared regime's `representativeSamples`, deduplicated by IEEE-754 bit pattern.
    var derivedPointsOfInterest: [Input] {
        let base = axisDomains.map(\.safeInteriorPoint)
        var derived: [Input] = []
        for (axis, domain) in axisDomains.enumerated() {
            let cutoffProbes = axisAllCutoffs(axis: axis).flatMap(\.probes).filter { domain.contains($0) }
            let axisValues = SIMDDomainAnchorUtilities.dedupe(
                domain.inDomainPointsOfInterest + cutoffProbes,
                by: \.bitPattern
            )
            for value in axisValues {
                var coords = base
                coords[axis] = value
                derived.append(makeInput(fromAxes: coords))
            }
        }
        let combined = derived + regimeContract.allFiniteRegimes.flatMap(\.representativeSamples)
        return SIMDDomainAnchorUtilities.dedupe(combined, by: bitPatternKey)
    }
}

public struct SIMDUnarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    /// Non-branching SIMD mask/clamp seams (`replacing(with:where:)`); disjoint from `regimeContract.regimeCutoffs()`.
    public let branchlessCutoffs: [SIMDThresholdProbe]
    public let nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance?
    public let regimeContract: SIMDRegimeContract<Double>
    public let ieee754Spec: UnaryIEEE754Spec
    public let mathProperties: UnaryMathProperties

    /// Union of branchless mask/clamp cutoffs and runtime-branched regime boundary cutoffs.
    public var allCutoffs: [SIMDThresholdProbe] {
        axisAllCutoffs(axis: 0)
    }

    public var pointsOfInterest: [Double] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { mathProperties.domain.axes }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { [branchlessCutoffs] }
    fileprivate func makeInput(fromAxes values: [Double]) -> Double { values[0] }
    fileprivate func bitPatternKey(for input: Double) -> [UInt64] { [input.bitPattern] }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        branchlessCutoffs: [SIMDThresholdProbe] = [],
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        regimeContract: SIMDRegimeContract<Double>,
        ieee754Spec: UnaryIEEE754Spec,
        mathProperties: UnaryMathProperties
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.branchlessCutoffs = branchlessCutoffs
        self.nearZeroNegativeAbsTolerance = nearZeroNegativeAbsTolerance
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.mathProperties = mathProperties
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract
    /// (exact special-value semantics, ULP bound, and any negative near-zero absolute tolerance).
    public func matchesGoldenVector(_ vector: UnaryGoldenVector, actual: Double) -> Bool {
        if SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP) {
            return true
        }
        guard let nearZero = self.nearZeroNegativeAbsTolerance else {
            return false
        }
        let expected = Double(bitPattern: vector.expectedBits)
        guard vector.input < 0.0, actual.isFinite, expected.isFinite, !(expected == 0.0 && actual == 0.0) else {
            return false
        }
        return Swift.abs(expected) < nearZero.absThreshold
            && Swift.abs(actual - expected) <= nearZero.absTolerance
    }
}

public struct SIMDBinarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe])
    public let regimeContract: SIMDRegimeContract<(Double, Double)>
    public let ieee754Spec: BinaryIEEE754Spec
    public let mathProperties: BinaryMathProperties

    public var allCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe]) {
        (axisAllCutoffs(axis: 0), axisAllCutoffs(axis: 1))
    }

    public var pointsOfInterest: [(Double, Double)] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { mathProperties.domain.axes }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { [branchlessCutoffs.0, branchlessCutoffs.1] }
    fileprivate func makeInput(fromAxes values: [Double]) -> (Double, Double) { (values[0], values[1]) }
    fileprivate func bitPatternKey(for input: (Double, Double)) -> [UInt64] {
        [input.0.bitPattern, input.1.bitPattern]
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe]) = ([], []),
        regimeContract: SIMDRegimeContract<(Double, Double)>,
        ieee754Spec: BinaryIEEE754Spec,
        mathProperties: BinaryMathProperties
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.branchlessCutoffs = branchlessCutoffs
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.mathProperties = mathProperties
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: BinaryGoldenVector, actual: Double) -> Bool {
        SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
    }
}

public struct SIMDTernarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe], [SIMDThresholdProbe])
    public let regimeContract: SIMDRegimeContract<(Double, Double, Double)>
    public let ieee754Spec: TernaryIEEE754Spec
    public let mathProperties: TernaryMathProperties

    public var allCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe], [SIMDThresholdProbe]) {
        (axisAllCutoffs(axis: 0), axisAllCutoffs(axis: 1), axisAllCutoffs(axis: 2))
    }

    public var pointsOfInterest: [(Double, Double, Double)] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { mathProperties.domain.axes }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] {
        [branchlessCutoffs.0, branchlessCutoffs.1, branchlessCutoffs.2]
    }
    fileprivate func makeInput(fromAxes values: [Double]) -> (Double, Double, Double) {
        (values[0], values[1], values[2])
    }
    fileprivate func bitPatternKey(for input: (Double, Double, Double)) -> [UInt64] {
        [input.0.bitPattern, input.1.bitPattern, input.2.bitPattern]
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .hardwareIntrinsic,
        branchlessCutoffs: ([SIMDThresholdProbe], [SIMDThresholdProbe], [SIMDThresholdProbe]) = ([], [], []),
        regimeContract: SIMDRegimeContract<(Double, Double, Double)>,
        ieee754Spec: TernaryIEEE754Spec,
        mathProperties: TernaryMathProperties
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.branchlessCutoffs = branchlessCutoffs
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.mathProperties = mathProperties
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: TernaryGoldenVector, actual: Double) -> Bool {
        SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
    }
}

public struct SIMDDualUnarySpec: SIMDOperationSpecMetadata, SIMDOperationAxisSpec {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let branchlessCutoffs: [SIMDThresholdProbe]
    public let regimeContract: SIMDRegimeContract<Double>
    public let ieee754Spec: DualUnaryIEEE754Spec
    public let mathProperties: DualUnaryMathProperties

    public var allCutoffs: [SIMDThresholdProbe] {
        axisAllCutoffs(axis: 0)
    }

    public var pointsOfInterest: [Double] {
        derivedPointsOfInterest
    }

    fileprivate var axisDomains: [SIMDScalarDomain] { mathProperties.domain.axes }
    fileprivate var axisBranchlessCutoffs: [[SIMDThresholdProbe]] { [branchlessCutoffs] }
    fileprivate func makeInput(fromAxes values: [Double]) -> Double { values[0] }
    fileprivate func bitPatternKey(for input: Double) -> [UInt64] { [input.bitPattern] }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        branchlessCutoffs: [SIMDThresholdProbe] = [],
        regimeContract: SIMDRegimeContract<Double>,
        ieee754Spec: DualUnaryIEEE754Spec,
        mathProperties: DualUnaryMathProperties
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.branchlessCutoffs = branchlessCutoffs
        self.regimeContract = regimeContract
        self.ieee754Spec = ieee754Spec
        self.mathProperties = mathProperties
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: DualUnaryGoldenVector, actual: DualOutput) -> Bool {
        SIMDIEEE754.matchesReference(actual.first, expectedBits: vector.expectedFirstBits, maxULP: vector.maxULP)
            && SIMDIEEE754.matchesReference(
                actual.second, expectedBits: vector.expectedSecondBits, maxULP: vector.maxULP)
    }
}

// MARK: - Stable Anchor Deduplication

private enum SIMDDomainAnchorUtilities {
    static func dedupe<T, Key: Hashable>(_ values: [T], by key: (T) -> Key) -> [T] {
        var seen = Set<Key>()
        seen.reserveCapacity(values.count)
        var out: [T] = []
        out.reserveCapacity(values.count)
        for value in values where seen.insert(key(value)).inserted {
            out.append(value)
        }
        return out
    }
}
