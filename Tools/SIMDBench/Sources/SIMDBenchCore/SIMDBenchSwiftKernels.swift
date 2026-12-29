import SwiftSIMDMath

package protocol SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double>
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double>
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double>
}

package protocol SIMDBenchBinaryKernel {
    @inline(__always) static func apply(_ a: Double, _ b: Double) -> Double
    @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double>
    @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double>
    @inline(__always) static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double>
}

package protocol SIMDBenchTernaryKernel {
    @inline(__always) static func apply(_ a: Double, _ b: Double, _ c: Double) -> Double
    @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double>
    @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double>
    @inline(__always) static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double>
}

package protocol SIMDBenchDualUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> (first: Double, second: Double)
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>)
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>)
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
}

// MARK: - Unary SwiftSIMDMath Kernels

enum SwiftBenchExp: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.exp(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.exp(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.exp(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.exp(x) }
}

enum SwiftBenchExp2: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.exp2(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.exp2(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.exp2(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.exp2(x) }
}

enum SwiftBenchExp10: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.exp10(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.exp10(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.exp10(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.exp10(x) }
}

enum SwiftBenchExpm1: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.expm1(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.expm1(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.expm1(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.expm1(x) }
}

enum SwiftBenchLog: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.log(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.log(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.log(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.log(x) }
}

enum SwiftBenchLog2: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.log2(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.log2(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.log2(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.log2(x) }
}

enum SwiftBenchLog10: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.log10(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.log10(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.log10(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.log10(x) }
}

enum SwiftBenchLog1p: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.log1p(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.log1p(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.log1p(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.log1p(x) }
}

enum SwiftBenchSin: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.sin(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.sin(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.sin(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.sin(x) }
}

enum SwiftBenchCos: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.cos(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.cos(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.cos(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.cos(x) }
}

enum SwiftBenchTan: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.tan(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.tan(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.tan(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.tan(x) }
}

enum SwiftBenchAsin: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.asin(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.asin(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.asin(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.asin(x) }
}

enum SwiftBenchAcos: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.acos(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.acos(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.acos(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.acos(x) }
}

enum SwiftBenchAtan: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.atan(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.atan(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.atan(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.atan(x) }
}

enum SwiftBenchSinpi: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.sinpi(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.sinpi(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.sinpi(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.sinpi(x) }
}

enum SwiftBenchCospi: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.cospi(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.cospi(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.cospi(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.cospi(x) }
}

enum SwiftBenchTanpi: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.tanpi(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.tanpi(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.tanpi(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.tanpi(x) }
}

enum SwiftBenchAbs: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.abs(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.abs(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.abs(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.abs(x) }
}

enum SwiftBenchCbrt: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.cbrt(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.cbrt(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.cbrt(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.cbrt(x) }
}

enum SwiftBenchRsqrt: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.rsqrt(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.rsqrt(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.rsqrt(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.rsqrt(x) }
}

enum SwiftBenchSign: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.sign(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.sign(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.sign(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.sign(x) }
}

enum SwiftBenchFract: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.fract(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.fract(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.fract(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.fract(x) }
}

enum SwiftBenchSinh: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.sinh(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.sinh(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.sinh(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.sinh(x) }
}

enum SwiftBenchCosh: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.cosh(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.cosh(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.cosh(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.cosh(x) }
}

enum SwiftBenchTanh: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.tanh(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.tanh(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.tanh(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.tanh(x) }
}

enum SwiftBenchAsinh: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.asinh(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.asinh(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.asinh(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.asinh(x) }
}

enum SwiftBenchAcosh: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.acosh(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.acosh(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.acosh(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.acosh(x) }
}

enum SwiftBenchAtanh: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.atanh(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.atanh(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.atanh(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.atanh(x) }
}

enum SwiftBenchErf: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.erf(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.erf(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.erf(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.erf(x) }
}

enum SwiftBenchErfc: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.erfc(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.erfc(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.erfc(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.erfc(x) }
}

enum SwiftBenchErfinv: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.erfinv(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.erfinv(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.erfinv(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.erfinv(x) }
}

enum SwiftBenchTgamma: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.tgamma(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.tgamma(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.tgamma(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.tgamma(x) }
}

enum SwiftBenchLgamma: SIMDBenchUnaryKernel {
    @inline(__always) static func apply(_ x: Double) -> Double { SIMDMath.lgamma(x) }
    @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.lgamma(x) }
    @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.lgamma(x) }
    @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.lgamma(x) }
}

// MARK: - Dual-Unary SwiftSIMDMath Kernels

enum SwiftBenchSincos: SIMDBenchDualUnaryKernel {
    @inline(__always)
    static func apply(_ x: Double) -> (first: Double, second: Double) {
        let pair = SIMDMath.sincos(x)
        return (first: pair.sin, second: pair.cos)
    }

    @inline(__always)
    static func apply(_ x: SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>) {
        let pair = SIMDMath.sincos(x)
        return (first: pair.sin, second: pair.cos)
    }

    @inline(__always)
    static func apply(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>) {
        let pair = SIMDMath.sincos(x)
        return (first: pair.sin, second: pair.cos)
    }

    @inline(__always)
    static func apply(_ x: SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let pair = SIMDMath.sincos(x)
        return (first: pair.sin, second: pair.cos)
    }
}

enum SwiftBenchSincospi: SIMDBenchDualUnaryKernel {
    @inline(__always)
    static func apply(_ x: Double) -> (first: Double, second: Double) {
        let pair = SIMDMath.sincospi(x)
        return (first: pair.sin, second: pair.cos)
    }

    @inline(__always)
    static func apply(_ x: SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>) {
        let pair = SIMDMath.sincospi(x)
        return (first: pair.sin, second: pair.cos)
    }

    @inline(__always)
    static func apply(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>) {
        let pair = SIMDMath.sincospi(x)
        return (first: pair.sin, second: pair.cos)
    }

    @inline(__always)
    static func apply(_ x: SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let pair = SIMDMath.sincospi(x)
        return (first: pair.sin, second: pair.cos)
    }
}

// MARK: - Binary SwiftSIMDMath Kernels

enum SwiftBenchPow: SIMDBenchBinaryKernel {
    @inline(__always) static func apply(_ a: Double, _ b: Double) -> Double { SIMDMath.pow(a, b) }
    @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.pow(a, b) }
    @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.pow(a, b) }
    @inline(__always) static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.pow(a, b) }
}

enum SwiftBenchAtan2: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double) -> Double { SIMDMath.atan2(a, b) }
    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.atan2(a, b) }
    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.atan2(a, b) }
    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.atan2(a, b) }
}

enum SwiftBenchHypot: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double) -> Double { SIMDMath.hypot(a, b) }
    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.hypot(a, b) }
    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.hypot(a, b) }
    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.hypot(a, b) }
}

enum SwiftBenchMin: SIMDBenchBinaryKernel {
    @inline(__always) static func apply(_ a: Double, _ b: Double) -> Double { SIMDMath.min(a, b) }
    @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.min(a, b) }
    @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.min(a, b) }
    @inline(__always) static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.min(a, b) }
}

enum SwiftBenchMax: SIMDBenchBinaryKernel {
    @inline(__always) static func apply(_ a: Double, _ b: Double) -> Double { SIMDMath.max(a, b) }
    @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.max(a, b) }
    @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.max(a, b) }
    @inline(__always) static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.max(a, b) }
}

enum SwiftBenchStep: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double) -> Double { SIMDMath.step(a, edge: b) }
    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { SIMDMath.step(a, edge: b) }
    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { SIMDMath.step(a, edge: b) }
    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { SIMDMath.step(a, edge: b) }
}

// MARK: - Ternary SwiftSIMDMath Kernels

enum SwiftBenchClamp: SIMDBenchTernaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double, _ c: Double) -> Double { SIMDMath.clamp(a, min: b, max: c) }
    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.clamp(a, min: b, max: c)
    }

    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.clamp(a, min: b, max: c)
    }

    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.clamp(a, min: b, max: c)
    }
}

enum SwiftBenchMix: SIMDBenchTernaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double, _ c: Double) -> Double { SIMDMath.mix(a, b, t: c) }
    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.mix(a, b, t: c)
    }

    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.mix(a, b, t: c)
    }

    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.mix(a, b, t: c)
    }
}

enum SwiftBenchSmoothstep: SIMDBenchTernaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double, _ c: Double) -> Double { SIMDMath.smoothstep(a, edge0: b, edge1: c) }
    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.smoothstep(a, edge0: b, edge1: c)
    }

    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.smoothstep(a, edge0: b, edge1: c)
    }

    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.smoothstep(a, edge0: b, edge1: c)
    }
}

enum SwiftBenchErfcinv: SIMDBenchUnaryKernel {
    @inline(__always)
    static func apply(_ x: Double) -> Double {
        SIMDMath.erfcinv(x)
    }

    @inline(__always)
    static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.erfcinv(x)
    }

    @inline(__always)
    static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.erfcinv(x)
    }

    @inline(__always)
    static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.erfcinv(x)
    }
}

enum SwiftBenchLbeta: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ a: Double, _ b: Double) -> Double {
        SIMDMath.lbeta(a, b)
    }

    @inline(__always)
    static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.lbeta(a, b)
    }

    @inline(__always)
    static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.lbeta(a, b)
    }

    @inline(__always)
    static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.lbeta(a, b)
    }
}

enum SwiftBenchRegularizedLowerGamma: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ x: Double, _ shape: Double) -> Double {
        SIMDMath.regularizedLowerGamma(x, shape: shape)
    }

    @inline(__always)
    static func apply(_ x: SIMD2<Double>, _ shape: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.regularizedLowerGamma(x, shape: shape)
    }

    @inline(__always)
    static func apply(_ x: SIMD4<Double>, _ shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.regularizedLowerGamma(x, shape: shape)
    }

    @inline(__always)
    static func apply(_ x: SIMD8<Double>, _ shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.regularizedLowerGamma(x, shape: shape)
    }
}

enum SwiftBenchRegularizedUpperGamma: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ x: Double, _ shape: Double) -> Double {
        SIMDMath.regularizedUpperGamma(x, shape: shape)
    }

    @inline(__always)
    static func apply(_ x: SIMD2<Double>, _ shape: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.regularizedUpperGamma(x, shape: shape)
    }

    @inline(__always)
    static func apply(_ x: SIMD4<Double>, _ shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.regularizedUpperGamma(x, shape: shape)
    }

    @inline(__always)
    static func apply(_ x: SIMD8<Double>, _ shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.regularizedUpperGamma(x, shape: shape)
    }
}

enum SwiftBenchRegularizedLowerGammaInv: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ p: Double, _ shape: Double) -> Double {
        SIMDMath.regularizedLowerGammaInv(p, shape: shape)
    }

    @inline(__always)
    static func apply(_ p: SIMD2<Double>, _ shape: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.regularizedLowerGammaInv(p, shape: shape)
    }

    @inline(__always)
    static func apply(_ p: SIMD4<Double>, _ shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.regularizedLowerGammaInv(p, shape: shape)
    }

    @inline(__always)
    static func apply(_ p: SIMD8<Double>, _ shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.regularizedLowerGammaInv(p, shape: shape)
    }
}

enum SwiftBenchRegularizedUpperGammaInv: SIMDBenchBinaryKernel {
    @inline(__always)
    static func apply(_ q: Double, _ shape: Double) -> Double {
        SIMDMath.regularizedUpperGammaInv(q, shape: shape)
    }

    @inline(__always)
    static func apply(_ q: SIMD2<Double>, _ shape: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.regularizedUpperGammaInv(q, shape: shape)
    }

    @inline(__always)
    static func apply(_ q: SIMD4<Double>, _ shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.regularizedUpperGammaInv(q, shape: shape)
    }

    @inline(__always)
    static func apply(_ q: SIMD8<Double>, _ shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.regularizedUpperGammaInv(q, shape: shape)
    }
}

enum SwiftBenchRegularizedIncompleteBeta: SIMDBenchTernaryKernel {
    @inline(__always)
    static func apply(_ x: Double, _ a: Double, _ b: Double) -> Double {
        SIMDMath.regularizedIncompleteBeta(x, a: a, b: b)
    }

    @inline(__always)
    static func apply(_ x: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.regularizedIncompleteBeta(x, a: a, b: b)
    }

    @inline(__always)
    static func apply(_ x: SIMD4<Double>, _ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.regularizedIncompleteBeta(x, a: a, b: b)
    }

    @inline(__always)
    static func apply(_ x: SIMD8<Double>, _ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.regularizedIncompleteBeta(x, a: a, b: b)
    }
}

enum SwiftBenchRegularizedIncompleteBetaInv: SIMDBenchTernaryKernel {
    @inline(__always)
    static func apply(_ p: Double, _ a: Double, _ b: Double) -> Double {
        SIMDMath.regularizedIncompleteBetaInv(p, a: a, b: b)
    }

    @inline(__always)
    static func apply(_ p: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.regularizedIncompleteBetaInv(p, a: a, b: b)
    }

    @inline(__always)
    static func apply(_ p: SIMD4<Double>, _ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMDMath.regularizedIncompleteBetaInv(p, a: a, b: b)
    }

    @inline(__always)
    static func apply(_ p: SIMD8<Double>, _ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMDMath.regularizedIncompleteBetaInv(p, a: a, b: b)
    }
}
