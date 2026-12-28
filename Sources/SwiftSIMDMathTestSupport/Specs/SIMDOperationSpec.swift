public import _SIMDTesting

// MARK: - Shared Domain, Codomain & Hardware Complexity Contracts

/// Single-source-of-truth hardware complexity classification for every cataloged operation.
///
/// - `.hardwareTrivial`: lowers directly to a handful of native hardware/NEON instructions,
///   where `~1.00x` parity against vendor intrinsics is the physical ceiling and microbenchmark
///   jitter dominates ratios. Orthogonal to `maxULP` (numerical accuracy is enforced by each
///   operation's spec contract, not by hardware complexity).
/// - `.algorithmic`: non-trivial mathematical kernel (transcendental, polynomial, table-driven,
///   or iterative), where `SIMDBench` flags low headroom (`< 1.10x`) as `[WARN]`.
public enum SIMDHardwareComplexity: Sendable, Equatable, CaseIterable {
    case hardwareTrivial
    case algorithmic
}

/// Operating system platform targeted by external quality and performance baselines.
public enum SIMDTargetPlatform: String, Sendable, CaseIterable, Hashable {
    case macOS
    case linux
    case windows

    public static var current: Self {
        #if os(macOS)
            .macOS
        #elseif os(Linux)
            .linux
        #elseif os(Windows)
            .windows
        #else
            #error("Unsupported target platform")
        #endif
    }
}

/// Authoritative accuracy reference baseline used by `Tools/MPFRAudit` for a cataloged operation.
public enum SIMDQualityBaseline: String, Sendable, CaseIterable, Equatable {
    /// Raw GNU MPFR (`mpfr.h`, 256-bit rounding).
    case mpfr
    /// Boost.Math evaluated on a 50-digit (~166-bit) GNU MPFR multiprecision backend.
    case boostMPFR
    /// Exact algebraic / IEEE-754-2019 specification (`SIMDExactReferenceOracles`).
    case exactIEEE754

    public var supportedPlatforms: Set<SIMDTargetPlatform> {
        switch self {
        case .mpfr, .boostMPFR, .exactIEEE754: Set(SIMDTargetPlatform.allCases)
        }
    }

    public var displayTag: String {
        switch self {
        case .mpfr: "MPFR"
        case .boostMPFR: "Boost"
        case .exactIEEE754: "Exact"
        }
    }

    public var maxAllowedContractULP: UInt64 {
        switch self {
        case .exactIEEE754: 0
        case .mpfr: 2
        case .boostMPFR: 256
        }
    }
}

/// Whether a concrete performance baseline executes vectorized SIMD or scalar-only code.
public enum SIMDPerformanceBaselineVectorization: String, Sendable, Equatable {
    /// Native SIMD vector baseline (compared head-to-head per SIMD width `SIMD2`/`SIMD4`/`SIMD8`).
    case vectorized
    /// Scalar-only baseline (benchmarked scalar `Double` vs scalar C/C++, plus SIMD width scaling vs `Double`).
    case scalarOnly
}

/// Concrete external performance baseline resolved for a specific OS/architecture.
public enum SIMDPerformanceBaseline: String, Sendable, CaseIterable, Equatable {
    case appleSIMD = "Apple"
    case sleef = "SLEEF"
    case neon = "NEON"
    case avx2 = "AVX2"
    case boostMath = "Boost"

    public var supportedPlatforms: Set<SIMDTargetPlatform> {
        switch self {
        case .appleSIMD: [.macOS]
        case .sleef, .neon, .avx2: [.linux, .windows]
        case .boostMath: Set(SIMDTargetPlatform.allCases)
        }
    }

    public var vectorization: SIMDPerformanceBaselineVectorization {
        switch self {
        case .appleSIMD, .sleef, .neon, .avx2: .vectorized
        case .boostMath: .scalarOnly
        }
    }
}

/// Authoritative throughput baseline family used by `Tools/SIMDBench` for a cataloged operation.
public enum SIMDPerformanceBaselineFamily: String, Sendable, CaseIterable, Equatable {
    /// Apple `<simd/simd.h>` (macOS) or SLEEF inline headers (Linux/Windows).
    case vectorMath
    /// Apple `<simd/simd.h>` (macOS) or native NEON/AVX2 intrinsics (Linux/Windows).
    case hardwareIntrinsic
    /// Boost.Math C++ `double` reference implementations (scalar-only, cross-platform).
    case boostMath

    public func resolvedBaseline(for platform: SIMDTargetPlatform = .current) -> SIMDPerformanceBaseline {
        switch self {
        case .vectorMath:
            switch platform {
            case .macOS: .appleSIMD
            case .linux, .windows: .sleef
            }

        case .hardwareIntrinsic:
            switch platform {
            case .macOS:
                .appleSIMD

            case .linux, .windows:
                #if arch(x86_64)
                    .avx2
                #else
                    .neon
                #endif
            }

        case .boostMath:
            .boostMath
        }
    }
}

/// Unified external baseline descriptor covering both quality (accuracy) and performance tools.
public enum SIMDBaseline: Sendable, Equatable {
    case quality(SIMDQualityBaseline)
    case performance(SIMDPerformanceBaseline)

    public var supportedPlatforms: Set<SIMDTargetPlatform> {
        switch self {
        case .quality(let baseline): baseline.supportedPlatforms
        case .performance(let baseline): baseline.supportedPlatforms
        }
    }

    public func isSupported(on platform: SIMDTargetPlatform = .current) -> Bool {
        supportedPlatforms.contains(platform)
    }
}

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

/// Mathematical domain of a unary operation over finite `Double` inputs.
public enum SIMDUnaryDomain: Sendable {
    case allFinite
    case positive
    case greaterThanMinusOne
    case unitClosed
    case unitOpen
    case atLeastOne
    case nonPoleReal

    public func contains(_ x: Double) -> Bool {
        guard x.isFinite else { return false }
        return switch self {
        case .allFinite: true
        case .positive: x > 0.0
        case .greaterThanMinusOne: x > -1.0
        case .unitClosed: x >= -1.0 && x <= 1.0
        case .unitOpen: x > -1.0 && x < 1.0
        case .atLeastOne: x >= 1.0
        case .nonPoleReal: x > 0.0 || x != x.rounded(.down)
        }
    }
}

/// Mathematical codomain contract of an operation (accepts `NaN` for out-of-domain inputs).
public enum SIMDCodomain: Sendable {
    case unbounded
    case nonNegative
    case atLeast(Double)
    case closed(ClosedRange<Double>)
    case halfOpenUpper(low: Double, high: Double)
    case discreteSet([Double])

    public func contains(_ y: Double) -> Bool {
        if y.isNaN { return true }
        return switch self {
        case .unbounded: true
        case .nonNegative: y >= 0.0
        case .atLeast(let low): y >= low
        case .closed(let range): y >= range.lowerBound && y <= range.upperBound
        case let .halfOpenUpper(low, high): y >= low && y < high
        case .discreteSet(let values): values.contains(y)
        }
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

// MARK: - Regime & Cold-Path Contracts

/// Named runtime branch regime pairing a domain predicate (used by guard tests and divergent
/// benchmark tables) with representative `anchors` that satisfy it and feed `criticalAnchors`.
public struct SIMDRegime<Input: Sendable>: Sendable {
    public let name: String
    public let anchors: [Input]
    private let matcher: @Sendable (Input) -> Bool

    public init(_ name: String, anchors: [Input], matches: @escaping @Sendable (Input) -> Bool) {
        self.name = name
        self.anchors = anchors
        self.matcher = matches
    }

    public func matches(_ input: Input) -> Bool {
        matcher(input)
    }
}

/// Compile-time exhaustive classification of *when* an operation branches into slow or piecewise math
/// (validated against `Sources/SwiftSIMDMath` and enforced by divergent benchmarks; distinct from
/// `boundaryAnchors`, which list accuracy-critical inputs regardless of branching).
public enum SIMDColdPathContract<Input: Sendable>: Sendable {
    /// Purely branchless implementation with no cold-path branch.
    case branchless
    /// Cold path exists only for non-finite or accumulator-overflowing outputs (`±Inf`, `NaN`, or `>= 1e307`).
    case nonFiniteOrOverflowOnly
    /// Finite, accumulator-safe cold and/or fast piecewise regimes that divergent benchmark tables must cover.
    case finiteRegimes(cold: [SIMDRegime<Input>] = [], fast: [SIMDRegime<Input>] = [])

    public var isBranchless: Bool {
        if case .branchless = self { return true }
        return false
    }

    public var coldRegimes: [SIMDRegime<Input>] {
        if case .finiteRegimes(let cold, _) = self { return cold }
        return []
    }

    public var allFiniteRegimes: [SIMDRegime<Input>] {
        if case let .finiteRegimes(cold, fast) = self { return cold + fast }
        return []
    }
}

// MARK: - Dual Output Expected Result & Generic IEEE-754 Spec Container

public struct DualExpectedResult: Sendable {
    public let first: ExpectedIEEE754Result
    public let second: ExpectedIEEE754Result

    public init(first: ExpectedIEEE754Result, second: ExpectedIEEE754Result) {
        self.first = first
        self.second = second
    }
}

/// Generic IEEE-754 special-value class matrix container parameterized by input and expected-result types.
public struct SIMDIEEE754Spec<Input: Sendable, Expected: Sendable>: Sendable {
    public let classMatrixCases: [(Input, Expected)]

    public init(classMatrixCases: [(Input, Expected)]) {
        self.classMatrixCases = classMatrixCases
    }
}

public typealias UnaryIEEE754Spec = SIMDIEEE754Spec<Double, ExpectedIEEE754Result>
public typealias BinaryIEEE754Spec = SIMDIEEE754Spec<BinaryInput, ExpectedIEEE754Result>
public typealias TernaryIEEE754Spec = SIMDIEEE754Spec<TernaryInput, ExpectedIEEE754Result>
public typealias DualUnaryIEEE754Spec = SIMDIEEE754Spec<Double, DualExpectedResult>

extension SIMDIEEE754Spec where Input == Double, Expected == ExpectedIEEE754Result {
    public init(
        extraPoles: [(Double, ExpectedIEEE754Result)] = [],
        classExpectation: (IEEE754Class) -> ExpectedIEEE754Result
    ) {
        self.classMatrixCases = IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) } + extraPoles
    }

    public init(
        extraPoles: [(Double, ExpectedIEEE754Result)] = [],
        maxULP: UInt64 = 0,
        oracle: (Double) -> Double
    ) {
        self.classMatrixCases =
            IEEE754Class.allCases.map { cls in
                let x = cls.representative
                return (x, ExpectedIEEE754Result.fromOracle(oracle(x), maxULP: maxULP))
            } + extraPoles
    }
}

extension SIMDIEEE754Spec where Input == BinaryInput, Expected == ExpectedIEEE754Result {
    public init(
        extraPoles: [(BinaryInput, ExpectedIEEE754Result)] = [],
        classExpectation: (IEEE754Class, IEEE754Class) -> ExpectedIEEE754Result
    ) {
        let count = IEEE754Class.allCases.count
        var matrix: [(BinaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(count * count + extraPoles.count)
        for aCls in IEEE754Class.allCases {
            for bCls in IEEE754Class.allCases {
                let input = BinaryInput(a: aCls.representative, b: bCls.representative)
                matrix.append((input, classExpectation(aCls, bCls)))
            }
        }
        matrix.append(contentsOf: extraPoles)
        self.classMatrixCases = matrix
    }

    public init(
        extraPoles: [(BinaryInput, ExpectedIEEE754Result)] = [],
        maxULP: UInt64 = 0,
        oracle: (Double, Double) -> Double
    ) {
        let count = IEEE754Class.allCases.count
        var matrix: [(BinaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(count * count + extraPoles.count)
        for aCls in IEEE754Class.allCases {
            for bCls in IEEE754Class.allCases {
                let input = BinaryInput(a: aCls.representative, b: bCls.representative)
                matrix.append((input, ExpectedIEEE754Result.fromOracle(oracle(input.a, input.b), maxULP: maxULP)))
            }
        }
        matrix.append(contentsOf: extraPoles)
        self.classMatrixCases = matrix
    }
}

extension SIMDIEEE754Spec where Input == TernaryInput, Expected == ExpectedIEEE754Result {
    public init(
        extraPoles: [(TernaryInput, ExpectedIEEE754Result)] = [],
        classExpectation: (IEEE754Class, IEEE754Class, IEEE754Class) -> ExpectedIEEE754Result
    ) {
        let count = IEEE754Class.allCases.count
        var matrix: [(TernaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(count * count * count + extraPoles.count)
        for xCls in IEEE754Class.allCases {
            for loCls in IEEE754Class.allCases {
                for hiCls in IEEE754Class.allCases {
                    let input = TernaryInput(
                        x: xCls.representative, lower: loCls.representative, upper: hiCls.representative)
                    matrix.append((input, classExpectation(xCls, loCls, hiCls)))
                }
            }
        }
        matrix.append(contentsOf: extraPoles)
        self.classMatrixCases = matrix
    }

    public init(
        extraPoles: [(TernaryInput, ExpectedIEEE754Result)] = [],
        maxULP: UInt64 = 0,
        oracle: (Double, Double, Double) -> Double
    ) {
        let count = IEEE754Class.allCases.count
        var matrix: [(TernaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(count * count * count + extraPoles.count)
        for xCls in IEEE754Class.allCases {
            for loCls in IEEE754Class.allCases {
                for hiCls in IEEE754Class.allCases {
                    let input = TernaryInput(
                        x: xCls.representative, lower: loCls.representative, upper: hiCls.representative)
                    let ref = oracle(input.x, input.lower, input.upper)
                    matrix.append((input, ExpectedIEEE754Result.fromOracle(ref, maxULP: maxULP)))
                }
            }
        }
        matrix.append(contentsOf: extraPoles)
        self.classMatrixCases = matrix
    }
}

extension SIMDIEEE754Spec where Input == Double, Expected == DualExpectedResult {
    public init(
        extraPoles: [(Double, DualExpectedResult)] = [],
        classExpectation: (IEEE754Class) -> DualExpectedResult
    ) {
        self.classMatrixCases = IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) } + extraPoles
    }

    public init(
        extraPoles: [(Double, DualExpectedResult)] = [],
        maxULP: UInt64 = 0,
        oracle: (Double) -> DualOutput
    ) {
        self.classMatrixCases =
            IEEE754Class.allCases.map { cls in
                let x = cls.representative
                let ref = oracle(x)
                return (
                    x,
                    DualExpectedResult(
                        first: ExpectedIEEE754Result.fromOracle(ref.first, maxULP: maxULP),
                        second: ExpectedIEEE754Result.fromOracle(ref.second, maxULP: maxULP)
                    )
                )
            } + extraPoles
    }

    public init(combining first: UnaryIEEE754Spec, second: UnaryIEEE754Spec) {
        let classCount = IEEE754Class.allCases.count
        precondition(
            first.classMatrixCases.count >= classCount && second.classMatrixCases.count >= classCount,
            "Combining UnaryIEEE754Spec requires at least \(classCount) class matrix cases"
        )
        self.classMatrixCases = zip(
            first.classMatrixCases.prefix(classCount),
            second.classMatrixCases.prefix(classCount)
        ).map { lhs, rhs in
            precondition(lhs.0.bitPattern == rhs.0.bitPattern, "Combined unary specs must share IEEE754Class order")
            return (lhs.0, DualExpectedResult(first: lhs.1, second: rhs.1))
        }
    }
}

// MARK: - Unified Per-Operation Spec Containers

public struct SIMDUnarySpec: SIMDOperationSpecMetadata {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let domain: SIMDUnaryDomain
    public let codomain: SIMDCodomain
    public let nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance?
    public let coldPathContract: SIMDColdPathContract<Double>
    public let boundaryAnchors: [Double]
    public let ieee754Spec: UnaryIEEE754Spec

    public var criticalAnchors: [Double] {
        coldPathContract.allFiniteRegimes.flatMap(\.anchors) + boundaryAnchors
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        domain: SIMDUnaryDomain,
        codomain: SIMDCodomain,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        coldPathContract: SIMDColdPathContract<Double>,
        boundaryAnchors: [Double] = [],
        ieee754Spec: UnaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.domain = domain
        self.codomain = codomain
        self.nearZeroNegativeAbsTolerance = nearZeroNegativeAbsTolerance
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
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
        let expected = vector.expected
        guard vector.input < 0.0, actual.isFinite, expected.isFinite, !(expected == 0.0 && actual == 0.0) else {
            return false
        }
        return Swift.abs(expected) < nearZero.absThreshold
            && Swift.abs(actual - expected) <= nearZero.absTolerance
    }
}

public struct SIMDBinarySpec: SIMDOperationSpecMetadata {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let codomain: SIMDCodomain
    public let coldPathContract: SIMDColdPathContract<(Double, Double)>
    public let boundaryAnchors: [(Double, Double)]
    public let ieee754Spec: BinaryIEEE754Spec

    public var criticalAnchors: [(Double, Double)] {
        coldPathContract.allFiniteRegimes.flatMap(\.anchors) + boundaryAnchors
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        codomain: SIMDCodomain,
        coldPathContract: SIMDColdPathContract<(Double, Double)>,
        boundaryAnchors: [(Double, Double)] = [],
        ieee754Spec: BinaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.codomain = codomain
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: BinaryGoldenVector, actual: Double) -> Bool {
        SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
    }
}

public struct SIMDTernarySpec: SIMDOperationSpecMetadata {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let codomain: SIMDCodomain
    public let coldPathContract: SIMDColdPathContract<(Double, Double, Double)>
    public let boundaryAnchors: [(Double, Double, Double)]
    public let ieee754Spec: TernaryIEEE754Spec

    public var criticalAnchors: [(Double, Double, Double)] {
        coldPathContract.allFiniteRegimes.flatMap(\.anchors) + boundaryAnchors
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .hardwareIntrinsic,
        codomain: SIMDCodomain,
        coldPathContract: SIMDColdPathContract<(Double, Double, Double)>,
        boundaryAnchors: [(Double, Double, Double)] = [],
        ieee754Spec: TernaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.codomain = codomain
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: TernaryGoldenVector, actual: Double) -> Bool {
        SIMDIEEE754.matchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP)
    }
}

public struct SIMDDualUnarySpec: SIMDOperationSpecMetadata {
    public let maxULP: UInt64
    public let hardwareComplexity: SIMDHardwareComplexity
    public let qualityBaseline: SIMDQualityBaseline
    public let performanceBaselineFamily: SIMDPerformanceBaselineFamily
    public let domain: SIMDUnaryDomain
    public let codomain: (first: SIMDCodomain, second: SIMDCodomain)
    public let coldPathContract: SIMDColdPathContract<Double>
    public let boundaryAnchors: [Double]
    public let ieee754Spec: DualUnaryIEEE754Spec

    public var criticalAnchors: [Double] {
        coldPathContract.allFiniteRegimes.flatMap(\.anchors) + boundaryAnchors
    }

    public init(
        maxULP: UInt64,
        hardwareComplexity: SIMDHardwareComplexity = .algorithmic,
        qualityBaseline: SIMDQualityBaseline = .mpfr,
        performanceBaselineFamily: SIMDPerformanceBaselineFamily = .vectorMath,
        domain: SIMDUnaryDomain,
        codomain: (first: SIMDCodomain, second: SIMDCodomain),
        coldPathContract: SIMDColdPathContract<Double>,
        boundaryAnchors: [Double] = [],
        ieee754Spec: DualUnaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.hardwareComplexity = hardwareComplexity
        self.qualityBaseline = qualityBaseline
        self.performanceBaselineFamily = performanceBaselineFamily
        self.domain = domain
        self.codomain = codomain
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
    }

    /// Verifies `actual` against a golden vector using this operation's full accuracy contract.
    public func matchesGoldenVector(_ vector: DualUnaryGoldenVector, actual: DualOutput) -> Bool {
        SIMDIEEE754.matchesReference(actual.first, expectedBits: vector.expectedFirstBits, maxULP: vector.maxULP)
            && SIMDIEEE754.matchesReference(
                actual.second, expectedBits: vector.expectedSecondBits, maxULP: vector.maxULP)
    }
}

// MARK: - Shared Pre-Partitioned Trig & Pi-Trig Spec Anchors

enum SIMDSharedSpecAnchors {
    static let trigFastAnchors: [Double] = [
        -0x1.0p27.nextDown, -524_288.0.nextUp, -524_288.0, -524_288.0.nextDown,
        -Double.pi * 2.0, -Double.pi, -Double.pi * 0.5, -Double.pi * 0.25,
        -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
        Double.pi * 0.25, Double.pi * 0.5, Double.pi, Double.pi * 2.0,
        524_288.0.nextDown, 524_288.0, 524_288.0.nextUp,
        Double(bitPattern: 0x4164_5525_B1B6_F85C), 0x1.0p27.nextDown
    ]

    static let trigPayneHanekAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e200, -1.0e100, -1.0e22,
        -Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        -0x1.0p27.nextUp, -0x1.0p27, 0x1.0p27, 0x1.0p27.nextUp,
        7.43570781478630000e+13, 2.14112296674652000e+14,
        5.92078722874239300e+15, 6.13489952541704500e+15,
        Double(bitPattern: 0x43CE_3957_08F0_5C22),
        Double(bitPattern: 0x4679_397E_307C_D3AA),
        Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        Double(bitPattern: 0x7506_AC5B_262C_A1FF),
        Double(bitPattern: 0x7FE9_21FB_5444_2D18),
        1.0e22, 1.0e100, 1.0e200, 1.0e300, Double.greatestFiniteMagnitude
    ]

    static let piTrigAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52, -0x1.0p52 + 0.5,
        -2.5, -1.5, -1.0, -0.5, -0.25, -Double.leastNonzeroMagnitude, -0.0, 0.0,
        Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.5,
        0x1.0p50.nextDown, 0x1.0p50, 0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0,
        0x1.0p53, Double.greatestFiniteMagnitude
    ]
}
