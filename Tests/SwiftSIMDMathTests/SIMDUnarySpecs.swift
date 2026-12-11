import SwiftSIMDMathTestSupport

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

    private static let expTransitions: [Double] = [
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

    private static let logTransitions: [Double] = [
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

    private static let expSpec = UnaryTestSpec(
        homogeneousInputs: [-15.0, -5.0, -1.0, -0.34657359, 0.0, 0.34657359, 1.0, 5.0, 10.0, 50.0],
        heterogeneousLanes: [
            [-12.0, -0.5, 0.5, 12.0, -720.0, 0.0, 709.0, 3.5],
            [1.0, .nan, -750.0, .infinity, -.infinity, -730.0, 709.78, -0.0]
        ],
        stabilityTransitions: expTransitions,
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
            stabilityTransitions: logTransitions,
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

    static let trigTransitions: [Double] = [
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

    private static let sinSpec = UnaryTestSpec(
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: trigTransitions,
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
        stabilityTransitions: trigTransitions,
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
        stabilityTransitions: trigTransitions,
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

    static let piTrigTransitions: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e20, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
        -0x1.0p52 + 0.5, -0x1.0p50, -2.5, -2.0, -1.5, -1.0, -0.5, -0.25, -0.0, 0.0,
        Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.0, 2.5, 0x1.0p50.nextDown, 0x1.0p50,
        0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0, 0x1.0p53, 1.0e20, Double.greatestFiniteMagnitude
    ]

    private static let sinpiSpec = UnaryTestSpec(
        homogeneousInputs: [-2.25, -1.5, -0.75, -0.25, 0.0, 0.25, 0.75, 1.5, 2.25],
        heterogeneousLanes: [
            [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
            [0.5, 1.0, -1.0, -0.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
        ],
        stabilityTransitions: piTrigTransitions,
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
        stabilityTransitions: piTrigTransitions,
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
        stabilityTransitions: piTrigTransitions,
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
}
