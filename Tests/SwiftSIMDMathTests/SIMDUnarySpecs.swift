import Foundation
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
        maxULP: 1,
        homogeneousInputs: [-15.0, -5.0, -1.0, -0.34657359, 0.0, 0.34657359, 1.0, 5.0, 10.0, 50.0],
        heterogeneousLanes: [
            [-12.0, -0.5, 0.5, 12.0, -720.0, 0.0, 709.0, 3.5],
            [1.0, .nan, -750.0, .infinity, -.infinity, -730.0, 709.78, -0.0]
        ],
        stabilityTransitions: expTransitions,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity: .positiveZero
            case .negativeNormal: .finite(Foundation.exp(cls.representative), maxULP: 1)
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveNormal: .finite(Foundation.exp(cls.representative), maxULP: 1)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        oracle: { Foundation.exp($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let logSpec = makeLogSpec { Foundation.log($0) }
    private static let log2Spec = makeLogSpec { Foundation.log2($0) }
    private static let log10Spec = makeLogSpec { Foundation.log10($0) }

    private static func makeLogSpec(oracle: @escaping @Sendable (Double) -> Double) -> UnaryTestSpec {
        let eligible: @Sendable (Double) -> Bool = { $0 > 0.0 && $0.isFinite }
        return UnaryTestSpec(
            maxULP: 2,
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
                case .positiveSubnormal, .positiveNormal: .finite(oracle(cls.representative), maxULP: 2)
                case .positiveInfinity: .positiveInfinity
                }
            },
            oracle: oracle,
            exponentSweepEligible: eligible
        )
    }

    private static let absSpec = UnaryTestSpec(
        maxULP: 0,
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

    private static func scalarExp10(_ x: Double) -> Double {
        #if canImport(Darwin)
            __exp10(x)
        #else
            Foundation.pow(10.0, x)
        #endif
    }

    private static let exp2Spec = UnaryTestSpec(
        maxULP: 1,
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
            case .negativeNormal: .finite(Foundation.exp2(cls.representative), maxULP: 1)
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveNormal: .finite(Foundation.exp2(cls.representative), maxULP: 1)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        oracle: { Foundation.exp2($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let exp10Spec = UnaryTestSpec(
        maxULP: 1,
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
            case .negativeNormal: .finite(Self.scalarExp10(cls.representative), maxULP: 1)
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveNormal: .finite(Self.scalarExp10(cls.representative), maxULP: 1)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        oracle: { Self.scalarExp10($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let expm1Spec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeNormal: .finite(Foundation.expm1(cls.representative), maxULP: 2)
            case .negativeSubnormal: .subnormal(cls.representative, maxULP: 1)
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveSubnormal: .subnormal(cls.representative, maxULP: 1)
            case .positiveNormal: .finite(Foundation.expm1(cls.representative), maxULP: 2)
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        },
        oracle: { Foundation.expm1($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let log1pSpec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeSubnormal: .subnormal(cls.representative, maxULP: 1)
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveSubnormal: .subnormal(cls.representative, maxULP: 1)
            case .positiveNormal: .finite(Foundation.log1p(cls.representative), maxULP: 2)
            case .positiveInfinity: .positiveInfinity
            }
        },
        oracle: { Foundation.log1p($0) },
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
        maxULP: 2,
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: trigTransitions,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeZero:
                .negativeZero

            case .positiveZero:
                .positiveZero

            case .negativeSubnormal, .positiveSubnormal:
                .subnormal(cls.representative, maxULP: 1)

            case .negativeNormal, .positiveNormal:
                .finite(SIMDExactReferenceOracles.sine(cls.representative), maxULP: 2)
            }
        },
        oracle: { SIMDExactReferenceOracles.sine($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let cosSpec = UnaryTestSpec(
        maxULP: 2,
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: trigTransitions,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal:
                .exact(1.0)

            case .negativeNormal, .positiveNormal:
                .finite(SIMDExactReferenceOracles.cosine(cls.representative), maxULP: 2)
            }
        },
        oracle: { SIMDExactReferenceOracles.cosine($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    // Darwin Foundation.tan deviates by up to 2 ULP near pi/4 (so a <= 1-2 ULP SIMD kernel can differ by 3 ULP).
    private static let tanSpec = UnaryTestSpec(
        maxULP: 3,
        homogeneousInputs: [-10.5, -3.141592653589793, -1.0, -0.1, 0.0, 0.1, 1.0, 2.5, 10.5],
        heterogeneousLanes: [
            [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
            [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
        ],
        stabilityTransitions: trigTransitions,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeZero:
                .negativeZero

            case .positiveZero:
                .positiveZero

            case .negativeSubnormal, .positiveSubnormal:
                .subnormal(cls.representative, maxULP: 1)

            case .negativeNormal, .positiveNormal:
                .finite(SIMDExactReferenceOracles.tangent(cls.representative), maxULP: 2)
            }
        },
        oracle: { SIMDExactReferenceOracles.tangent($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let asinSpec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeSubnormal, .positiveSubnormal:
                .subnormal(cls.representative, maxULP: 1)

            case .negativeZero:
                .negativeZero

            case .positiveZero:
                .positiveZero
            }
        },
        oracle: { Foundation.asin($0) },
        exponentSweepEligible: { Swift.abs($0) <= 1.0 }
    )

    private static let acosSpec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal:
                .finite(Double.pi * 0.5, maxULP: 1)
            }
        },
        oracle: { Foundation.acos($0) },
        exponentSweepEligible: { Swift.abs($0) <= 1.0 }
    )

    private static let atanSpec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeSubnormal, .positiveSubnormal: .subnormal(cls.representative, maxULP: 1)
            case .negativeNormal, .positiveNormal: .finite(Foundation.atan(cls.representative), maxULP: 2)
            case .quietNaN, .signalingNaN: .nan
            }
        },
        oracle: { Foundation.atan($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    static func scalarSinPi(_ x: Double) -> Double {
        #if canImport(Darwin)
            return __sinpi(x)
        #else
            if !x.isFinite { return .nan }
            if Swift.abs(x) >= 0x1.0p53 { return x * 0.0 }
            let y = x * 2.0
            let q = y.rounded(.toNearestOrAwayFromZero)
            let r = (y - q) * (Double.pi * 0.5)
            let val: Double =
                switch Int64(q) & 3 {
                case 0: Foundation.sin(r)
                case 1: Foundation.cos(r)
                case 2: -Foundation.sin(r)
                default: -Foundation.cos(r)
                }
            return val == 0.0 ? x * 0.0 : val
        #endif
    }

    static func scalarCosPi(_ x: Double) -> Double {
        #if canImport(Darwin)
            return __cospi(x)
        #else
            if !x.isFinite { return .nan }
            if Swift.abs(x) >= 0x1.0p53 { return 1.0 }
            let y = x * 2.0
            let q = y.rounded(.toNearestOrAwayFromZero)
            let r = (y - q) * (Double.pi * 0.5)
            let val: Double =
                switch Int64(q) & 3 {
                case 0: Foundation.cos(r)
                case 1: -Foundation.sin(r)
                case 2: -Foundation.cos(r)
                default: Foundation.sin(r)
                }
            return val == 0.0 ? 0.0 : val
        #endif
    }

    private static func scalarTanPi(_ x: Double) -> Double {
        #if canImport(Darwin)
            let s = __sinpi(x)
            let c = __cospi(x)
            if !x.isFinite || s == 0.0 || c == 0.0 {
                return __tanpi(x)
            }
            return s / c
        #else
            if !x.isFinite { return .nan }
            if Swift.abs(x) >= 0x1.0p53 { return x * 0.0 }
            let y = x * 2.0
            let q = y.rounded(.toNearestOrAwayFromZero)
            let f = y - q
            let qi = Int64(q)
            let isOdd = (qi & 1) != 0
            if f == 0.0 {
                let qSign = UInt64(bitPattern: (qi & 2) << 62)
                if isOdd { return Double(bitPattern: 0x7FF0_0000_0000_0000 ^ qSign) }
                return Double(bitPattern: (x.bitPattern & 0x8000_0000_0000_0000) ^ qSign)
            }
            let r = f * (Double.pi * 0.5)
            return isOdd ? (-Foundation.cos(r) / Foundation.sin(r)) : Foundation.tan(r)
        #endif
    }

    static let piTrigTransitions: [Double] = [
        -Double.greatestFiniteMagnitude, -1.0e20, -0x1.0p53, -0x1.0p52 - 1.0, -0x1.0p52,
        -0x1.0p52 + 0.5, -0x1.0p50, -2.5, -2.0, -1.5, -1.0, -0.5, -0.25, -0.0, 0.0,
        Double.leastNonzeroMagnitude, 0.25, 0.5, 1.0, 1.5, 2.0, 2.5, 0x1.0p50.nextDown, 0x1.0p50,
        0x1.0p52 - 0.5, 0x1.0p52, 0x1.0p52 + 1.0, 0x1.0p53, 1.0e20, Double.greatestFiniteMagnitude
    ]

    private static let sinpiSpec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeSubnormal, .positiveSubnormal: .subnormal(scalarSinPi(cls.representative), maxULP: 1)
            case .negativeNormal, .positiveNormal: .finite(scalarSinPi(cls.representative), maxULP: 2)
            }
        },
        oracle: { scalarSinPi($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let cospiSpec = UnaryTestSpec(
        maxULP: 2,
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
            case .negativeNormal, .positiveNormal: .finite(scalarCosPi(cls.representative), maxULP: 2)
            }
        },
        oracle: { scalarCosPi($0) },
        exponentSweepEligible: { $0.isFinite }
    )

    private static let tanpiSpec = UnaryTestSpec(
        maxULP: 3,
        homogeneousInputs: [-2.25, -1.25, -0.75, -0.25, 0.0, 0.25, 0.75, 1.25, 2.25],
        heterogeneousLanes: [
            [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
            [0.5, -0.5, 1.0, -1.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
        ],
        stabilityTransitions: piTrigTransitions,
        classExpectation: { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeZero:
                .negativeZero

            case .positiveZero:
                .positiveZero

            case .negativeSubnormal, .positiveSubnormal:
                .subnormal(scalarTanPi(cls.representative), maxULP: 1)

            case .negativeNormal, .positiveNormal:
                ExpectedIEEE754Result.fromOracle(scalarTanPi(cls.representative), maxULP: 3)
            }
        },
        oracle: { scalarTanPi($0) },
        exponentSweepEligible: { $0.isFinite }
    )
}
