// MARK: - Shared Domain & Codomain Contracts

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

/// Named input regime pairing a domain predicate with MPFR-certified representative anchors.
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

/// Compile-time exhaustive cold-path classification for an operation.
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

// MARK: - IEEE-754 Special-Value State-Space Partition & Expectations

/// Mutually exclusive, collectively exhaustive 10-class partition of all 2^64 IEEE-754 `Double` bit patterns.
public enum IEEE754Class: String, CaseIterable, Sendable {
    case negativeInfinity
    case negativeNormal
    case negativeSubnormal
    case negativeZero
    case positiveZero
    case positiveSubnormal
    case positiveNormal
    case positiveInfinity
    case quietNaN
    case signalingNaN

    public var representative: Double {
        switch self {
        case .negativeInfinity: -.infinity
        case .negativeNormal: -2.5
        case .negativeSubnormal: -Double(bitPattern: 0x0000_0000_0000_0010)
        case .negativeZero: -0.0
        case .positiveZero: 0.0
        case .positiveSubnormal: Double(bitPattern: 0x0000_0000_0000_0010)
        case .positiveNormal: 2.5
        case .positiveInfinity: .infinity
        case .quietNaN: Double(bitPattern: 0x7FF8_0000_0000_0042)
        case .signalingNaN: SIMDIEEE754Constants.canonicalSignalingNaN
        }
    }
}

/// Semantic IEEE-754 result category avoiding brittle raw bit comparisons on NaN payloads or infinities.
public enum ExpectedIEEE754Result: Sendable {
    case exact(Double)
    case finite(Double, maxULP: UInt64)
    case positiveZero
    case negativeZero
    case positiveInfinity
    case negativeInfinity
    case nan
    case subnormal(Double, maxULP: UInt64)
    case anyFinite
    case anySubnormal

    public static func fromOracle(_ reference: Double, maxULP: UInt64) -> Self {
        if reference.isNaN {
            return .nan
        }
        if reference.isInfinite {
            return reference.sign == .minus ? .negativeInfinity : .positiveInfinity
        }
        if reference == 0.0 {
            return reference.sign == .minus ? .negativeZero : .positiveZero
        }
        if reference.isSubnormal {
            return .subnormal(reference, maxULP: maxULP)
        }
        return maxULP == 0 ? .exact(reference) : .finite(reference, maxULP: maxULP)
    }

    public func matches(_ actual: Double) -> Bool {
        switch self {
        case .exact(let expected):
            if expected == 0.0 {
                return actual == 0.0 && actual.sign == expected.sign
            }
            return actual == expected

        case let .finite(expected, maxULP):
            return actual.isFinite && ieee754ULPDistance(actual, expected) <= maxULP

        case .positiveZero:
            return actual == 0.0 && actual.sign == .plus

        case .negativeZero:
            return actual == 0.0 && actual.sign == .minus

        case .positiveInfinity:
            return actual.isInfinite && actual.sign == .plus

        case .negativeInfinity:
            return actual.isInfinite && actual.sign == .minus

        case .nan:
            return actual.isNaN

        case let .subnormal(expected, maxULP):
            return actual.isSubnormal && ieee754ULPDistance(actual, expected) <= maxULP

        case .anyFinite:
            return actual.isFinite

        case .anySubnormal:
            return actual.isSubnormal
        }
    }
}

// MARK: - Strongly-Typed Multi-Arity Input & Output Containers

public struct BinaryInput: Sendable {
    public let a: Double
    public let b: Double

    public init(a: Double, b: Double) {
        self.a = a
        self.b = b
    }
}

public struct TernaryInput: Sendable {
    public let x: Double
    public let lower: Double
    public let upper: Double

    public init(x: Double, lower: Double, upper: Double) {
        self.x = x
        self.lower = lower
        self.upper = upper
    }
}

public struct DualExpectedResult: Sendable {
    public let first: ExpectedIEEE754Result
    public let second: ExpectedIEEE754Result

    public init(first: ExpectedIEEE754Result, second: ExpectedIEEE754Result) {
        self.first = first
        self.second = second
    }
}

// MARK: - IEEE-754 Special-Value Matrix Spec Containers

public struct UnaryIEEE754Spec: Sendable {
    public let extraPoles: [(Double, ExpectedIEEE754Result)]
    public let classExpectation: @Sendable (IEEE754Class) -> ExpectedIEEE754Result

    public var classMatrixCases: [(Double, ExpectedIEEE754Result)] {
        IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) } + extraPoles
    }

    public init(
        extraPoles: [(Double, ExpectedIEEE754Result)] = [],
        classExpectation: @escaping @Sendable (IEEE754Class) -> ExpectedIEEE754Result
    ) {
        self.extraPoles = extraPoles
        self.classExpectation = classExpectation
    }
}

public struct BinaryIEEE754Spec: Sendable {
    public let classMatrixCases: [(BinaryInput, ExpectedIEEE754Result)]

    public init(classMatrixCases: [(BinaryInput, ExpectedIEEE754Result)]) {
        self.classMatrixCases = classMatrixCases
    }

    public init(oracle: (Double, Double) -> Double) {
        var matrix: [(BinaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(IEEE754Class.allCases.count * IEEE754Class.allCases.count)
        for aCls in IEEE754Class.allCases {
            for bCls in IEEE754Class.allCases {
                let input = BinaryInput(a: aCls.representative, b: bCls.representative)
                matrix.append((input, ExpectedIEEE754Result.fromOracle(oracle(input.a, input.b), maxULP: 0)))
            }
        }
        self.classMatrixCases = matrix
    }
}

public struct TernaryIEEE754Spec: Sendable {
    public let classMatrixCases: [(TernaryInput, ExpectedIEEE754Result)]

    public init(oracle: (Double, Double, Double) -> Double) {
        let count = IEEE754Class.allCases.count
        var matrix: [(TernaryInput, ExpectedIEEE754Result)] = []
        matrix.reserveCapacity(count * count * count)
        for xCls in IEEE754Class.allCases {
            for loCls in IEEE754Class.allCases {
                for hiCls in IEEE754Class.allCases {
                    let input = TernaryInput(
                        x: xCls.representative, lower: loCls.representative, upper: hiCls.representative)
                    let ref = oracle(input.x, input.lower, input.upper)
                    matrix.append((input, ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)))
                }
            }
        }
        self.classMatrixCases = matrix
    }
}

public struct DualUnaryIEEE754Spec: Sendable {
    public let classExpectation: @Sendable (IEEE754Class) -> DualExpectedResult

    public var classMatrixCases: [(Double, DualExpectedResult)] {
        IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) }
    }

    public init(classExpectation: @escaping @Sendable (IEEE754Class) -> DualExpectedResult) {
        self.classExpectation = classExpectation
    }
}

// MARK: - Unified Per-Operation Spec Containers

public struct SIMDUnarySpec: Sendable {
    public let maxULP: UInt64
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
        domain: SIMDUnaryDomain,
        codomain: SIMDCodomain,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance? = nil,
        coldPathContract: SIMDColdPathContract<Double>,
        boundaryAnchors: [Double] = [],
        ieee754Spec: UnaryIEEE754Spec
    ) {
        self.maxULP = maxULP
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
        if ieee754MatchesReference(actual, expectedBits: vector.expectedBits, maxULP: vector.maxULP) {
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

public struct SIMDBinarySpec: Sendable {
    public let maxULP: UInt64
    public let codomain: SIMDCodomain
    public let coldPathContract: SIMDColdPathContract<(Double, Double)>
    public let boundaryAnchors: [(Double, Double)]
    public let ieee754Spec: BinaryIEEE754Spec

    public var criticalAnchors: [(Double, Double)] {
        coldPathContract.allFiniteRegimes.flatMap(\.anchors) + boundaryAnchors
    }

    public init(
        maxULP: UInt64,
        codomain: SIMDCodomain,
        coldPathContract: SIMDColdPathContract<(Double, Double)>,
        boundaryAnchors: [(Double, Double)] = [],
        ieee754Spec: BinaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.codomain = codomain
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
    }
}

public struct SIMDTernarySpec: Sendable {
    public let maxULP: UInt64
    public let codomain: SIMDCodomain
    public let coldPathContract: SIMDColdPathContract<(Double, Double, Double)>
    public let boundaryAnchors: [(Double, Double, Double)]
    public let ieee754Spec: TernaryIEEE754Spec

    public var criticalAnchors: [(Double, Double, Double)] {
        coldPathContract.allFiniteRegimes.flatMap(\.anchors) + boundaryAnchors
    }

    public init(
        maxULP: UInt64,
        codomain: SIMDCodomain,
        coldPathContract: SIMDColdPathContract<(Double, Double, Double)>,
        boundaryAnchors: [(Double, Double, Double)] = [],
        ieee754Spec: TernaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.codomain = codomain
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
    }
}

public struct SIMDDualUnarySpec: Sendable {
    public let maxULP: UInt64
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
        domain: SIMDUnaryDomain,
        codomain: (first: SIMDCodomain, second: SIMDCodomain),
        coldPathContract: SIMDColdPathContract<Double>,
        boundaryAnchors: [Double] = [],
        ieee754Spec: DualUnaryIEEE754Spec
    ) {
        self.maxULP = maxULP
        self.domain = domain
        self.codomain = codomain
        self.coldPathContract = coldPathContract
        self.boundaryAnchors = boundaryAnchors
        self.ieee754Spec = ieee754Spec
    }
}

// MARK: - Shared Pre-Partitioned Trig & Pi-Trig Spec Anchors

enum SIMDSharedSpecAnchors {
    static let trigFastAnchors: [Double] = [
        -524_288.0.nextDown, -Double.pi * 2.0, -Double.pi, -Double.pi * 0.5, -Double.pi * 0.25,
        -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
        Double.pi * 0.25, Double.pi * 0.5, Double.pi, Double.pi * 2.0, 524_288.0.nextDown
    ]

    static let trigPayneHanekAnchors: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e200, -1.0e100, -1.0e22,
        -Double(sign: .plus, exponent: 797, significand: 6_381_956_970_095_103.0),
        -524_288.0.nextUp, -524_288.0, 524_288.0, 524_288.0.nextUp,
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

    static let piTrigFast50Anchors: [Double] = [
        -2.5, -1.5, -1.0, -0.5, -0.25, -Double.leastNonzeroMagnitude, -0.0, 0.0,
        Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.5, 0x1.0p50.nextDown
    ]

    static let piTrigMid50To51Anchors: [Double] = [0x1.0p50]

    static let piTrigCold51Anchors: [Double] = [
        -Double.greatestFiniteMagnitude, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
        -0x1.0p52 + 0.5, 0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0,
        0x1.0p53, Double.greatestFiniteMagnitude
    ]

    static let piTrigFast51Anchors: [Double] = Self.piTrigFast50Anchors + Self.piTrigMid50To51Anchors
    static let piTrigCold50Anchors: [Double] = Self.piTrigMid50To51Anchors + Self.piTrigCold51Anchors
}
