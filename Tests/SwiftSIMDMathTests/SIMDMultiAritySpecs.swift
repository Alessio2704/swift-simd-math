import Foundation
import SwiftSIMDMathTestSupport

// MARK: - Compile-Time Exhaustive Binary Specs (Zero default: Branches)

extension SIMDBinaryOperation {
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
        maxULP: 2,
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
        ]
    ) { SIMDExactReferenceOracles.ieeePower($0, $1) }

    private static let minSpec = BinaryTestSpec(
        maxULP: 0,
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
        maxULP: 0,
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
        maxULP: 0,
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
        maxULP: 0,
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

    /// Full IEEE-754 class-pair Cartesian expectation matrix (361 pairs for `pow`, 100 pairs for others).
    func classMatrixCases() -> [(BinaryInput, ExpectedIEEE754Result)] {
        switch self {
        case .pow:
            return PowIEEE754Class.allCases.flatMap { xCls in
                PowIEEE754Class.allCases.map { yCls in
                    let input = BinaryInput(a: xCls.representative, b: yCls.representative)
                    let ref = Self.powSpec.oracle(input.a, input.b)
                    return (input, ExpectedIEEE754Result.fromOracle(ref, maxULP: 2))
                }
            }

        case .atan2, .hypot, .min, .max, .minimum, .maximum, .step:
            let opSpec = spec
            return IEEE754Class.allCases.flatMap { aCls in
                IEEE754Class.allCases.map { bCls in
                    let input = BinaryInput(a: aCls.representative, b: bCls.representative)
                    let ref = opSpec.oracle(input.a, input.b)
                    return (input, ExpectedIEEE754Result.fromOracle(ref, maxULP: opSpec.maxULP))
                }
            }
        }
    }

    private static let atan2Spec = BinaryTestSpec(
        maxULP: 2,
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
        ]
    ) { Foundation.atan2($0, $1) }

    private static let hypotSpec = BinaryTestSpec(
        maxULP: 1,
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
        ]
    ) { Foundation.hypot($0, $1) }

    private static let stepSpec = BinaryTestSpec(
        maxULP: 0,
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
                maxULP: 0,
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
                maxULP: 0,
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
                maxULP: 0,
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
                maxULP: 0,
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

    /// Full 10 x 10 x 10 = 1,000 IEEE-754 class-triplet Cartesian matrix.
    func classMatrixCases() -> [(TernaryInput, ExpectedIEEE754Result)] {
        let opSpec = spec
        var result: [(TernaryInput, ExpectedIEEE754Result)] = []
        result.reserveCapacity(1000)
        for xCls in IEEE754Class.allCases {
            for loCls in IEEE754Class.allCases {
                for hiCls in IEEE754Class.allCases {
                    let input = TernaryInput(
                        x: xCls.representative, lower: loCls.representative, upper: hiCls.representative)
                    let ref = opSpec.oracle(input.x, input.lower, input.upper)
                    result.append((input, ExpectedIEEE754Result.fromOracle(ref, maxULP: opSpec.maxULP)))
                }
            }
        }
        return result
    }
}

extension SIMDDualUnaryOperation {
    var spec: DualUnaryTestSpec {
        switch self {
        case .sincos:
            DualUnaryTestSpec(
                maxULP: 2,
                homogeneousInputs: [-10.5, -Double.pi, -1.0, -0.1, 0.0, 0.1, 1.0, Double.pi, 10.5],
                heterogeneousLanes: [
                    [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
                    [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
                ],
                stabilityTransitions: SIMDUnaryOperation.trigTransitions,
                classExpectation: { cls in
                    DualExpectedResult(
                        first: SIMDUnaryOperation.sin.spec.classExpectation(cls),
                        second: SIMDUnaryOperation.cos.spec.classExpectation(cls)
                    )
                },
                oracle: { x in
                    let ref = SIMDExactReferenceOracles.sineCosine(x)
                    return DualScalar(first: ref.sin, second: ref.cos)
                }
            )

        case .sincospi:
            DualUnaryTestSpec(
                maxULP: 2,
                homogeneousInputs: [-2.25, -1.5, -0.75, -0.25, 0.0, 0.25, 0.75, 1.5, 2.25],
                heterogeneousLanes: [
                    [-1.7, -0.8, -0.3, 0.15, 0.65, 1.25, 2.4, 3.9],
                    [0.5, 1.0, -1.0, -0.0, .infinity, -.infinity, .nan, 0x1.0p52 + 1.0]
                ],
                stabilityTransitions: SIMDUnaryOperation.piTrigTransitions,
                classExpectation: { cls in
                    DualExpectedResult(
                        first: SIMDUnaryOperation.sinpi.spec.classExpectation(cls),
                        second: SIMDUnaryOperation.cospi.spec.classExpectation(cls)
                    )
                },
                oracle: { x in
                    DualScalar(first: SIMDUnaryOperation.scalarSinPi(x), second: SIMDUnaryOperation.scalarCosPi(x))
                }
            )
        }
    }
}
