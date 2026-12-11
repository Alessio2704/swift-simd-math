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

// MARK: - Strongly-Typed Input & Output Containers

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

struct DualOutput: Sendable {
    let first: Double
    let second: Double
}

// MARK: - Lean IEEE-754 Special-Value Matrix Spec Containers

struct UnaryIEEE754Spec: Sendable {
    let extraPoles: [(Double, ExpectedIEEE754Result)]
    let classExpectation: @Sendable (IEEE754Class) -> ExpectedIEEE754Result

    var classMatrixCases: [(Double, ExpectedIEEE754Result)] {
        IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) } + extraPoles
    }

    init(
        extraPoles: [(Double, ExpectedIEEE754Result)] = [],
        classExpectation: @escaping @Sendable (IEEE754Class) -> ExpectedIEEE754Result
    ) {
        self.extraPoles = extraPoles
        self.classExpectation = classExpectation
    }
}

struct BinaryIEEE754Spec: Sendable {
    let classMatrixCases: [(BinaryInput, ExpectedIEEE754Result)]

    init(classMatrixCases: [(BinaryInput, ExpectedIEEE754Result)]) {
        self.classMatrixCases = classMatrixCases
    }

    init(oracle: (Double, Double) -> Double) {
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

struct TernaryIEEE754Spec: Sendable {
    let classMatrixCases: [(TernaryInput, ExpectedIEEE754Result)]

    init(oracle: (Double, Double, Double) -> Double) {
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

struct DualUnaryIEEE754Spec: Sendable {
    let classExpectation: @Sendable (IEEE754Class) -> DualExpectedResult

    var classMatrixCases: [(Double, DualExpectedResult)] {
        IEEE754Class.allCases.map { ($0.representative, classExpectation($0)) }
    }
}

// MARK: - Compile-Time Exhaustive Unary IEEE-754 Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    var ieee754Spec: UnaryIEEE754Spec {
        switch self {
        case .exp: Self.expSpec
        case .exp2: Self.exp2Spec
        case .exp10: Self.exp10Spec
        case .expm1: Self.expm1Spec
        case .log, .log2, .log10: Self.logSpec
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

    private static let expSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .positiveZero
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
        case .positiveInfinity: .positiveInfinity
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let exp2Spec = expSpec
    private static let exp10Spec = expSpec

    private static let expm1Spec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .exact(-1.0)
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveInfinity: .positiveInfinity
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let logSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .negativeSubnormal, .quietNaN, .signalingNaN: .nan
        case .negativeZero, .positiveZero: .negativeInfinity
        case .positiveSubnormal, .positiveNormal: .anyFinite
        case .positiveInfinity: .positiveInfinity
        }
    }

    private static let log1pSpec = UnaryIEEE754Spec(
        extraPoles: [(-1.0, .negativeInfinity)]
    ) { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .quietNaN, .signalingNaN: .nan
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveNormal: .anyFinite
        case .positiveInfinity: .positiveInfinity
        }
    }

    private static let sinSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeNormal, .positiveNormal: .anyFinite
        }
    }

    private static let cosSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
        case .negativeNormal, .positiveNormal: .anyFinite
        }
    }

    private static let tanSpec = sinSpec
    private static let sinpiSpec = sinSpec
    private static let cospiSpec = cosSpec

    private static let tanpiSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeNormal: .negativeInfinity
        case .positiveNormal: .positiveInfinity
        }
    }

    private static let asinSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        }
    }

    private static let acosSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .anyFinite
        }
    }

    private static let atanSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .finite(-Double.pi * 0.5, maxULP: 1)
        case .positiveInfinity: .finite(Double.pi * 0.5, maxULP: 1)
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeNormal, .positiveNormal: .anyFinite
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let absSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity: .positiveInfinity
        case .negativeZero, .positiveZero: .positiveZero

        case .negativeSubnormal, .positiveSubnormal, .negativeNormal, .positiveNormal:
            .exact(Swift.abs(cls.representative))

        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let cbrtSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .negativeInfinity
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveInfinity: .positiveInfinity
        case .negativeSubnormal, .positiveSubnormal, .negativeNormal, .positiveNormal: .anyFinite
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let signSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .negativeSubnormal: .exact(-1.0)
        case .negativeZero, .positiveZero, .quietNaN, .signalingNaN: .positiveZero
        case .positiveSubnormal, .positiveNormal, .positiveInfinity: .exact(1.0)
        }
    }

    private static let fractSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN, .negativeSubnormal:
            .exact(0x1.FFFF_FFFF_FFFF_Fp-1)

        case .negativeZero, .positiveZero:
            .positiveZero

        case .positiveSubnormal, .negativeNormal, .positiveNormal:
            .exact(
                SIMDExactReferenceOracles.ieeeMinimumNumber(
                    cls.representative - cls.representative.rounded(.down), 0x1.FFFF_FFFF_FFFF_Fp-1))
        }
    }

    private static let sinhSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .negativeInfinity
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveInfinity: .positiveInfinity
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let coshSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity: .positiveInfinity
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let tanhSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .exact(-1.0)
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveInfinity: .exact(1.0)
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let asinhSpec = sinhSpec

    private static let acoshSpec = UnaryIEEE754Spec(
        extraPoles: [(0.5, .nan), (1.0, .positiveZero)]
    ) { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .negativeSubnormal,
            .negativeZero, .positiveZero, .positiveSubnormal, .quietNaN, .signalingNaN:
            .nan

        case .positiveNormal:
            .anyFinite

        case .positiveInfinity:
            .positiveInfinity
        }
    }

    private static let atanhSpec = UnaryIEEE754Spec(
        extraPoles: [(-1.0, .negativeInfinity), (1.0, .positiveInfinity)]
    ) { cls in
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
    }

    private static let erfSpec = tanhSpec

    private static let erfcSpec = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .exact(2.0)
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
        case .positiveInfinity: .positiveZero
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let tgammaSpec = UnaryIEEE754Spec(
        extraPoles: [(-1.0, .nan), (-2.0, .nan)]
    ) { cls in
        switch cls {
        case .negativeInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .negativeZero: .negativeInfinity
        case .positiveZero, .positiveSubnormal, .positiveInfinity: .positiveInfinity
        }
    }

    private static let lgammaSpec = UnaryIEEE754Spec(
        extraPoles: [(-1.0, .positiveInfinity), (-2.0, .positiveInfinity)]
    ) { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .negativeZero, .positiveZero: .positiveInfinity
        case .negativeNormal, .negativeSubnormal, .positiveSubnormal, .positiveNormal: .anyFinite
        case .quietNaN, .signalingNaN: .nan
        }
    }
}

// MARK: - Compile-Time Exhaustive Binary IEEE-754 Specs (Zero default: Branches)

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

    var ieee754Spec: BinaryIEEE754Spec {
        switch self {
        case .pow: BinaryIEEE754Spec(classMatrixCases: Self.powClassMatrix())
        case .atan2: BinaryIEEE754Spec(classMatrixCases: Self.atan2ClassMatrix())
        case .hypot: BinaryIEEE754Spec(classMatrixCases: Self.hypotClassMatrix())
        case .min: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMinimumNumber($0, $1) }
        case .max: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMaximumNumber($0, $1) }
        case .minimum: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMinimum($0, $1) }
        case .maximum: BinaryIEEE754Spec { SIMDExactReferenceOracles.ieeeMaximum($0, $1) }
        case .step: BinaryIEEE754Spec { x, edge in x < edge ? 0.0 : 1.0 }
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

// MARK: - Compile-Time Exhaustive Ternary & Dual-Unary IEEE-754 Specs (Zero default: Branches)

extension SIMDTernaryOperation {
    var ieee754Spec: TernaryIEEE754Spec {
        switch self {
        case .clamp:
            TernaryIEEE754Spec { x, lo, hi in
                SIMDExactReferenceOracles.ieeeMinimumNumber(
                    SIMDExactReferenceOracles.ieeeMaximumNumber(x, lo), hi)
            }

        case .clampPropagating:
            TernaryIEEE754Spec { x, lo, hi in
                SIMDExactReferenceOracles.ieeeMinimum(
                    SIMDExactReferenceOracles.ieeeMaximum(x, lo), hi)
            }

        case .mix:
            TernaryIEEE754Spec { a, b, t in a.addingProduct(t, b - a) }

        case .smoothstep:
            TernaryIEEE754Spec { x, e0, e1 in
                let raw = (x - e0) / (e1 - e0)
                let u = SIMDExactReferenceOracles.ieeeMinimumNumber(
                    SIMDExactReferenceOracles.ieeeMaximumNumber(raw, 0.0), 1.0)
                return u * u * 3.0.addingProduct(-2.0, u)
            }
        }
    }
}

extension SIMDDualUnaryOperation {
    var ieee754Spec: DualUnaryIEEE754Spec {
        switch self {
        case .sincos:
            DualUnaryIEEE754Spec { cls in
                DualExpectedResult(
                    first: SIMDUnaryOperation.sin.ieee754Spec.classExpectation(cls),
                    second: SIMDUnaryOperation.cos.ieee754Spec.classExpectation(cls)
                )
            }

        case .sincospi:
            DualUnaryIEEE754Spec { cls in
                DualExpectedResult(
                    first: SIMDUnaryOperation.sinpi.ieee754Spec.classExpectation(cls),
                    second: SIMDUnaryOperation.cospi.ieee754Spec.classExpectation(cls)
                )
            }
        }
    }
}

// MARK: - Width-Generic Batch Evaluation Adapters

extension SIMDUnaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [Double]) -> [Double] {
        switch width {
        case .scalar: return [evaluate(inputs[0])]

        case .vector(.lanes2):
            let r = evaluate(SIMD2(inputs[0], inputs[1]))
            return [r[0], r[1]]

        case .vector(.lanes4):
            let r = evaluate(SIMD4(inputs[0], inputs[1], inputs[2], inputs[3]))
            return [r[0], r[1], r[2], r[3]]

        case .vector(.lanes8):
            let r = evaluate(SIMD8((0..<8).map { inputs[$0] }))
            return (0..<8).map { r[$0] }
        }
    }
}

extension SIMDBinaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [BinaryInput]) -> [Double] {
        switch width {
        case .scalar: return [evaluate(inputs[0].a, inputs[0].b)]

        case .vector(.lanes2):
            let r = evaluate(SIMD2(inputs[0].a, inputs[1].a), SIMD2(inputs[0].b, inputs[1].b))
            return [r[0], r[1]]

        case .vector(.lanes4):
            let r = evaluate(
                SIMD4(inputs[0].a, inputs[1].a, inputs[2].a, inputs[3].a),
                SIMD4(inputs[0].b, inputs[1].b, inputs[2].b, inputs[3].b))
            return [r[0], r[1], r[2], r[3]]

        case .vector(.lanes8):
            let r = evaluate(SIMD8((0..<8).map { inputs[$0].a }), SIMD8((0..<8).map { inputs[$0].b }))
            return (0..<8).map { r[$0] }
        }
    }
}

extension SIMDTernaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [TernaryInput]) -> [Double] {
        switch width {
        case .scalar: return [evaluate(inputs[0].x, inputs[0].lower, inputs[0].upper)]

        case .vector(.lanes2):
            let r = evaluate(
                SIMD2(inputs[0].x, inputs[1].x),
                SIMD2(inputs[0].lower, inputs[1].lower),
                SIMD2(inputs[0].upper, inputs[1].upper))
            return [r[0], r[1]]

        case .vector(.lanes4):
            let r = evaluate(
                SIMD4((0..<4).map { inputs[$0].x }),
                SIMD4((0..<4).map { inputs[$0].lower }),
                SIMD4((0..<4).map { inputs[$0].upper }))
            return [r[0], r[1], r[2], r[3]]

        case .vector(.lanes8):
            let r = evaluate(
                SIMD8((0..<8).map { inputs[$0].x }),
                SIMD8((0..<8).map { inputs[$0].lower }),
                SIMD8((0..<8).map { inputs[$0].upper }))
            return (0..<8).map { r[$0] }
        }
    }
}

extension SIMDDualUnaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [Double]) -> [DualOutput] {
        switch width {
        case .scalar:
            let r = evaluate(inputs[0])
            return [DualOutput(first: r.first, second: r.second)]

        case .vector(.lanes2):
            let r = evaluate(SIMD2(inputs[0], inputs[1]))
            return [
                DualOutput(first: r.first[0], second: r.second[0]),
                DualOutput(first: r.first[1], second: r.second[1])
            ]

        case .vector(.lanes4):
            let r = evaluate(SIMD4(inputs[0], inputs[1], inputs[2], inputs[3]))
            return (0..<4).map { DualOutput(first: r.first[$0], second: r.second[$0]) }

        case .vector(.lanes8):
            let r = evaluate(SIMD8((0..<8).map { inputs[$0] }))
            return (0..<8).map { DualOutput(first: r.first[$0], second: r.second[$0]) }
        }
    }
}
