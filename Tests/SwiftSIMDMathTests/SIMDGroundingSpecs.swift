// swiftlint:disable file_length
import SwiftSIMDMathTestSupport

// MARK: - Complete IEEE-754 Binary64 State-Space Partition

/// Mutually exclusive, collectively exhaustive 10-class partition of all 2^64 IEEE-754 `Double` bit patterns.
enum IEEE754Class: String, CaseIterable, Sendable {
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

    var representative: Double {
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
        case .signalingNaN: Double(bitPattern: 0x7FF0_0000_0000_0001)
        }
    }
}

// MARK: - Expected IEEE-754 Result Categories & ULP Distance

/// Semantic IEEE-754 result category avoiding brittle raw bit comparisons on NaN payloads or infinities.
enum ExpectedIEEE754Result: Sendable {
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

    static func fromOracle(_ reference: Double, maxULP: UInt64) -> Self {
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

    func matches(_ actual: Double) -> Bool {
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

// MARK: - Strongly-Typed Input & Output Containers (Avoiding Large Tuples)

struct BinaryInput: Sendable {
    let a: Double
    let b: Double
}

struct TernaryInput: Sendable {
    let x: Double
    let lower: Double
    let upper: Double
}

struct DualExpectedResult: Sendable {
    let first: ExpectedIEEE754Result
    let second: ExpectedIEEE754Result
}

// MARK: - Compile-Time Enforced Data-Driven Spec Containers

struct UnaryTestSpec: Sendable {
    let homogeneousInputs: [Double]
    let heterogeneousLanes: [[Double]]
    let stabilityTransitions: [Double]
    let classExpectation: @Sendable (IEEE754Class) -> ExpectedIEEE754Result
    let oracle: (@Sendable (Double) -> Double)?
    let exponentSweepEligible: @Sendable (Double) -> Bool

    var classMatrixCases: [(Double, ExpectedIEEE754Result)] {
        IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) }
    }

    init(
        homogeneousInputs: [Double],
        heterogeneousLanes: [[Double]],
        stabilityTransitions: [Double],
        classExpectation: @escaping @Sendable (IEEE754Class) -> ExpectedIEEE754Result,
        oracle: (@Sendable (Double) -> Double)? = nil,
        exponentSweepEligible: @escaping @Sendable (Double) -> Bool
    ) {
        self.homogeneousInputs = homogeneousInputs
        self.heterogeneousLanes = heterogeneousLanes
        self.stabilityTransitions = stabilityTransitions
        self.classExpectation = classExpectation
        self.oracle = oracle
        self.exponentSweepEligible = exponentSweepEligible
    }
}

struct BinaryTestSpec: Sendable {
    let homogeneousPairs: [BinaryInput]
    let heterogeneousPairs: [[BinaryInput]]
    let stabilityTransitions: [BinaryInput]
    let classMatrixCases: [(BinaryInput, ExpectedIEEE754Result)]
    let oracle: (@Sendable (Double, Double) -> Double)?

    init(
        homogeneousPairs: [BinaryInput],
        heterogeneousPairs: [[BinaryInput]],
        stabilityTransitions: [BinaryInput],
        classMatrixCases: [(BinaryInput, ExpectedIEEE754Result)]
    ) {
        self.homogeneousPairs = homogeneousPairs
        self.heterogeneousPairs = heterogeneousPairs
        self.stabilityTransitions = stabilityTransitions
        self.classMatrixCases = classMatrixCases
        self.oracle = nil
    }

    init(
        homogeneousPairs: [BinaryInput],
        heterogeneousPairs: [[BinaryInput]],
        stabilityTransitions: [BinaryInput],
        oracle: @escaping @Sendable (Double, Double) -> Double
    ) {
        self.homogeneousPairs = homogeneousPairs
        self.heterogeneousPairs = heterogeneousPairs
        self.stabilityTransitions = stabilityTransitions
        self.oracle = oracle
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

struct TernaryTestSpec: Sendable {
    let homogeneousTriplets: [TernaryInput]
    let heterogeneousTriplets: [[TernaryInput]]
    let classMatrixCases: [(TernaryInput, ExpectedIEEE754Result)]
    let oracle: (@Sendable (Double, Double, Double) -> Double)?

    init(
        homogeneousTriplets: [TernaryInput],
        heterogeneousTriplets: [[TernaryInput]],
        oracle: @escaping @Sendable (Double, Double, Double) -> Double
    ) {
        self.homogeneousTriplets = homogeneousTriplets
        self.heterogeneousTriplets = heterogeneousTriplets
        self.oracle = oracle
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

struct DualUnaryTestSpec: Sendable {
    let homogeneousInputs: [Double]
    let heterogeneousLanes: [[Double]]
    let stabilityTransitions: [Double]
    let classExpectation: @Sendable (IEEE754Class) -> DualExpectedResult

    var classMatrixCases: [(Double, DualExpectedResult)] {
        IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) }
    }
}

// MARK: - Shared Regime & Boundary Transition Tables

private enum TransitionTables {
    static let exp: [Double] = [
        -750.0,
        Double(bitPattern: 0xC087_4910_D52D_3052),
        Double(bitPattern: 0xC087_4910_D52D_3051),
        -740.0,
        -720.0,
        -708.3964185322641,
        -708.0,
        -100.0,
        -1.0e-15,
        1.0e-15,
        100.0,
        708.0,
        Double(bitPattern: 0x4086_2E42_FEFA_39EF),
        Double(bitPattern: 0x4086_2E42_FEFA_39F0),
        750.0
    ]

    static let log: [Double] = [
        Double.leastNonzeroMagnitude,
        Double.leastNonzeroMagnitude * 7.0,
        Double.leastNormalMagnitude.nextDown,
        Double.leastNormalMagnitude,
        Double.leastNormalMagnitude.nextUp,
        1.0.nextDown,
        1.0,
        1.0.nextUp,
        (2.0).squareRoot().nextDown,
        (2.0).squareRoot(),
        (2.0).squareRoot().nextUp,
        10.0,
        1.0e100,
        1.0e300,
        Double.greatestFiniteMagnitude
    ]

    static let trig: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e100, -6.13489952541704500e+15,
        -524_288.0.nextUp, -524_288.0, -524_288.0.nextDown,
        -Double.pi * 2.0, -Double.pi, -Double.pi * 0.5, -Double.pi * 0.25,
        Double.pi * 0.25, Double.pi * 0.5, Double.pi, Double.pi * 2.0,
        524_288.0.nextDown, 524_288.0, 524_288.0.nextUp,
        Double(bitPattern: 0x4164_5525_B1B6_F85C),
        7.43570781478630000e+13, 2.14112296674652000e+14,
        5.92078722874239300e+15, 6.13489952541704500e+15,
        Double(bitPattern: 0x43CE_3957_08F0_5C22),
        1.0e22, 1.0e100, 1.0e200, 1.0e300, Double.greatestFiniteMagnitude
    ]

    static let piTrig: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e20, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
        -0x1.0p52 + 0.5, -0x1.0p50, -2.5, -2.0, -1.5, -1.0, -0.5, -0.25, -0.0, 0.0,
        Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.0, 2.5, 0x1.0p50.nextDown, 0x1.0p50,
        0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0, 0x1.0p53, 1.0e20, Double.greatestFiniteMagnitude
    ]
}

// MARK: - Compile-Time Exhaustive Unary Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    var spec: UnaryTestSpec {
        switch self {
        case .exp: Self.expSpec
        case .exp2: Self.exp2Spec
        case .exp10: Self.exp10Spec
        case .expm1: Self.expm1Spec
        case .log: Self.logSpec
        case .log2: Self.log2Spec
        case .log10: Self.log10Spec
        case .log1p: Self.log1pSpec
        case .sin: Self.sinSpec
        case .cos: Self.cosSpec
        case .tan: Self.tanSpec
        case .asin: Self.asinSpec
        case .acos: Self.acosSpec
        case .atan: Self.atanSpec
        case .sinpi: Self.sinpiSpec
        case .cospi: Self.cospiSpec
        case .tanpi: Self.tanpiSpec
        case .abs: Self.absSpec
        case .cbrt: Self.cbrtSpec
        case .sign: Self.signSpec
        case .fract: Self.fractSpec
        case .sinh: Self.sinhSpec
        case .cosh: Self.coshSpec
        case .tanh: Self.tanhSpec
        case .asinh: Self.asinhSpec
        case .acosh: Self.acoshSpec
        case .atanh: Self.atanhSpec
        case .erf: Self.erfSpec
        case .erfc: Self.erfcSpec
        case .tgamma: Self.tgammaSpec
        case .lgamma: Self.lgammaSpec
        }
    }

    private static let expSpec = UnaryTestSpec(
        homogeneousInputs: [-15.0, -5.0, -1.0, -0.34657359, 0.0, 0.34657359, 1.0, 5.0, 10.0, 50.0],
        heterogeneousLanes: [
            [-12.0, -0.5, 0.5, 12.0, -720.0, 0.0, 709.0, 3.5],
            [1.0, .nan, -750.0, .infinity, -.infinity, -730.0, 709.78, -0.0]
        ],
        stabilityTransitions: TransitionTables.exp,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .positiveZero
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let logSpec = makeLogSpec()
    private static let log2Spec = makeLogSpec()
    private static let log10Spec = makeLogSpec()

    private static func makeLogSpec() -> UnaryTestSpec {
        UnaryTestSpec(
            homogeneousInputs: [1.0e-4, 0.1, 0.5, 0.70710678, 1.0, 1.41421356, 2.0, 10.0, 1000.0],
            heterogeneousLanes: [
                [0.25, 0.9, 1.1, 1.5, 2.0, 10.0, 100.0, 1.0e-5],
                [2.0, 0.0, -1.0, .infinity, -.infinity, .nan, Double.leastNonzeroMagnitude * 8.0, 1.0]
            ],
            stabilityTransitions: TransitionTables.log,
            classExpectation: { cls in
                switch cls {
                case .negativeInfinity, .negativeNormal, .negativeSubnormal, .quietNaN, .signalingNaN: .nan
                case .negativeZero, .positiveZero: .negativeInfinity
                case .positiveSubnormal, .positiveNormal: .anyFinite
                case .positiveInfinity: .positiveInfinity
                }
            },
            exponentSweepEligible: { $0 > 0.0 && $0.isFinite }
        )
    }

    private static let absSpec = UnaryTestSpec(
        homogeneousInputs: [-100.0, -1.0, -0.0, 0.0, 1.0, 100.0],
        heterogeneousLanes: [
            [-5.0, 3.0, -0.0, 0.0, -.infinity, .infinity, .nan, -Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity: .positiveInfinity
            case .negativeZero, .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .exact(Swift.abs(cls.representative))
            case .negativeNormal, .positiveNormal: .exact(Swift.abs(cls.representative))
            case .quietNaN, .signalingNaN: .nan
            }
        },
        oracle: { Swift.abs($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let exp2Spec = UnaryTestSpec(
        homogeneousInputs: [-100.0, -10.5, -1.0, -0.5, 0.0, 0.5, 1.0, 10.0, 100.0, 500.0],
        heterogeneousLanes: [
            [-50.0, -0.5, 0.5, 10.0, -1050.0, 0.0, 1023.0, 3.25],
            [1.0, .nan, -1080.0, .infinity, -.infinity, -1074.0, 1024.0, -0.0]
        ],
        stabilityTransitions: [
            -1080.0, -1075.0, -1074.0, -1050.0, -1023.0, -1022.0, -1021.0,
            -1.0e-15, 0.0, 1.0e-15, 10.0, 1021.0, 1022.0, 1023.0, 1023.9999999999999, 1024.0, 1030.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .positiveZero
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let exp10Spec = UnaryTestSpec(
        homogeneousInputs: [-50.0, -3.5, -1.0, -0.15, 0.0, 0.15, 1.0, 2.0, 10.0, 22.0, 100.0],
        heterogeneousLanes: [
            [-20.0, -0.3, 0.3, 5.0, -315.0, 0.0, 307.0, 1.5],
            [1.0, .nan, -330.0, .infinity, -.infinity, -323.0, 308.25, -0.0]
        ],
        stabilityTransitions: [
            -330.0, -324.0, -323.3, -315.0, -308.0, -307.0, -1.0e-15, 0.0, 1.0e-15,
            1.0, 2.0, 6.0, 22.0, 306.0, 307.0, 308.0, 308.2547, 309.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .positiveZero
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let expm1Spec = UnaryTestSpec(
        homogeneousInputs: [-50.0, -5.0, -0.5, -1.0e-8, -0.0, 0.0, 1.0e-8, 0.34, 0.5, 5.0, 50.0],
        heterogeneousLanes: [
            [-10.0, -0.2, 1.0e-12, 0.2, 10.0, -45.0, 709.0, 0.693],
            [1.0, .nan, -100.0, .infinity, -.infinity, -0.0, 710.0, Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -750.0, -45.0, -40.0, -37.0, -1.0, -0.34657359, -1.0e-10, -1.0e-16,
            -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0,
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0e-16, 1.0e-10,
            0.34657359, 0.69314718, 1.0, 708.0, Double(bitPattern: 0x4086_2E42_FEFA_39EF), 750.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .exact(-1.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let log1pSpec = UnaryTestSpec(
        homogeneousInputs: [-0.999, -0.5, -0.1, -1.0e-10, -0.0, 0.0, 1.0e-10, 0.1, 0.5, 1.0, 100.0],
        heterogeneousLanes: [
            [-0.9, -0.25, -1.0e-12, 1.0e-12, 0.25, 1.0, 10.0, 1.0e20],
            [0.5, -1.0, -2.0, .infinity, -.infinity, .nan, -0.0, Double.greatestFiniteMagnitude]
        ],
        stabilityTransitions: [
            -1.0.nextUp, -0.999999, -0.5, -0.29289322, -1.0e-6, -1.0e-12, -1.0e-16,
            -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0,
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0e-16, 1.0e-12, 1.0e-6,
            0.41421356, 1.0.nextDown, 1.0, 1.0.nextUp, 1.0e20, 1.0e300, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveNormal: .anyFinite
            case .positiveInfinity: .positiveInfinity
            }
        },
        exponentSweepEligible: { $0 > -1.0 && $0.isFinite }
    )

    private static let sinSpec = UnaryTestSpec(
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: TransitionTables.trig,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal, .positiveNormal: .anyFinite
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let cosSpec = UnaryTestSpec(
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: TransitionTables.trig,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let tanSpec = UnaryTestSpec(
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: TransitionTables.trig,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal, .positiveNormal: .anyFinite
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let asinSpec = UnaryTestSpec(
        homogeneousInputs: [-1.0, -0.9, -0.5, -0.25, -0.0, 0.0, 0.25, 0.5, 0.9, 1.0],
        heterogeneousLanes: [
            [-1.0, -0.75, -0.5, -0.1, 0.1, 0.5, 0.75, 1.0],
            [0.5, -0.0, 0.0, 1.5, -1.5, .infinity, -.infinity, .nan]
        ],
        stabilityTransitions: [
            -1.0, -1.0.nextUp, -0.5.nextUp, -0.5, -0.5.nextDown, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, 0.5.nextDown, 0.5, 0.5.nextUp, 1.0.nextDown, 1.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            }
        },
        exponentSweepEligible: { Swift.abs($0) <= 1.0 }
    )

    private static let acosSpec = UnaryTestSpec(
        homogeneousInputs: [-1.0, -0.9, -0.5, -0.25, -0.0, 0.0, 0.25, 0.5, 0.9, 1.0],
        heterogeneousLanes: [
            [-1.0, -0.75, -0.5, -0.1, 0.1, 0.5, 0.75, 1.0],
            [0.5, -0.0, 0.0, 1.5, -1.5, .infinity, -.infinity, .nan]
        ],
        stabilityTransitions: [
            -1.0, -1.0.nextUp, -0.5.nextUp, -0.5, -0.5.nextDown, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, 0.5.nextDown, 0.5, 0.5.nextUp, 1.0.nextDown, 1.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .anyFinite
            }
        },
        exponentSweepEligible: { Swift.abs($0) <= 1.0 }
    )

    private static let atanSpec = UnaryTestSpec(
        homogeneousInputs: [-100.0, -2.5, -1.0, -0.4, -0.0, 0.0, 0.4, 1.0, 2.5, 100.0],
        heterogeneousLanes: [
            [-10.0, -2.4, -0.42, -0.1, 0.1, 0.42, 2.4, 10.0],
            [1.0, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e100, -Double.greatestFiniteMagnitude]
        ],
        stabilityTransitions: [
            -Double.greatestFiniteMagnitude, -1.0e100, -2.414213562373095, -1.0, -0.414213562373095,
            -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
            0.414213562373095, 1.0, 2.414213562373095, 1.0e100, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .finite(-Double.pi * 0.5, maxULP: 1)
            case .positiveInfinity: .finite(Double.pi * 0.5, maxULP: 1)
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal, .positiveNormal: .anyFinite
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let sinpiSpec = UnaryTestSpec(
        homogeneousInputs: [-2.25, -1.5, -0.75, -0.25, 0.0, 0.25, 0.75, 1.5, 2.25],
        heterogeneousLanes: [
            [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
            [0.5, 1.0, -1.0, -0.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
        ],
        stabilityTransitions: TransitionTables.piTrig,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal, .positiveNormal: .anyFinite
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let cospiSpec = UnaryTestSpec(
        homogeneousInputs: [-2.25, -1.5, -0.75, -0.25, 0.0, 0.25, 0.75, 1.5, 2.25],
        heterogeneousLanes: [
            [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
            [0.5, 1.0, -1.0, -0.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
        ],
        stabilityTransitions: TransitionTables.piTrig,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let tanpiSpec = UnaryTestSpec(
        homogeneousInputs: [-2.25, -1.25, -0.75, -0.25, 0.0, 0.25, 0.75, 1.25, 2.25],
        heterogeneousLanes: [
            [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
            [0.5, -0.5, 1.0, -1.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
        ],
        stabilityTransitions: TransitionTables.piTrig,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal: .negativeInfinity
            case .positiveNormal: .positiveInfinity
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let sinhSpec = UnaryTestSpec(
        homogeneousInputs: [-50.0, -5.0, -1.0, -1.0e-8, -0.0, 0.0, 1.0e-8, 1.0, 5.0, 50.0],
        heterogeneousLanes: [
            [-10.0, -0.5, 1.0e-12, 0.5, 10.0, 709.9, -710.2, 2.5],
            [1.0, .nan, -715.0, .infinity, -.infinity, -0.0, 710.4, Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -715.0, -710.4758, -710.0, -709.78, -708.0, -22.0, -1.0, -1.0e-10,
            -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
            1.0e-10, 1.0, 22.0, 708.0, 709.78, 710.0, 710.4758, 715.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .negativeInfinity
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let coshSpec = UnaryTestSpec(
        homogeneousInputs: [-50.0, -5.0, -1.0, -1.0e-8, -0.0, 0.0, 1.0e-8, 1.0, 5.0, 50.0],
        heterogeneousLanes: [
            [-10.0, -0.5, 0.0, 0.5, 10.0, 709.9, -710.2, 2.5],
            [1.0, .nan, -715.0, .infinity, -.infinity, -0.0, 710.4, Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -715.0, -710.4758, -710.0, -709.78, -708.0, -22.0, -1.0, -1.0e-10,
            -0.0, 0.0, 1.0e-10, 1.0, 22.0, 708.0, 709.78, 710.0, 710.4758, 715.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity: .positiveInfinity
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let tanhSpec = UnaryTestSpec(
        homogeneousInputs: [-30.0, -5.0, -1.0, -1.0e-8, -0.0, 0.0, 1.0e-8, 1.0, 5.0, 30.0],
        heterogeneousLanes: [
            [-25.0, -1.0, -1.0e-12, 0.0, 1.0e-12, 1.0, 19.5, 25.0],
            [0.5, .nan, -.infinity, .infinity, -0.0, 20.0, -20.0, Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -1000.0, -21.0, -20.0, -19.5, -1.0, -0.5, -1.0e-10, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, 1.0e-10, 0.5, 1.0, 19.5, 20.0, 21.0, 1000.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .exact(-1.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .exact(1.0)
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let asinhSpec = UnaryTestSpec(
        homogeneousInputs: [-1.0e10, -10.0, -1.0, -1.0e-8, -0.0, 0.0, 1.0e-8, 1.0, 10.0, 1.0e10],
        heterogeneousLanes: [
            [-1.0e30, -1.0, -1.0e-12, 0.0, 1.0e-12, 1.0, 0x1.0p28, 1.0e200],
            [
                2.0, .nan, -.infinity, .infinity, -0.0, Double.greatestFiniteMagnitude, -Double.greatestFiniteMagnitude,
                0.5
            ]
        ],
        stabilityTransitions: [
            -Double.greatestFiniteMagnitude, -1.0e200, -0x1.0p28.nextUp, -0x1.0p28, -0x1.0p28.nextDown,
            -2.0, -1.0, -1.0e-10, -Double.leastNonzeroMagnitude, -0.0, 0.0,
            Double.leastNonzeroMagnitude, 1.0e-10, 1.0, 2.0,
            0x1.0p28.nextDown, 0x1.0p28, 0x1.0p28.nextUp, 1.0e200, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .negativeInfinity
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let acoshSpec = UnaryTestSpec(
        homogeneousInputs: [1.0, 1.0001, 1.5, 2.0, 10.0, 1000.0, 1.0e10],
        heterogeneousLanes: [
            [1.0, 1.001, 1.5, 2.0, 10.0, 0x1.0p28, 1.0e100, Double.greatestFiniteMagnitude],
            [2.0, 0.5, 0.0, -1.0, .infinity, -.infinity, .nan, 1.0.nextUp]
        ],
        stabilityTransitions: [
            1.0, 1.0.nextUp, 1.0 + 1.0e-12, 1.0 + 1.0e-6, 1.5, 2.0,
            0x1.0p28.nextDown, 0x1.0p28, 0x1.0p28.nextUp, 1.0e100, 1.0e300, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .negativeSubnormal,
                .negativeZero, .positiveZero, .positiveSubnormal, .quietNaN, .signalingNaN:
                .nan

            case .positiveNormal:
                .anyFinite

            case .positiveInfinity:
                .positiveInfinity
            }
        },
        exponentSweepEligible: { $0 >= 1.0 && $0.isFinite }
    )

    private static let atanhSpec = UnaryTestSpec(
        homogeneousInputs: [-0.999, -0.5, -0.1, -1.0e-10, -0.0, 0.0, 1.0e-10, 0.1, 0.5, 0.999],
        heterogeneousLanes: [
            [-0.99, -0.5, -1.0e-12, 0.0, 1.0e-12, 0.5, 0.99, 1.0.nextDown],
            [0.5, 1.0, -1.0, 2.0, -2.0, .infinity, -.infinity, .nan]
        ],
        stabilityTransitions: [
            -1.0.nextDown, -0.999999, -0.5, -1.0e-10, -Double.leastNonzeroMagnitude, -0.0, 0.0,
            Double.leastNonzeroMagnitude, 1.0e-10, 0.5, 0.999999, 1.0.nextDown
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeSubnormal, .positiveSubnormal:
                .anySubnormal

            case .negativeZero:
                .negativeZero

            case .positiveZero:
                .positiveZero
            }
        },
        exponentSweepEligible: { Swift.abs($0) < 1.0 }
    )

    private static let cbrtSpec = UnaryTestSpec(
        homogeneousInputs: [-1000.0, -27.0, -8.0, -1.0, -0.125, -0.0, 0.0, 0.125, 1.0, 8.0, 27.0, 1000.0],
        heterogeneousLanes: [
            [-64.0, -2.0, -0.5, -Double.leastNonzeroMagnitude, Double.leastNonzeroMagnitude, 0.5, 2.0, 64.0],
            [8.0, -8.0, -0.0, 0.0, .infinity, -.infinity, .nan, Double.greatestFiniteMagnitude]
        ],
        stabilityTransitions: [
            -Double.greatestFiniteMagnitude, -1.0e300, -1000.0, -8.0, -1.0,
            -Double.leastNormalMagnitude, -Double.leastNormalMagnitude.nextDown, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude.nextDown,
            Double.leastNormalMagnitude, 1.0, 2.0, 4.0, 8.0, 27.0, 64.0, 1.0e300, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .negativeInfinity
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .positiveInfinity
            case .negativeSubnormal, .positiveSubnormal, .negativeNormal, .positiveNormal: .anyFinite
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let signSpec = UnaryTestSpec(
        homogeneousInputs: [-100.0, -1.0, -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude, 1.0],
        heterogeneousLanes: [
            [-5.0, -0.0, 0.0, 3.0, -.infinity, .infinity, .nan, -Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .negativeSubnormal: .exact(-1.0)
            case .negativeZero, .positiveZero, .quietNaN, .signalingNaN: .positiveZero
            case .positiveSubnormal, .positiveNormal, .positiveInfinity: .exact(1.0)
            }
        },
        oracle: { x in
            if x < 0.0 { return -1.0 }
            if x > 0.0 { return 1.0 }
            return 0.0
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let fractSpec = UnaryTestSpec(
        homogeneousInputs: [-2.75, -1.0, -0.5, -Double.leastNonzeroMagnitude, -0.0, 0.0, 0.25, 1.0, 2.75],
        heterogeneousLanes: [
            [-2.5, -1.0, -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude, 0.5, 3.75],
            [-0.25, 0.25, -.infinity, .infinity, .nan, 0x1.0p52, -0x1.0p52, Double.greatestFiniteMagnitude]
        ],
        stabilityTransitions: [
            -Double.greatestFiniteMagnitude, -0x1.0p52, -2.0, -1.0.nextUp, -1.0, -1.0.nextDown,
            -Double.leastNonzeroMagnitude, -0.0, 0.0, Double.leastNonzeroMagnitude,
            1.0.nextDown, 1.0, 1.0.nextUp, 0x1.0p52, Double.greatestFiniteMagnitude
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN:
                .exact(0x1.FFFF_FFFF_FFFF_Fp-1)

            case .negativeSubnormal:
                .exact(0x1.FFFF_FFFF_FFFF_Fp-1)

            case .negativeZero, .positiveZero:
                .positiveZero

            case .positiveSubnormal, .negativeNormal, .positiveNormal:
                .exact(
                    SIMDExactReferenceOracles.ieeeMinimumNumber(
                        cls.representative - cls.representative.rounded(.down), 0x1.FFFF_FFFF_FFFF_Fp-1))
            }
        },
        oracle: { x in
            SIMDExactReferenceOracles.ieeeMinimumNumber(x - x.rounded(.down), 0x1.FFFF_FFFF_FFFF_Fp-1)
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let erfSpec = UnaryTestSpec(
        homogeneousInputs: [-6.5, -3.0, -1.5, -0.84, -0.3, -0.0, 0.0, 0.3, 0.84, 1.5, 3.0, 6.5],
        heterogeneousLanes: [
            [-4.0, -1.2, -0.5, 0.0, 0.5, 1.2, 2.5, 5.5],
            [0.5, .nan, .infinity, -.infinity, -0.0, 6.0, -6.0, Double.leastNonzeroMagnitude]
        ],
        stabilityTransitions: [
            -10.0, -6.0, -4.5, -1.84, -0.84375.nextUp, -0.84375, -0.84375.nextDown,
            -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0,
            Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
            0.84375.nextDown, 0.84375, 0.84375.nextUp, 1.84, 4.5, 6.0, 10.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .exact(-1.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .exact(1.0)
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let erfcSpec = UnaryTestSpec(
        homogeneousInputs: [-6.5, -2.0, -0.5, 0.0, 0.5, 1.0, 2.0, 5.0, 15.0, 26.5, 27.0],
        heterogeneousLanes: [
            [-5.0, -0.5, 0.0, 0.84, 1.84, 4.5, 10.0, 26.8],
            [0.5, .nan, .infinity, -.infinity, -6.5, 27.35, -0.0, 27.1]
        ],
        stabilityTransitions: [
            -10.0, -6.0, -1.84, -0.84375, -0.0, 0.0, 0.84375.nextDown, 0.84375, 0.84375.nextUp,
            1.84.nextDown, 1.84, 1.84.nextUp, 4.5.nextDown, 4.5, 4.5.nextUp,
            10.0, 26.0, 26.54, 26.8, 27.0, 27.15, 27.35, 30.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .exact(2.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveInfinity: .positiveZero
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let tgammaSpec = UnaryTestSpec(
        homogeneousInputs: [0.5, 1.0, 1.5, 2.0, 3.5, 5.0, 8.0, 15.0, 50.0, 150.0, -0.5, -3.5],
        heterogeneousLanes: [
            [0.25, 0.5, 1.0, 1.5, 4.5, 8.0, 50.0, 170.0],
            [1.5, 0.0, -0.0, -1.0, -2.5, .infinity, -.infinity, .nan]
        ],
        stabilityTransitions: [
            -185.0, -176.5, -171.5, -10.5, -3.5, -0.5, 0.001, 0.499, 0.5, 1.0, 1.5, 2.0,
            7.999, 8.0, 8.001, 50.0, 170.0, 171.6, 171.624, 172.0
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero: .negativeInfinity
            case .positiveZero, .positiveSubnormal, .positiveInfinity: .positiveInfinity
            }
        },
        exponentSweepEligible: { x in
            x.isFinite && (x > 0.0 || (x != x.rounded(.down) && x > -176.0))
        }
    )

    private static let lgammaSpec = UnaryTestSpec(
        homogeneousInputs: [0.25, 0.5, 1.0, 1.5, 2.0, 3.5, 6.0, 8.0, 50.0, 1000.0, -0.5, -3.5],
        heterogeneousLanes: [
            [0.1, 0.75, 1.25, 2.0, 3.5, 6.0, 12.0, 1000.0],
            [1.5, 0.0, -0.0, -2.0, -2.5, .infinity, -.infinity, .nan]
        ],
        stabilityTransitions: [
            -100.5, -10.5, -4.5, -3.5, -2.5, -1.5, -0.5, 1.0e-10, 0.5,
            1.0.nextDown, 1.0, 1.0.nextUp, 1.5, 2.0.nextDown, 2.0, 2.0.nextUp,
            2.5, 4.5, 8.0, 100.0, 1.0e10, 1.0e100, 1.0e300
        ],
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .negativeZero, .positiveZero: .positiveInfinity
            case .negativeNormal, .negativeSubnormal, .positiveSubnormal, .positiveNormal: .anyFinite
            case .quietNaN, .signalingNaN: .nan
            }
        },
        exponentSweepEligible: { x in
            guard x.isFinite else { return false }
            return x > 0.0 || x != x.rounded(.down)
        }
    )
}

// MARK: - Compile-Time Exhaustive Binary Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    /// Refined 19-class partition covering every distinct cell of IEEE-754-2019 §9.2.1 `pow(x, y)` (19x19 = 361 pairs).
    private enum PowIEEE754Class: String, CaseIterable, Sendable {
        case negativeInfinity
        case negativeLarge
        case negativeOddInteger
        case negativeEvenInteger
        case negativeOne
        case negativeFraction
        case negativeSubnormal
        case negativeZero
        case positiveZero
        case positiveSubnormal
        case positiveFraction
        case positiveOne
        case positiveEvenInteger
        case positiveOddInteger
        case positiveNonIntegerGtOne
        case positiveLarge
        case positiveInfinity
        case quietNaN
        case signalingNaN

        var representative: Double {
            switch self {
            case .negativeInfinity: -.infinity
            case .negativeLarge: -1e200
            case .negativeOddInteger: -3.0
            case .negativeEvenInteger: -2.0
            case .negativeOne: -1.0
            case .negativeFraction: -0.5
            case .negativeSubnormal: -Double(bitPattern: 0x0000_0000_0000_0010)
            case .negativeZero: -0.0
            case .positiveZero: 0.0
            case .positiveSubnormal: Double(bitPattern: 0x0000_0000_0000_0010)
            case .positiveFraction: 0.5
            case .positiveOne: 1.0
            case .positiveEvenInteger: 2.0
            case .positiveOddInteger: 3.0
            case .positiveNonIntegerGtOne: 2.5
            case .positiveLarge: 1e200
            case .positiveInfinity: .infinity
            case .quietNaN: Double(bitPattern: 0x7FF8_0000_0000_0042)
            case .signalingNaN: Double(bitPattern: 0x7FF0_0000_0000_0001)
            }
        }
    }

    var spec: BinaryTestSpec {
        switch self {
        case .pow: Self.powSpec
        case .atan2: Self.atan2Spec
        case .hypot: Self.hypotSpec
        case .min: Self.minSpec
        case .max: Self.maxSpec
        case .minimum: Self.minimumSpec
        case .maximum: Self.maximumSpec
        case .step: Self.stepSpec
        }
    }

    private static let powSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: 1.5, b: 0.5), BinaryInput(a: 2.0, b: 1.5), BinaryInput(a: 3.0, b: 2.0),
            BinaryInput(a: 4.0, b: -2.5), BinaryInput(a: 0.5, b: 3.0), BinaryInput(a: 7.0, b: 1.0)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: 2.0, b: 3.0), BinaryInput(a: -2.0, b: 3.0),
                BinaryInput(a: -2.0, b: 2.0), BinaryInput(a: -2.0, b: 0.5),
                BinaryInput(a: .nan, b: 0.0), BinaryInput(a: 1.0, b: .nan),
                BinaryInput(a: -1.0, b: .infinity), BinaryInput(a: Double.leastNonzeroMagnitude * 4.0, b: -0.5)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: 2.0, b: 1023.0), BinaryInput(a: 2.0, b: 1023.9999999999999),
            BinaryInput(a: 2.0, b: 1024.0), BinaryInput(a: 2.0, b: -1022.0),
            BinaryInput(a: 2.0, b: -1050.0), BinaryInput(a: 2.0, b: -1074.0),
            BinaryInput(a: 2.0, b: -1075.0), BinaryInput(a: 1.4, b: 2000.0),
            BinaryInput(a: 1.015, b: 45_000.0), BinaryInput(a: 1.0001, b: 1_000_000.0),
            BinaryInput(a: 1.0.nextUp, b: 1.0e18), BinaryInput(a: 1.0.nextDown, b: 1.0e18),
            BinaryInput(a: Double.greatestFiniteMagnitude, b: 0.5),
            BinaryInput(a: Double.leastNonzeroMagnitude, b: -0.5),
            BinaryInput(a: -1.0, b: 9_007_199_254_740_991.0),
            BinaryInput(a: -1.0, b: 9_007_199_254_740_992.0),
            BinaryInput(a: -2.0, b: -3.0), BinaryInput(a: -2.0, b: -2.0),
            BinaryInput(a: -1.0e200, b: 3.0), BinaryInput(a: -1.0e200, b: -3.0),
            BinaryInput(a: -1.0e200, b: -2.0)
        ],
        classMatrixCases: Self.powClassMatrix()
    )

    private static let minSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
            BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
                BinaryInput(a: .nan, b: 3.0), BinaryInput(a: 3.0, b: .nan),
                BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0),
                BinaryInput(a: -.infinity, b: .nan), BinaryInput(a: .nan, b: .nan)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: -Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
            BinaryInput(a: Double.leastNonzeroMagnitude, b: 0.0)
        ]
    ) { SIMDExactReferenceOracles.ieeeMinimumNumber($0, $1) }

    private static let maxSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
            BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
                BinaryInput(a: .nan, b: 3.0), BinaryInput(a: 3.0, b: .nan),
                BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0),
                BinaryInput(a: .infinity, b: .nan), BinaryInput(a: .nan, b: .nan)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: -Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
            BinaryInput(a: -Double.leastNonzeroMagnitude, b: -0.0)
        ]
    ) { SIMDExactReferenceOracles.ieeeMaximumNumber($0, $1) }

    private static let minimumSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
            BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
                BinaryInput(a: .nan, b: 3.0), BinaryInput(a: 3.0, b: .nan),
                BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0),
                BinaryInput(a: -.infinity, b: .nan), BinaryInput(a: .nan, b: .nan)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: -Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
            BinaryInput(a: Double.leastNonzeroMagnitude, b: 0.0)
        ]
    ) { SIMDExactReferenceOracles.ieeeMinimum($0, $1) }

    private static let maximumSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
            BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: -5.0, b: 0.0), BinaryInput(a: 10.0, b: 5.0),
                BinaryInput(a: .nan, b: 3.0), BinaryInput(a: 3.0, b: .nan),
                BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 0.0, b: -0.0),
                BinaryInput(a: .infinity, b: .nan), BinaryInput(a: .nan, b: .nan)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: -Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
            BinaryInput(a: -Double.leastNonzeroMagnitude, b: -0.0)
        ]
    ) { SIMDExactReferenceOracles.ieeeMaximum($0, $1) }

    private static func powClassMatrix() -> [(BinaryInput, ExpectedIEEE754Result)] {
        PowIEEE754Class.allCases.flatMap { xCls in
            PowIEEE754Class.allCases.map { yCls in
                let input = BinaryInput(a: xCls.representative, b: yCls.representative)
                return (input, Self.powClassExpectation(xCls, yCls))
            }
        }
    }

    private static func atan2ClassMatrix() -> [(BinaryInput, ExpectedIEEE754Result)] {
        IEEE754Class.allCases.flatMap { yCls in
            IEEE754Class.allCases.map { xCls in
                (
                    BinaryInput(a: yCls.representative, b: xCls.representative),
                    Self.atan2ClassExpectation(yCls, xCls)
                )
            }
        }
    }

    private static func hypotClassMatrix() -> [(BinaryInput, ExpectedIEEE754Result)] {
        IEEE754Class.allCases.flatMap { aCls in
            IEEE754Class.allCases.map { bCls in
                (
                    BinaryInput(a: aCls.representative, b: bCls.representative),
                    Self.hypotClassExpectation(aCls, bCls)
                )
            }
        }
    }

    private static func powClassExpectation(_ xCls: PowIEEE754Class, _ yCls: PowIEEE754Class) -> ExpectedIEEE754Result {
        if xCls == .signalingNaN || yCls == .signalingNaN { return .nan }
        if yCls == .negativeZero || yCls == .positiveZero { return .exact(1.0) }
        if xCls == .positiveOne { return .exact(1.0) }
        if xCls == .quietNaN || yCls == .quietNaN { return .nan }
        if xCls == .negativeOne, yCls == .negativeInfinity || yCls == .positiveInfinity { return .exact(1.0) }
        if let special = Self.powInfinityOrZeroExpectation(xCls, yCls) { return special }
        let x = xCls.representative
        let yIsOddInt =
            yCls == .negativeOddInteger || yCls == .positiveOddInteger
            || yCls == .negativeOne || yCls == .positiveOne
        let yIsInt =
            yIsOddInt || yCls == .negativeEvenInteger || yCls == .positiveEvenInteger
            || yCls == .negativeLarge || yCls == .positiveLarge || yCls == .negativeOne || yCls == .positiveOne
        if x < 0.0, !yIsInt { return .nan }
        return Self.powExtremeMagnitudeExpectation(xCls: xCls, yCls: yCls, isNegSign: x < 0.0 && yIsOddInt)
    }

    private static func powInfinityOrZeroExpectation(
        _ xCls: PowIEEE754Class,
        _ yCls: PowIEEE754Class
    ) -> ExpectedIEEE754Result? {
        let x = xCls.representative
        let y = yCls.representative
        let yIsOddInt =
            yCls == .negativeOddInteger || yCls == .positiveOddInteger
            || yCls == .negativeOne || yCls == .positiveOne
        if yCls == .positiveInfinity {
            if Swift.abs(x) == 1.0 { return .exact(1.0) }
            return Swift.abs(x) > 1.0 ? .positiveInfinity : .positiveZero
        }
        if yCls == .negativeInfinity {
            if Swift.abs(x) == 1.0 { return .exact(1.0) }
            return Swift.abs(x) < 1.0 ? .positiveInfinity : .positiveZero
        }
        if xCls == .positiveZero || xCls == .negativeZero {
            let negSign = xCls == .negativeZero && yIsOddInt
            if y < 0.0 { return negSign ? .negativeInfinity : .positiveInfinity }
            return negSign ? .negativeZero : .positiveZero
        }
        if xCls == .positiveInfinity || xCls == .negativeInfinity {
            let negSign = xCls == .negativeInfinity && yIsOddInt
            if y < 0.0 { return negSign ? .negativeZero : .positiveZero }
            return negSign ? .negativeInfinity : .positiveInfinity
        }
        return nil
    }

    private static func powExtremeMagnitudeExpectation(
        xCls: PowIEEE754Class,
        yCls: PowIEEE754Class,
        isNegSign: Bool
    ) -> ExpectedIEEE754Result {
        let ax = Swift.abs(xCls.representative)
        let y = yCls.representative
        let zero: ExpectedIEEE754Result = isNegSign ? .negativeZero : .positiveZero
        let inf: ExpectedIEEE754Result = isNegSign ? .negativeInfinity : .positiveInfinity
        if yCls == .positiveLarge {
            if ax == 1.0 { return .exact(1.0) }
            return ax > 1.0 ? inf : zero
        }
        if yCls == .negativeLarge {
            if ax == 1.0 { return .exact(1.0) }
            return ax < 1.0 ? inf : zero
        }
        if xCls == .negativeLarge || xCls == .positiveLarge {
            if y > 1.0 { return inf }
            if y < -1.0 { return zero }
        }
        if xCls == .negativeSubnormal || xCls == .positiveSubnormal {
            if y > 1.0 { return zero }
            if y <= -1.0 { return inf }
        }
        return .anyFinite
    }

    private static func atan2ClassExpectation(_ yCls: IEEE754Class, _ xCls: IEEE754Class) -> ExpectedIEEE754Result {
        let y = yCls.representative
        let x = xCls.representative
        if y.isNaN || x.isNaN { return .nan }
        if y == 0.0 {
            if x.sign == .minus {
                return y.sign == .minus ? .finite(-Double.pi, maxULP: 1) : .finite(Double.pi, maxULP: 1)
            }
            return y.sign == .minus ? .negativeZero : .positiveZero
        }
        if x == 0.0 {
            return y < 0.0 ? .finite(-Double.pi * 0.5, maxULP: 1) : .finite(Double.pi * 0.5, maxULP: 1)
        }
        if y.isInfinite, x.isInfinite {
            let base = x > 0.0 ? Double.pi * 0.25 : 3.0 * Double.pi * 0.25
            return .finite(y < 0.0 ? -base : base, maxULP: 1)
        }
        if y.isInfinite {
            return y < 0.0 ? .finite(-Double.pi * 0.5, maxULP: 1) : .finite(Double.pi * 0.5, maxULP: 1)
        }
        if x.isInfinite {
            if x > 0.0 { return y < 0.0 ? .negativeZero : .positiveZero }
            return y < 0.0 ? .finite(-Double.pi, maxULP: 1) : .finite(Double.pi, maxULP: 1)
        }
        return .anyFinite
    }

    private static func hypotClassExpectation(_ aCls: IEEE754Class, _ bCls: IEEE754Class) -> ExpectedIEEE754Result {
        let a = aCls.representative
        let b = bCls.representative
        if a.isSignalingNaN || b.isSignalingNaN { return .nan }
        if a.isInfinite || b.isInfinite { return .positiveInfinity }
        if a.isNaN || b.isNaN { return .nan }
        if a == 0.0, b == 0.0 { return .positiveZero }
        return .anyFinite
    }

    private static let atan2Spec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: 1.0, b: 1.0), BinaryInput(a: -1.0, b: 1.0), BinaryInput(a: 1.0, b: -1.0),
            BinaryInput(a: -1.0, b: -1.0), BinaryInput(a: 0.25, b: 3.0), BinaryInput(a: 3.0, b: -0.25)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: 0.2, b: 1.0), BinaryInput(a: 0.8, b: 1.0),
                BinaryInput(a: 1.0, b: 0.8), BinaryInput(a: 1.0, b: 0.2),
                BinaryInput(a: -1.0, b: -0.2), BinaryInput(a: -0.8, b: -1.0),
                BinaryInput(a: 0.0, b: -0.0), BinaryInput(a: -0.0, b: -0.0)
            ],
            [
                BinaryInput(a: .infinity, b: .infinity), BinaryInput(a: -.infinity, b: -.infinity),
                BinaryInput(a: .infinity, b: -1.0), BinaryInput(a: -1.0, b: -.infinity),
                BinaryInput(a: .nan, b: 1.0), BinaryInput(a: 1.0, b: .nan),
                BinaryInput(a: Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
                BinaryInput(a: Double.leastNonzeroMagnitude, b: -Double.leastNonzeroMagnitude)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: 0.414213562373095, b: 1.0), BinaryInput(a: 0.4142135623730951, b: 1.0),
            BinaryInput(a: 1.0, b: 0.414213562373095),
            BinaryInput(a: Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
            BinaryInput(a: Double.greatestFiniteMagnitude, b: -Double.greatestFiniteMagnitude),
            BinaryInput(a: Double.leastNonzeroMagnitude, b: Double.leastNonzeroMagnitude),
            BinaryInput(a: 1.0e-300, b: 1.0e300), BinaryInput(a: 1.0e300, b: -1.0e-300)
        ],
        classMatrixCases: Self.atan2ClassMatrix()
    )

    private static let hypotSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: 3.0, b: 4.0), BinaryInput(a: -5.0, b: 12.0), BinaryInput(a: 0.0, b: 0.0),
            BinaryInput(a: -0.0, b: -0.0), BinaryInput(a: 1.0e200, b: 1.0e200), BinaryInput(a: 1.0e-200, b: 1.0e-200)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: 3.0, b: 4.0), BinaryInput(a: 1.0e308, b: 1.0e308),
                BinaryInput(a: Double.leastNonzeroMagnitude, b: Double.leastNonzeroMagnitude),
                BinaryInput(a: .infinity, b: .nan), BinaryInput(a: -.infinity, b: .nan),
                BinaryInput(a: .nan, b: .infinity), BinaryInput(a: .nan, b: 1.0),
                BinaryInput(a: -0.0, b: 0.0)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: 0x1.0p500.nextDown, b: 0x1.0p500.nextDown),
            BinaryInput(a: 0x1.0p500, b: 0x1.0p500),
            BinaryInput(a: 0x1.0p-450.nextDown, b: 0x1.0p-450.nextDown),
            BinaryInput(a: 0x1.0p-450, b: 0x1.0p-450),
            BinaryInput(a: 1.0e308, b: 1.0e308),
            BinaryInput(a: Double.greatestFiniteMagnitude, b: Double.greatestFiniteMagnitude),
            BinaryInput(a: Double.leastNonzeroMagnitude, b: Double.leastNonzeroMagnitude),
            BinaryInput(a: 1.0, b: Double.leastNonzeroMagnitude)
        ],
        classMatrixCases: Self.hypotClassMatrix()
    )

    private static let stepSpec = BinaryTestSpec(
        homogeneousPairs: [
            BinaryInput(a: -1.0, b: 0.0), BinaryInput(a: 0.0, b: 0.0),
            BinaryInput(a: -0.0, b: 0.0), BinaryInput(a: 1.0, b: 0.0)
        ],
        heterogeneousPairs: [
            [
                BinaryInput(a: -2.0, b: 0.0), BinaryInput(a: 0.0, b: 0.0),
                BinaryInput(a: 2.0, b: 0.0), BinaryInput(a: -0.0, b: 0.0),
                BinaryInput(a: .nan, b: 0.0), BinaryInput(a: 0.0, b: .nan),
                BinaryInput(a: -.infinity, b: -.infinity), BinaryInput(a: .infinity, b: .infinity)
            ]
        ],
        stabilityTransitions: [
            BinaryInput(a: 1.0.nextDown, b: 1.0), BinaryInput(a: 1.0, b: 1.0), BinaryInput(a: 1.0.nextUp, b: 1.0),
            BinaryInput(a: -Double.leastNonzeroMagnitude, b: 0.0), BinaryInput(a: Double.leastNonzeroMagnitude, b: 0.0)
        ]
    ) { x, edge in x < edge ? 0.0 : 1.0 }
}

// MARK: - Compile-Time Exhaustive Ternary & Dual-Unary Specs (Zero default: Branches)

extension SIMDTernaryOperation {
    var spec: TernaryTestSpec {
        switch self {
        case .clamp:
            TernaryTestSpec(
                homogeneousTriplets: [
                    TernaryInput(x: -15.0, lower: -10.0, upper: 10.0),
                    TernaryInput(x: 0.0, lower: -10.0, upper: 10.0),
                    TernaryInput(x: 15.0, lower: -10.0, upper: 10.0)
                ],
                heterogeneousTriplets: [
                    [
                        TernaryInput(x: -15.0, lower: -10.0, upper: 10.0),
                        TernaryInput(x: 5.0, lower: -10.0, upper: 10.0),
                        TernaryInput(x: 15.0, lower: -10.0, upper: 10.0),
                        TernaryInput(x: .nan, lower: -1.0, upper: 1.0),
                        TernaryInput(x: -0.0, lower: 0.0, upper: 1.0),
                        TernaryInput(x: .infinity, lower: -1.0, upper: 1.0),
                        TernaryInput(x: -.infinity, lower: -1.0, upper: 1.0),
                        TernaryInput(x: .nan, lower: .nan, upper: .nan)
                    ]
                ]
            ) { x, lo, hi in
                SIMDExactReferenceOracles.ieeeMinimumNumber(
                    SIMDExactReferenceOracles.ieeeMaximumNumber(x, lo), hi)
            }

        case .clampPropagating:
            TernaryTestSpec(
                homogeneousTriplets: [
                    TernaryInput(x: -15.0, lower: -10.0, upper: 10.0),
                    TernaryInput(x: 0.0, lower: -10.0, upper: 10.0),
                    TernaryInput(x: 15.0, lower: -10.0, upper: 10.0)
                ],
                heterogeneousTriplets: [
                    [
                        TernaryInput(x: -15.0, lower: -10.0, upper: 10.0),
                        TernaryInput(x: 5.0, lower: -10.0, upper: 10.0),
                        TernaryInput(x: 15.0, lower: -10.0, upper: 10.0),
                        TernaryInput(x: .nan, lower: -1.0, upper: 1.0),
                        TernaryInput(x: 0.0, lower: .nan, upper: 1.0),
                        TernaryInput(x: 0.0, lower: -1.0, upper: .nan),
                        TernaryInput(x: -0.0, lower: 0.0, upper: 1.0),
                        TernaryInput(x: .nan, lower: .nan, upper: .nan)
                    ]
                ]
            ) { x, lo, hi in
                SIMDExactReferenceOracles.ieeeMinimum(
                    SIMDExactReferenceOracles.ieeeMaximum(x, lo), hi)
            }

        case .mix:
            TernaryTestSpec(
                homogeneousTriplets: [
                    TernaryInput(x: 1.0, lower: 5.0, upper: 0.0),
                    TernaryInput(x: 1.0, lower: 5.0, upper: 0.5),
                    TernaryInput(x: 1.0, lower: 5.0, upper: 1.0),
                    TernaryInput(x: -10.0, lower: 20.0, upper: 0.25)
                ],
                heterogeneousTriplets: [
                    [
                        TernaryInput(x: 1.0, lower: 5.0, upper: 0.0),
                        TernaryInput(x: 1.0, lower: 5.0, upper: 1.0),
                        TernaryInput(x: 1.0, lower: .infinity, upper: 0.0),
                        TernaryInput(x: .infinity, lower: 1.0, upper: 1.0),
                        TernaryInput(x: -0.0, lower: -0.0, upper: 0.5),
                        TernaryInput(x: 1.0, lower: 5.0, upper: .nan),
                        TernaryInput(x: .nan, lower: 5.0, upper: 0.5),
                        TernaryInput(x: 1.0, lower: 5.0, upper: -0.5)
                    ]
                ]
            ) { a, b, t in a.addingProduct(t, b - a) }

        case .smoothstep:
            TernaryTestSpec(
                homogeneousTriplets: [
                    TernaryInput(x: -1.0, lower: 0.0, upper: 1.0),
                    TernaryInput(x: 0.25, lower: 0.0, upper: 1.0),
                    TernaryInput(x: 0.5, lower: 0.0, upper: 1.0),
                    TernaryInput(x: 2.0, lower: 0.0, upper: 1.0),
                    TernaryInput(x: 0.5, lower: 1.0, upper: 0.0)
                ],
                heterogeneousTriplets: [
                    [
                        TernaryInput(x: -1.0, lower: 0.0, upper: 1.0),
                        TernaryInput(x: 0.5, lower: 0.0, upper: 1.0),
                        TernaryInput(x: 2.0, lower: 0.0, upper: 1.0),
                        TernaryInput(x: 0.5, lower: 0.5, upper: 0.5),
                        TernaryInput(x: .nan, lower: 0.0, upper: 1.0),
                        TernaryInput(x: 0.5, lower: .nan, upper: 1.0),
                        TernaryInput(x: .infinity, lower: 0.0, upper: 1.0),
                        TernaryInput(x: 0.5, lower: -.infinity, upper: .infinity)
                    ]
                ]
            ) { x, e0, e1 in
                let raw = (x - e0) / (e1 - e0)
                let u = SIMDExactReferenceOracles.ieeeMinimumNumber(
                    SIMDExactReferenceOracles.ieeeMaximumNumber(raw, 0.0), 1.0)
                return u * u * 3.0.addingProduct(-2.0, u)
            }
        }
    }
}

extension SIMDDualUnaryOperation {
    var spec: DualUnaryTestSpec {
        switch self {
        case .sincos:
            DualUnaryTestSpec(
                homogeneousInputs: [-10.5, -Double.pi, -1.0, -0.1, 0.0, 0.1, 1.0, Double.pi, 10.5],
                heterogeneousLanes: [
                    [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
                    [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
                ],
                stabilityTransitions: TransitionTables.trig
            ) { cls in
                DualExpectedResult(
                    first: SIMDUnaryOperation.sin.spec.classExpectation(cls),
                    second: SIMDUnaryOperation.cos.spec.classExpectation(cls)
                )
            }

        case .sincospi:
            DualUnaryTestSpec(
                homogeneousInputs: [-2.25, -1.5, -0.75, -0.25, 0.0, 0.25, 0.75, 1.5, 2.25],
                heterogeneousLanes: [
                    [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
                    [0.5, 1.0, -1.0, -0.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
                ],
                stabilityTransitions: TransitionTables.piTrig
            ) { cls in
                DualExpectedResult(
                    first: SIMDUnaryOperation.sinpi.spec.classExpectation(cls),
                    second: SIMDUnaryOperation.cospi.spec.classExpectation(cls)
                )
            }
        }
    }
}
