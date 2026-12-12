import SwiftSIMDMath

// MARK: - Compile-Time Exhaustive Binary Operation Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    public var spec: SIMDBinarySpec {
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
}

// MARK: - Binary Specs

extension SIMDBinaryOperation {
    private static let powSpec = SIMDBinarySpec(
        maxULP: 2,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("powColdBase(x <= 0 or subnormal)", anchors: [(-2.0, -3.0)]) { x, _ in
                x <= 0.0 || x < Double.leastNormalMagnitude
            },
            .init("powColdScale(|y*log2(x)| >= 1021)", anchors: [(2.0, 1023.0), (2.0, -1074.0)]) { x, y in
                x > 0.0 && Swift.abs(y * SIMDMath.log2(x)) >= 1021.0
            }
        ]),
        boundaryAnchors: [
            (1.0.nextUp, 1.0e18),
            (1.0, SIMDIEEE754Constants.canonicalSignalingNaN),
            (SIMDIEEE754Constants.canonicalSignalingNaN, 0.0),
            (1.0, Double(bitPattern: 0x7FF8_0000_0000_0042))
        ],
        ieee754Spec: BinaryIEEE754Spec(classMatrixCases: Self.powClassMatrix())
    )

    private static let atan2Spec = SIMDBinarySpec(
        maxULP: 2,
        codomain: .closed((-Double.pi)...Double.pi),
        coldPathContract: .finiteRegimes(cold: [
            .init(
                "atan2Cold(subnormal or >= 2^1021)",
                anchors: [
                    (0.0, -0.0), (-0.0, -0.0),
                    (-4.0 * Double.leastNonzeroMagnitude, 2.0 * Double.leastNonzeroMagnitude),
                    (Double.greatestFiniteMagnitude, Double.greatestFiniteMagnitude)
                ]
            ) { y, x in
                let ay = Swift.abs(y)
                let ax = Swift.abs(x)
                return ay < Double.leastNormalMagnitude || ax < Double.leastNormalMagnitude
                    || ay >= 0x1.0p1021 || ax >= 0x1.0p1021
            }
        ]),
        boundaryAnchors: [(1.0, 1.0), (-1.0, -1.0), (1.0e-300, 1.0e300)],
        ieee754Spec: BinaryIEEE754Spec(classMatrixCases: Self.atan2ClassMatrix())
    )

    private static let hypotSpec = SIMDBinarySpec(
        maxULP: 1,
        codomain: .nonNegative,
        coldPathContract: .finiteRegimes(cold: [
            .init(
                "hypotColdSmall(max < 2^-450)",
                anchors: [(Double.leastNonzeroMagnitude, Double.leastNonzeroMagnitude)]
            ) { x, y in
                Swift.max(Swift.abs(x), Swift.abs(y)) < 0x1.0p-450
            },
            .init("hypotColdLarge(max >= 2^500)", anchors: [(0x1.0p500, 0x1.0p500), (1.0e308, 1.0e308)]) { x, y in
                Swift.max(Swift.abs(x), Swift.abs(y)) >= 0x1.0p500
            }
        ]),
        boundaryAnchors: [(3.0, 4.0), (0x1.0p-450, 0x1.0p-450), (.infinity, .nan)],
        ieee754Spec: BinaryIEEE754Spec(classMatrixCases: Self.hypotClassMatrix())
    )

    private static let minSpec = SIMDBinarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (SIMDIEEE754Constants.canonicalSignalingNaN, 3.0)
        ],
        ieee754Spec: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMinimumNumber($0, $1) }
    )

    private static let maxSpec = SIMDBinarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (SIMDIEEE754Constants.canonicalSignalingNaN, 3.0)
        ],
        ieee754Spec: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMaximumNumber($0, $1) }
    )

    private static let minimumSpec = SIMDBinarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (3.0, .nan),
            (SIMDIEEE754Constants.canonicalSignalingNaN, 3.0)
        ],
        ieee754Spec: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMinimum($0, $1) }
    )

    private static let maximumSpec = SIMDBinarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (3.0, .nan),
            (SIMDIEEE754Constants.canonicalSignalingNaN, 3.0)
        ],
        ieee754Spec: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMaximum($0, $1) }
    )

    private static let stepSpec = SIMDBinarySpec(
        maxULP: 0,
        codomain: .discreteSet([0.0, 1.0]),
        coldPathContract: .branchless,
        boundaryAnchors: [(1.0.nextDown, 1.0), (1.0, 1.0), (1.0.nextUp, 1.0), (-0.0, 0.0), (.nan, 0.0)],
        ieee754Spec: BinaryIEEE754Spec { SIMDExactReferenceOracles.step($0, edge: $1) }
    )
}

// MARK: - Binary IEEE-754 Special-Value Matrices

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
            case .signalingNaN: SIMDIEEE754Constants.canonicalSignalingNaN
            }
        }
    }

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
            || yCls == .negativeLarge || yCls == .positiveLarge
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
}
