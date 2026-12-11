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

    /// Full IEEE-754 class-pair Cartesian expectation matrix (361 pairs for `pow`, 100 pairs for others).
    func classMatrixCases() -> [(BinaryInput, ExpectedIEEE754Result)] {
        switch self {
        case .pow:
            return PowIEEE754Class.allCases.flatMap { xCls in
                PowIEEE754Class.allCases.map { yCls in
                    let input = BinaryInput(a: xCls.representative, b: yCls.representative)
                    return (input, Self.powClassExpectation(xCls, yCls))
                }
            }

        case .atan2:
            return IEEE754Class.allCases.flatMap { yCls in
                IEEE754Class.allCases.map { xCls in
                    (
                        BinaryInput(a: yCls.representative, b: xCls.representative),
                        Self.atan2ClassExpectation(yCls, xCls)
                    )
                }
            }

        case .hypot:
            return IEEE754Class.allCases.flatMap { aCls in
                IEEE754Class.allCases.map { bCls in
                    (
                        BinaryInput(a: aCls.representative, b: bCls.representative),
                        Self.hypotClassExpectation(aCls, bCls)
                    )
                }
            }

        case .min, .max, .minimum, .maximum, .step:
            guard let oracle = spec.oracle else { return [] }
            return IEEE754Class.allCases.flatMap { aCls in
                IEEE754Class.allCases.map { bCls in
                    let input = BinaryInput(a: aCls.representative, b: bCls.representative)
                    return (input, ExpectedIEEE754Result.fromOracle(oracle(input.a, input.b), maxULP: 0))
                }
            }
        }
    }

    private static func powClassExpectation(_ xCls: PowIEEE754Class, _ yCls: PowIEEE754Class) -> ExpectedIEEE754Result {
        if xCls == .signalingNaN || yCls == .signalingNaN { return .nan }
        if yCls == .negativeZero || yCls == .positiveZero { return .exact(1.0) }
        if xCls == .positiveOne { return .exact(1.0) }
        if xCls == .quietNaN || yCls == .quietNaN { return .nan }
        if xCls == .negativeOne, yCls == .negativeInfinity || yCls == .positiveInfinity { return .exact(1.0) }
        if let special = powInfinityOrZeroExpectation(xCls, yCls) { return special }
        let x = xCls.representative
        let yIsOddInt =
            yCls == .negativeOddInteger || yCls == .positiveOddInteger
            || yCls == .negativeOne || yCls == .positiveOne
        let yIsInt =
            yIsOddInt || yCls == .negativeEvenInteger || yCls == .positiveEvenInteger
            || yCls == .negativeLarge || yCls == .positiveLarge || yCls == .negativeOne || yCls == .positiveOne
        if x < 0.0, !yIsInt { return .nan }
        return powExtremeMagnitudeExpectation(xCls: xCls, yCls: yCls, isNegSign: x < 0.0 && yIsOddInt)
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
        ]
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
        ]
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
                    result.append((input, ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)))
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
                homogeneousInputs: [-10.5, -Double.pi, -1.0, -0.1, 0.0, 0.1, 1.0, Double.pi, 10.5],
                heterogeneousLanes: [
                    [-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5],
                    [0.5, -0.0, 0.0, .infinity, -.infinity, .nan, 1.0e22, -1.0e100]
                ],
                stabilityTransitions: SIMDUnaryOperation.trigTransitions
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
                stabilityTransitions: SIMDUnaryOperation.piTrigTransitions
            ) { cls in
                DualExpectedResult(
                    first: SIMDUnaryOperation.sinpi.spec.classExpectation(cls),
                    second: SIMDUnaryOperation.cospi.spec.classExpectation(cls)
                )
            }
        }
    }
}
