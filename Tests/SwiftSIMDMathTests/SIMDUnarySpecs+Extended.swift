import SwiftSIMDMathTestSupport

// MARK: - Cube Root & Unary Shaping Grounding Specs (cbrt, sign, fract)

extension SIMDUnaryOperation {
    static let sinhSpec = UnaryTestSpec(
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

    static let coshSpec = UnaryTestSpec(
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

    static let tanhSpec = UnaryTestSpec(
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

    static let asinhSpec = UnaryTestSpec(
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

    static let acoshSpec = UnaryTestSpec(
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

    static let atanhSpec = UnaryTestSpec(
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

    static let cbrtSpec = UnaryTestSpec(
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

    static let signSpec = UnaryTestSpec(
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

    static let fractSpec = UnaryTestSpec(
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

    static let erfSpec = UnaryTestSpec(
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

    static let erfcSpec = UnaryTestSpec(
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

    static let tgammaSpec = UnaryTestSpec(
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

    static let lgammaSpec = UnaryTestSpec(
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
