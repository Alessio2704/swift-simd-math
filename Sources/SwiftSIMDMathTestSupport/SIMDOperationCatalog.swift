import SwiftSIMDMath
public import _SIMDTesting

// MARK: - Single-Source-of-Truth Top-Level SIMD Operation Category Catalog

/// Exhaustive catalog of every operation category exported by `SIMDMath`.
///
/// Adding a new category (for example, `quaternary`) triggers compile-time exhaustive `switch`
/// errors across `SwiftSIMDMathTestSupport`, `SwiftSIMDMathTests` (API coverage, Layers 1–5,
/// and benchmarks), and `Tools/SIMDAudit` (audit executor and golden corpus emitter).
public enum SIMDOperationCategory: String, CaseIterable, Sendable {
    case unary
    case binary
    case ternary
    case dualUnary

    /// Number of cataloged operations in this category.
    public var operationCount: Int {
        switch self {
        case .unary: SIMDUnaryOperation.allCases.count
        case .binary: SIMDBinaryOperation.allCases.count
        case .ternary: SIMDTernaryOperation.allCases.count
        case .dualUnary: SIMDDualUnaryOperation.allCases.count
        }
    }

    /// Ordered raw names of every cataloged operation in this category.
    public var operationNames: [String] {
        switch self {
        case .unary: SIMDUnaryOperation.allCases.map(\.rawValue)
        case .binary: SIMDBinaryOperation.allCases.map(\.rawValue)
        case .ternary: SIMDTernaryOperation.allCases.map(\.rawValue)
        case .dualUnary: SIMDDualUnaryOperation.allCases.map(\.rawValue)
        }
    }

    /// Total number of cataloged operations across every category.
    public static var totalOperationCount: Int {
        Self.allCases.reduce(0) { $0 + $1.operationCount }
    }
}

/// Exhaustive catalog of every public operation exported by `SIMDMath`,
/// composing all four arity catalogs into a single compile-time exhaustive enum.
public enum SIMDOperation: CaseIterable, Hashable, Sendable, CustomStringConvertible {
    case unary(SIMDUnaryOperation)
    case binary(SIMDBinaryOperation)
    case ternary(SIMDTernaryOperation)
    case dualUnary(SIMDDualUnaryOperation)

    public static let allCases: [Self] = SIMDOperationCategory.allCases.flatMap { category in
        switch category {
        case .unary: SIMDUnaryOperation.allCases.map(Self.unary)
        case .binary: SIMDBinaryOperation.allCases.map(Self.binary)
        case .ternary: SIMDTernaryOperation.allCases.map(Self.ternary)
        case .dualUnary: SIMDDualUnaryOperation.allCases.map(Self.dualUnary)
        }
    }

    public var rawValue: String {
        switch self {
        case .unary(let op): op.rawValue
        case .binary(let op): op.rawValue
        case .ternary(let op): op.rawValue
        case .dualUnary(let op): op.rawValue
        }
    }

    public var description: String { rawValue }

    public var specMetadata: any SIMDOperationSpecMetadata {
        switch self {
        case .unary(let op): op.spec
        case .binary(let op): op.spec
        case .ternary(let op): op.spec
        case .dualUnary(let op): op.spec
        }
    }

    public var hardwareComplexity: SIMDHardwareComplexity {
        specMetadata.hardwareComplexity
    }

    public var isHardwareTrivial: Bool {
        specMetadata.isHardwareTrivial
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

public struct DualOutput: Sendable {
    public let first: Double
    public let second: Double

    public init(first: Double, second: Double) {
        self.first = first
        self.second = second
    }
}

// MARK: - Single-Source-of-Truth Compile-Time Exhaustive SIMD Unary Operation Catalog

/// Exhaustive catalog of every unary operation exported by `SIMDMath`.
/// Adding a case forces compile-time updates across grounding, adversarial, golden-vector,
/// benchmark, and accuracy certification suites (zero `default:` branches anywhere).
public enum SIMDUnaryOperation: String, CaseIterable, Sendable {
    case exp
    case exp2
    case exp10
    case expm1
    case log
    case log2
    case log10
    case log1p
    case sin
    case cos
    case tan
    case asin
    case acos
    case atan
    case sinpi
    case cospi
    case tanpi
    case abs
    case cbrt
    case rsqrt
    case sign
    case fract
    case sinh
    case cosh
    case tanh
    case asinh
    case acosh
    case atanh
    case erf
    case erfc
    case erfinv
    case erfcinv
    case tgamma
    case lgamma

    @inline(__always)
    public func evaluate(_ x: SIMD2<Double>) -> SIMD2<Double> {
        switch self {
        case .exp: SIMDMath.exp(x)
        case .exp2: SIMDMath.exp2(x)
        case .exp10: SIMDMath.exp10(x)
        case .expm1: SIMDMath.expm1(x)
        case .log: SIMDMath.log(x)
        case .log2: SIMDMath.log2(x)
        case .log10: SIMDMath.log10(x)
        case .log1p: SIMDMath.log1p(x)
        case .sin: SIMDMath.sin(x)
        case .cos: SIMDMath.cos(x)
        case .tan: SIMDMath.tan(x)
        case .asin: SIMDMath.asin(x)
        case .acos: SIMDMath.acos(x)
        case .atan: SIMDMath.atan(x)
        case .sinpi: SIMDMath.sinpi(x)
        case .cospi: SIMDMath.cospi(x)
        case .tanpi: SIMDMath.tanpi(x)
        case .abs: SIMDMath.abs(x)
        case .cbrt: SIMDMath.cbrt(x)
        case .rsqrt: SIMDMath.rsqrt(x)
        case .sign: SIMDMath.sign(x)
        case .fract: SIMDMath.fract(x)
        case .sinh: SIMDMath.sinh(x)
        case .cosh: SIMDMath.cosh(x)
        case .tanh: SIMDMath.tanh(x)
        case .asinh: SIMDMath.asinh(x)
        case .acosh: SIMDMath.acosh(x)
        case .atanh: SIMDMath.atanh(x)
        case .erf: SIMDMath.erf(x)
        case .erfc: SIMDMath.erfc(x)
        case .erfinv: SIMDMath.erfinv(x)
        case .erfcinv: SIMDMath.erfcinv(x)
        case .tgamma: SIMDMath.tgamma(x)
        case .lgamma: SIMDMath.lgamma(x)
        }
    }

    @inline(__always)
    public func evaluate(_ x: SIMD4<Double>) -> SIMD4<Double> {
        switch self {
        case .exp: SIMDMath.exp(x)
        case .exp2: SIMDMath.exp2(x)
        case .exp10: SIMDMath.exp10(x)
        case .expm1: SIMDMath.expm1(x)
        case .log: SIMDMath.log(x)
        case .log2: SIMDMath.log2(x)
        case .log10: SIMDMath.log10(x)
        case .log1p: SIMDMath.log1p(x)
        case .sin: SIMDMath.sin(x)
        case .cos: SIMDMath.cos(x)
        case .tan: SIMDMath.tan(x)
        case .asin: SIMDMath.asin(x)
        case .acos: SIMDMath.acos(x)
        case .atan: SIMDMath.atan(x)
        case .sinpi: SIMDMath.sinpi(x)
        case .cospi: SIMDMath.cospi(x)
        case .tanpi: SIMDMath.tanpi(x)
        case .abs: SIMDMath.abs(x)
        case .cbrt: SIMDMath.cbrt(x)
        case .rsqrt: SIMDMath.rsqrt(x)
        case .sign: SIMDMath.sign(x)
        case .fract: SIMDMath.fract(x)
        case .sinh: SIMDMath.sinh(x)
        case .cosh: SIMDMath.cosh(x)
        case .tanh: SIMDMath.tanh(x)
        case .asinh: SIMDMath.asinh(x)
        case .acosh: SIMDMath.acosh(x)
        case .atanh: SIMDMath.atanh(x)
        case .erf: SIMDMath.erf(x)
        case .erfc: SIMDMath.erfc(x)
        case .erfinv: SIMDMath.erfinv(x)
        case .erfcinv: SIMDMath.erfcinv(x)
        case .tgamma: SIMDMath.tgamma(x)
        case .lgamma: SIMDMath.lgamma(x)
        }
    }

    @inline(__always)
    public func evaluate(_ x: SIMD8<Double>) -> SIMD8<Double> {
        switch self {
        case .exp: SIMDMath.exp(x)
        case .exp2: SIMDMath.exp2(x)
        case .exp10: SIMDMath.exp10(x)
        case .expm1: SIMDMath.expm1(x)
        case .log: SIMDMath.log(x)
        case .log2: SIMDMath.log2(x)
        case .log10: SIMDMath.log10(x)
        case .log1p: SIMDMath.log1p(x)
        case .sin: SIMDMath.sin(x)
        case .cos: SIMDMath.cos(x)
        case .tan: SIMDMath.tan(x)
        case .asin: SIMDMath.asin(x)
        case .acos: SIMDMath.acos(x)
        case .atan: SIMDMath.atan(x)
        case .sinpi: SIMDMath.sinpi(x)
        case .cospi: SIMDMath.cospi(x)
        case .tanpi: SIMDMath.tanpi(x)
        case .abs: SIMDMath.abs(x)
        case .cbrt: SIMDMath.cbrt(x)
        case .rsqrt: SIMDMath.rsqrt(x)
        case .sign: SIMDMath.sign(x)
        case .fract: SIMDMath.fract(x)
        case .sinh: SIMDMath.sinh(x)
        case .cosh: SIMDMath.cosh(x)
        case .tanh: SIMDMath.tanh(x)
        case .asinh: SIMDMath.asinh(x)
        case .acosh: SIMDMath.acosh(x)
        case .atanh: SIMDMath.atanh(x)
        case .erf: SIMDMath.erf(x)
        case .erfc: SIMDMath.erfc(x)
        case .erfinv: SIMDMath.erfinv(x)
        case .erfcinv: SIMDMath.erfcinv(x)
        case .tgamma: SIMDMath.tgamma(x)
        case .lgamma: SIMDMath.lgamma(x)
        }
    }
}

// MARK: - Single-Source-of-Truth Compile-Time Exhaustive Multi-Arity SIMD Operation Catalogs

/// Exhaustive catalog of every binary operation exported by `SIMDMath`.
public enum SIMDBinaryOperation: String, CaseIterable, Sendable {
    case pow
    case atan2
    case hypot
    case min
    case max
    case step
    case lbeta
    case regularizedLowerGamma
    case regularizedUpperGamma
    case regularizedLowerGammaInv
    case regularizedUpperGammaInv

    @inline(__always)
    public func evaluate(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        switch self {
        case .pow: SIMDMath.pow(a, b)
        case .atan2: SIMDMath.atan2(a, b)
        case .hypot: SIMDMath.hypot(a, b)
        case .min: SIMDMath.min(a, b)
        case .max: SIMDMath.max(a, b)
        case .step: SIMDMath.step(a, edge: b)
        case .lbeta: SIMDMath.lbeta(a, b)
        case .regularizedLowerGamma: SIMDMath.regularizedLowerGamma(a, shape: b)
        case .regularizedUpperGamma: SIMDMath.regularizedUpperGamma(a, shape: b)
        case .regularizedLowerGammaInv: SIMDMath.regularizedLowerGammaInv(a, shape: b)
        case .regularizedUpperGammaInv: SIMDMath.regularizedUpperGammaInv(a, shape: b)
        }
    }

    @inline(__always)
    public func evaluate(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        switch self {
        case .pow: SIMDMath.pow(a, b)
        case .atan2: SIMDMath.atan2(a, b)
        case .hypot: SIMDMath.hypot(a, b)
        case .min: SIMDMath.min(a, b)
        case .max: SIMDMath.max(a, b)
        case .step: SIMDMath.step(a, edge: b)
        case .lbeta: SIMDMath.lbeta(a, b)
        case .regularizedLowerGamma: SIMDMath.regularizedLowerGamma(a, shape: b)
        case .regularizedUpperGamma: SIMDMath.regularizedUpperGamma(a, shape: b)
        case .regularizedLowerGammaInv: SIMDMath.regularizedLowerGammaInv(a, shape: b)
        case .regularizedUpperGammaInv: SIMDMath.regularizedUpperGammaInv(a, shape: b)
        }
    }

    @inline(__always)
    public func evaluate(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        switch self {
        case .pow: SIMDMath.pow(a, b)
        case .atan2: SIMDMath.atan2(a, b)
        case .hypot: SIMDMath.hypot(a, b)
        case .min: SIMDMath.min(a, b)
        case .max: SIMDMath.max(a, b)
        case .step: SIMDMath.step(a, edge: b)
        case .lbeta: SIMDMath.lbeta(a, b)
        case .regularizedLowerGamma: SIMDMath.regularizedLowerGamma(a, shape: b)
        case .regularizedUpperGamma: SIMDMath.regularizedUpperGamma(a, shape: b)
        case .regularizedLowerGammaInv: SIMDMath.regularizedLowerGammaInv(a, shape: b)
        case .regularizedUpperGammaInv: SIMDMath.regularizedUpperGammaInv(a, shape: b)
        }
    }
}

/// Exhaustive catalog of every ternary operation exported by `SIMDMath`.
public enum SIMDTernaryOperation: String, CaseIterable, Sendable {
    case clamp
    case mix
    case smoothstep
    case regularizedIncompleteBeta
    case regularizedIncompleteBetaInv

    @inline(__always)
    public func evaluate(_ x: SIMD2<Double>, _ lo: SIMD2<Double>, _ hi: SIMD2<Double>) -> SIMD2<Double> {
        switch self {
        case .clamp: SIMDMath.clamp(x, min: lo, max: hi)
        case .mix: SIMDMath.mix(x, lo, t: hi)
        case .smoothstep: SIMDMath.smoothstep(x, edge0: lo, edge1: hi)
        case .regularizedIncompleteBeta: SIMDMath.regularizedIncompleteBeta(x, a: lo, b: hi)
        case .regularizedIncompleteBetaInv: SIMDMath.regularizedIncompleteBetaInv(x, a: lo, b: hi)
        }
    }

    @inline(__always)
    public func evaluate(_ x: SIMD4<Double>, _ lo: SIMD4<Double>, _ hi: SIMD4<Double>) -> SIMD4<Double> {
        switch self {
        case .clamp: SIMDMath.clamp(x, min: lo, max: hi)
        case .mix: SIMDMath.mix(x, lo, t: hi)
        case .smoothstep: SIMDMath.smoothstep(x, edge0: lo, edge1: hi)
        case .regularizedIncompleteBeta: SIMDMath.regularizedIncompleteBeta(x, a: lo, b: hi)
        case .regularizedIncompleteBetaInv: SIMDMath.regularizedIncompleteBetaInv(x, a: lo, b: hi)
        }
    }

    @inline(__always)
    public func evaluate(_ x: SIMD8<Double>, _ lo: SIMD8<Double>, _ hi: SIMD8<Double>) -> SIMD8<Double> {
        switch self {
        case .clamp: SIMDMath.clamp(x, min: lo, max: hi)
        case .mix: SIMDMath.mix(x, lo, t: hi)
        case .smoothstep: SIMDMath.smoothstep(x, edge0: lo, edge1: hi)
        case .regularizedIncompleteBeta: SIMDMath.regularizedIncompleteBeta(x, a: lo, b: hi)
        case .regularizedIncompleteBetaInv: SIMDMath.regularizedIncompleteBetaInv(x, a: lo, b: hi)
        }
    }
}

/// Exhaustive catalog of every dual-output unary operation exported by `SIMDMath`.
public enum SIMDDualUnaryOperation: String, CaseIterable, Sendable {
    case sincos
    case sincospi

    @inline(__always)
    public func evaluate(_ x: SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>) {
        switch self {
        case .sincos:
            let pair = SIMDMath.sincos(x)
            return (first: pair.sin, second: pair.cos)

        case .sincospi:
            let pair = SIMDMath.sincospi(x)
            return (first: pair.sin, second: pair.cos)
        }
    }

    @inline(__always)
    public func evaluate(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>) {
        switch self {
        case .sincos:
            let pair = SIMDMath.sincos(x)
            return (first: pair.sin, second: pair.cos)

        case .sincospi:
            let pair = SIMDMath.sincospi(x)
            return (first: pair.sin, second: pair.cos)
        }
    }

    @inline(__always)
    public func evaluate(_ x: SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        switch self {
        case .sincos:
            let pair = SIMDMath.sincos(x)
            return (first: pair.sin, second: pair.cos)

        case .sincospi:
            let pair = SIMDMath.sincospi(x)
            return (first: pair.sin, second: pair.cos)
        }
    }
}

// MARK: - Scalar Double Evaluators

extension SIMDUnaryOperation {
    @inline(__always)
    public func evaluate(_ x: Double) -> Double {
        switch self {
        case .exp: SIMDMath.exp(x)
        case .exp2: SIMDMath.exp2(x)
        case .exp10: SIMDMath.exp10(x)
        case .expm1: SIMDMath.expm1(x)
        case .log: SIMDMath.log(x)
        case .log2: SIMDMath.log2(x)
        case .log10: SIMDMath.log10(x)
        case .log1p: SIMDMath.log1p(x)
        case .sin: SIMDMath.sin(x)
        case .cos: SIMDMath.cos(x)
        case .tan: SIMDMath.tan(x)
        case .asin: SIMDMath.asin(x)
        case .acos: SIMDMath.acos(x)
        case .atan: SIMDMath.atan(x)
        case .sinpi: SIMDMath.sinpi(x)
        case .cospi: SIMDMath.cospi(x)
        case .tanpi: SIMDMath.tanpi(x)
        case .abs: SIMDMath.abs(x)
        case .cbrt: SIMDMath.cbrt(x)
        case .rsqrt: SIMDMath.rsqrt(x)
        case .sign: SIMDMath.sign(x)
        case .fract: SIMDMath.fract(x)
        case .sinh: SIMDMath.sinh(x)
        case .cosh: SIMDMath.cosh(x)
        case .tanh: SIMDMath.tanh(x)
        case .asinh: SIMDMath.asinh(x)
        case .acosh: SIMDMath.acosh(x)
        case .atanh: SIMDMath.atanh(x)
        case .erf: SIMDMath.erf(x)
        case .erfc: SIMDMath.erfc(x)
        case .erfinv: SIMDMath.erfinv(x)
        case .erfcinv: SIMDMath.erfcinv(x)
        case .tgamma: SIMDMath.tgamma(x)
        case .lgamma: SIMDMath.lgamma(x)
        }
    }
}

extension SIMDBinaryOperation {
    @inline(__always)
    public func evaluate(_ a: Double, _ b: Double) -> Double {
        switch self {
        case .pow: SIMDMath.pow(a, b)
        case .atan2: SIMDMath.atan2(a, b)
        case .hypot: SIMDMath.hypot(a, b)
        case .min: SIMDMath.min(a, b)
        case .max: SIMDMath.max(a, b)
        case .step: SIMDMath.step(a, edge: b)
        case .lbeta: SIMDMath.lbeta(a, b)
        case .regularizedLowerGamma: SIMDMath.regularizedLowerGamma(a, shape: b)
        case .regularizedUpperGamma: SIMDMath.regularizedUpperGamma(a, shape: b)
        case .regularizedLowerGammaInv: SIMDMath.regularizedLowerGammaInv(a, shape: b)
        case .regularizedUpperGammaInv: SIMDMath.regularizedUpperGammaInv(a, shape: b)
        }
    }
}

extension SIMDTernaryOperation {
    @inline(__always)
    public func evaluate(_ x: Double, _ lo: Double, _ hi: Double) -> Double {
        switch self {
        case .clamp: SIMDMath.clamp(x, min: lo, max: hi)
        case .mix: SIMDMath.mix(x, lo, t: hi)
        case .smoothstep: SIMDMath.smoothstep(x, edge0: lo, edge1: hi)
        case .regularizedIncompleteBeta: SIMDMath.regularizedIncompleteBeta(x, a: lo, b: hi)
        case .regularizedIncompleteBetaInv: SIMDMath.regularizedIncompleteBetaInv(x, a: lo, b: hi)
        }
    }
}

extension SIMDDualUnaryOperation {
    @inline(__always)
    public func evaluate(_ x: Double) -> (first: Double, second: Double) {
        switch self {
        case .sincos:
            let pair = SIMDMath.sincos(x)
            return (first: pair.sin, second: pair.cos)

        case .sincospi:
            let pair = SIMDMath.sincospi(x)
            return (first: pair.sin, second: pair.cos)
        }
    }
}

// MARK: - Width-Generic Batch Evaluation Adapters

extension SIMDUnaryOperation {
    public func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [Double]) -> [Double] {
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
    public func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [BinaryInput]) -> [Double] {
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
    public func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [TernaryInput]) -> [Double] {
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
    public func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [Double]) -> [DualOutput] {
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
