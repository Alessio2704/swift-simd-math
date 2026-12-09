// MARK: - SIMD Exponential Math: exp, exp2, exp10, expm1 (<= 1-2 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    // MARK: - Public Exponential API

    /// Evaluates IEEE-754 `exp(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4086_2000_0000_0000)) {
            return expCold(x)
        }
        return expFast(x)
    }

    /// Evaluates IEEE-754 `exp(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4086_2000_0000_0000)) {
            return expCold(x)
        }
        return expFast(x)
    }

    /// Evaluates IEEE-754 `exp(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: exp(x.lowHalf), highHalf: exp(x.highHalf))
    }

    // MARK: - Core Degree-11 Minimax Polynomial & Fast Kernels

    @inlinable
    @inline(__always)
    static func expPoly(_ r: SIMD2<Double>) -> SIMD2<Double> {
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = SIMD2<Double>(repeating: 0.5)
            .addingProduct(r, SIMD2<Double>(repeating: 1.66666666666619584e-01))
        let p23 = SIMD2<Double>(repeating: 4.16666666666199725e-02)
            .addingProduct(r, SIMD2<Double>(repeating: 8.33333333652807630e-03))
        let p45 = SIMD2<Double>(repeating: 1.38888889205114434e-03)
            .addingProduct(r, SIMD2<Double>(repeating: 1.98412626727496882e-04))
        let p67 = SIMD2<Double>(repeating: 2.48015163475950065e-05)
            .addingProduct(r, SIMD2<Double>(repeating: 2.75638576672777052e-06))
        let p89 = SIMD2<Double>(repeating: 2.76222258049990938e-07)
            .addingProduct(r, SIMD2<Double>(repeating: 2.29762871188039997e-08))
        let q0 = p01.addingProduct(r2, p23)
        let q1 = p45.addingProduct(r2, p67).addingProduct(r4, p89)
        return (SIMD2<Double>(repeating: 1.0) + r).addingProduct(r2, q0.addingProduct(r4, q1))
    }

    @inlinable
    @inline(__always)
    static func expPoly(_ r: SIMD4<Double>) -> SIMD4<Double> {
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = SIMD4<Double>(repeating: 0.5)
            .addingProduct(r, SIMD4<Double>(repeating: 1.66666666666619584e-01))
        let p23 = SIMD4<Double>(repeating: 4.16666666666199725e-02)
            .addingProduct(r, SIMD4<Double>(repeating: 8.33333333652807630e-03))
        let p45 = SIMD4<Double>(repeating: 1.38888889205114434e-03)
            .addingProduct(r, SIMD4<Double>(repeating: 1.98412626727496882e-04))
        let p67 = SIMD4<Double>(repeating: 2.48015163475950065e-05)
            .addingProduct(r, SIMD4<Double>(repeating: 2.75638576672777052e-06))
        let p89 = SIMD4<Double>(repeating: 2.76222258049990938e-07)
            .addingProduct(r, SIMD4<Double>(repeating: 2.29762871188039997e-08))
        let q0 = p01.addingProduct(r2, p23)
        let q1 = p45.addingProduct(r2, p67).addingProduct(r4, p89)
        return (SIMD4<Double>(repeating: 1.0) + r).addingProduct(r2, q0.addingProduct(r4, q1))
    }

    @inlinable
    @inline(__always)
    static func expFast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let invLn2 = SIMD2<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD2<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD2<Double>(repeating: 2.31904681384629956e-17)

        let k = (x * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = x.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let expR = expPoly(r)

        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let bits = unsafeBitCast(k + magic, to: SIMD2<Int64>.self)
        let scale = unsafeBitCast((bits &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        return expR * scale
    }

    @inlinable
    @inline(__always)
    static func expFast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let invLn2 = SIMD4<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD4<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD4<Double>(repeating: 2.31904681384629956e-17)

        let k = (x * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = x.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let expR = expPoly(r)

        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let bits = unsafeBitCast(k + magic, to: SIMD4<Int64>.self)
        let scale = unsafeBitCast((bits &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        return expR * scale
    }

    /// Vectorized split-scale `exp(x)` exact across overflow, all 52 subnormal exponents,
    /// underflow to `+0.0`, `±Inf`, and quiet/signaling `NaN`.
    @usableFromInline
    @inline(never)
    static func expCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let isNaN = x .!= x
        let isOverflow = x .> SIMD2<Double>(repeating: 715.0)
        let isUnderflow = x .< SIMD2<Double>(repeating: -750.0)
        let safeX = x.replacing(with: 0.0, where: isNaN .| isOverflow .| isUnderflow)

        let invLn2 = SIMD2<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD2<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD2<Double>(repeating: 2.31904681384629956e-17)

        let k = (safeX * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = safeX.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let expR = expPoly(r)

        let k1 = (k * 0.5).rounded(.toNearestOrAwayFromZero)
        let k2 = k - k1
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let bits1 = unsafeBitCast(k1 + magic, to: SIMD2<Int64>.self)
        let bits2 = unsafeBitCast(k2 + magic, to: SIMD2<Int64>.self)
        let scale1 = unsafeBitCast((bits1 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((bits2 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)

        var result = (expR * scale1) * scale2
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }

    /// Vectorized split-scale `exp(x)` on `SIMD4<Double>`.
    @usableFromInline
    @inline(never)
    static func expCold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let isNaN = x .!= x
        let isOverflow = x .> SIMD4<Double>(repeating: 715.0)
        let isUnderflow = x .< SIMD4<Double>(repeating: -750.0)
        let safeX = x.replacing(with: 0.0, where: isNaN .| isOverflow .| isUnderflow)

        let invLn2 = SIMD4<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD4<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD4<Double>(repeating: 2.31904681384629956e-17)

        let k = (safeX * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = safeX.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let expR = expPoly(r)

        let k1 = (k * 0.5).rounded(.toNearestOrAwayFromZero)
        let k2 = k - k1
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let bits1 = unsafeBitCast(k1 + magic, to: SIMD4<Int64>.self)
        let bits2 = unsafeBitCast(k2 + magic, to: SIMD4<Int64>.self)
        let scale1 = unsafeBitCast((bits1 &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        let scale2 = unsafeBitCast((bits2 &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)

        var result = (expR * scale1) * scale2
        result = result.replacing(with: SIMD4<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }

    // MARK: - Public API: exp2, exp10, expm1

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD2<Double>) -> SIMD2<Double> {
        exp2(SIMD4<Double>(lowHalf: x, highHalf: x)).lowHalf
    }

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x408F_F000_0000_0000)) {
            return exp2Cold(x)
        }
        return exp2Fast(x)
    }

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: exp2(x.lowHalf), highHalf: exp2(x.highHalf))
    }

    /// Evaluates IEEE-754 `exp10(x) = 10^x` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp10(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4073_3000_0000_0000)) {
            return exp10Cold(x)
        }
        return exp10Fast(x)
    }

    /// Evaluates IEEE-754 `exp10(x) = 10^x` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp10(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4073_3000_0000_0000)) {
            return exp10Cold(x)
        }
        return exp10Fast(x)
    }

    /// Evaluates IEEE-754 `exp10(x) = 10^x` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp10(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: exp10(x.lowHalf), highHalf: exp10(x.highHalf))
    }

    /// Evaluates IEEE-754 `expm1(x) = e^x - 1` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func expm1(_ x: SIMD2<Double>) -> SIMD2<Double> {
        expm1(SIMD4<Double>(lowHalf: x, highHalf: x)).lowHalf
    }

    /// Evaluates IEEE-754 `expm1(x) = e^x - 1` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func expm1(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= 0x4086_2000_0000_0000)) {
            return expm1Cold(x)
        }
        return expm1Fast(x)
    }

    /// Evaluates IEEE-754 `expm1(x) = e^x - 1` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func expm1(_ x: SIMD8<Double>) -> SIMD8<Double> {
        let lo = x.lowHalf
        let hi = x.highHalf
        let absLo = unsafeBitCast(lo, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let absHi = unsafeBitCast(hi, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any((absLo .>= 0x4086_2000_0000_0000) .| (absHi .>= 0x4086_2000_0000_0000))) {
            return SIMD8<Double>(lowHalf: expm1(lo), highHalf: expm1(hi))
        }
        return SIMD8<Double>(lowHalf: expm1Fast(lo), highHalf: expm1Fast(hi))
    }

    // MARK: - Fast Vectorized Kernels & Estrin Minimax Polynomials

    @inlinable
    @inline(__always)
    static func exp2Poly(_ f: SIMD4<Double>) -> SIMD4<Double> {
        let f2 = f * f
        let f4 = f2 * f2
        let p01 = SIMD4<Double>(repeating: 6.93147180559945286e-01)
            .addingProduct(f, SIMD4<Double>(repeating: 2.40226506959100972e-01))
        let p23 = SIMD4<Double>(repeating: 5.55041086648215970e-02)
            .addingProduct(f, SIMD4<Double>(repeating: 9.61812910760688825e-03))
        let p45 = SIMD4<Double>(repeating: 1.33335581464169356e-03)
            .addingProduct(f, SIMD4<Double>(repeating: 1.54035304417360499e-04))
        let p67 = SIMD4<Double>(repeating: 1.52527338298361192e-05)
            .addingProduct(f, SIMD4<Double>(repeating: 1.32154425879216893e-06))
        let p89 = SIMD4<Double>(repeating: 1.01780624458457737e-07)
            .addingProduct(f, SIMD4<Double>(repeating: 7.07258594926922339e-09))
            .addingProduct(f2, SIMD4<Double>(repeating: 4.45496059818651856e-10))
        let q0 = p01.addingProduct(f2, p23)
        let q1 = p45.addingProduct(f2, p67).addingProduct(f4, p89)
        return SIMD4<Double>(repeating: 1.0).addingProduct(f, q0.addingProduct(f4, q1))
    }

    @inlinable
    @inline(__always)
    static func exp10Poly(_ f: SIMD4<Double>) -> SIMD4<Double> {
        let f2 = f * f
        let f4 = f2 * f2
        let p01 = SIMD4<Double>(repeating: 2.65094905523919921e+00)
            .addingProduct(f, SIMD4<Double>(repeating: 2.03467859229347692e+00))
        let p23 = SIMD4<Double>(repeating: 1.17125514891226712e+00)
            .addingProduct(f, SIMD4<Double>(repeating: 5.39382929195115879e-01))
        let p45 = SIMD4<Double>(repeating: 2.06995848696791551e-01)
            .addingProduct(f, SIMD4<Double>(repeating: 6.80893651895043417e-02))
        let p67 = SIMD4<Double>(repeating: 1.95976946454002009e-02)
            .addingProduct(f, SIMD4<Double>(repeating: 5.01391722597541428e-03))
        let p810 = SIMD4<Double>(repeating: 1.15449787017496593e-03)
            .addingProduct(f, SIMD4<Double>(repeating: 2.42178938615900699e-04))
            .addingProduct(f2, SIMD4<Double>(repeating: 4.64557499711101455e-05))
        let q0 = p01.addingProduct(f2, p23)
        let q1 = p45.addingProduct(f2, p67).addingProduct(f4, p810)
        let one = SIMD4<Double>(repeating: 1.0)
        let ln10 = SIMD4<Double>(repeating: 0x1.26bb1bbb55516p+1)
        let hi = f * ln10
        let lo = (-hi).addingProduct(f, ln10)
        let sum = one + hi
        let sumErr = (one - sum) + hi
        return sum + (sumErr + lo.addingProduct(f2, q0.addingProduct(f4, q1)))
    }

    @inlinable
    @inline(__always)
    static func expm1Poly(_ r: SIMD4<Double>) -> SIMD4<Double> {
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = SIMD4<Double>(repeating: 1.66666666666666657e-01)
            .addingProduct(r, SIMD4<Double>(repeating: 4.16666666666512184e-02))
        let p23 = SIMD4<Double>(repeating: 8.33333333333214493e-03)
            .addingProduct(r, SIMD4<Double>(repeating: 1.38888889059971595e-03))
        let p45 = SIMD4<Double>(repeating: 1.98412698544275237e-04)
            .addingProduct(r, SIMD4<Double>(repeating: 2.48015361579733741e-05))
        let p67 = SIMD4<Double>(repeating: 2.75572798895883074e-06)
            .addingProduct(r, SIMD4<Double>(repeating: 2.76139347503020042e-07))
            .addingProduct(r2, SIMD4<Double>(repeating: 2.50956530270867840e-08))
        let q0 = p01.addingProduct(r2, p23)
        let q1 = p45.addingProduct(r2, p67)
        let tail = SIMD4<Double>(repeating: 0.5).addingProduct(r, q0.addingProduct(r4, q1))
        return r.addingProduct(r2, tail).replacing(with: r, where: r .== 0.0)
    }

    @inlinable
    @inline(__always)
    static func exp2Fast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let k = x.rounded(.toNearestOrAwayFromZero)
        let f = x - k
        let expF = exp2Poly(f)
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let bits = unsafeBitCast(k + magic, to: SIMD4<Int64>.self)
        let scale = unsafeBitCast((bits &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        return expF * scale
    }

    @inlinable
    @inline(__always)
    static func exp10Fast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let invLog10Of2 = SIMD4<Double>(repeating: 3.32192809488736218e+00)
        let log10Of2Hi = SIMD4<Double>(repeating: 0x1.34413509f6000p-2)
        let log10Of2Lo = SIMD4<Double>(repeating: 0x1.9fef311f12b36p-42)
        let k = (x * invLog10Of2).rounded(.toNearestOrAwayFromZero)
        let f = x.addingProduct(-k, log10Of2Hi).addingProduct(-k, log10Of2Lo)
        let expF = exp10Poly(f)
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let bits = unsafeBitCast(k + magic, to: SIMD4<Int64>.self)
        let scale = unsafeBitCast((bits &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        return expF * scale
    }

    @inlinable
    @inline(__always)
    static func expm1Fast(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let invLn2 = SIMD4<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD4<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD4<Double>(repeating: 2.31904681384629956e-17)

        let k = (x * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = x.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let p = expm1Poly(r)

        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let bits = unsafeBitCast(k + magic, to: SIMD4<Int64>.self)
        let scale = unsafeBitCast((bits &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        let scaled = (scale - SIMD4<Double>(repeating: 1.0)).addingProduct(scale, p)
        return scaled.replacing(with: p, where: k .== .zero).replacing(with: x, where: x .== 0.0)
    }

    @inlinable
    @inline(__always)
    static func exp10Poly(_ f: SIMD2<Double>) -> SIMD2<Double> {
        let f2 = f * f
        let f4 = f2 * f2
        let p01 = SIMD2<Double>(repeating: 2.65094905523919921e+00)
            .addingProduct(f, SIMD2<Double>(repeating: 2.03467859229347692e+00))
        let p23 = SIMD2<Double>(repeating: 1.17125514891226712e+00)
            .addingProduct(f, SIMD2<Double>(repeating: 5.39382929195115879e-01))
        let p45 = SIMD2<Double>(repeating: 2.06995848696791551e-01)
            .addingProduct(f, SIMD2<Double>(repeating: 6.80893651895043417e-02))
        let p67 = SIMD2<Double>(repeating: 1.95976946454002009e-02)
            .addingProduct(f, SIMD2<Double>(repeating: 5.01391722597541428e-03))
        let p810 = SIMD2<Double>(repeating: 1.15449787017496593e-03)
            .addingProduct(f, SIMD2<Double>(repeating: 2.42178938615900699e-04))
            .addingProduct(f2, SIMD2<Double>(repeating: 4.64557499711101455e-05))
        let q0 = p01.addingProduct(f2, p23)
        let q1 = p45.addingProduct(f2, p67).addingProduct(f4, p810)
        let one = SIMD2<Double>(repeating: 1.0)
        let ln10 = SIMD2<Double>(repeating: 0x1.26bb1bbb55516p+1)
        let hi = f * ln10
        let lo = (-hi).addingProduct(f, ln10)
        let sum = one + hi
        let sumErr = (one - sum) + hi
        return sum + (sumErr + lo.addingProduct(f2, q0.addingProduct(f4, q1)))
    }

    @inlinable
    @inline(__always)
    static func exp10Fast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let invLog10Of2 = SIMD2<Double>(repeating: 3.32192809488736218e+00)
        let log10Of2Hi = SIMD2<Double>(repeating: 0x1.34413509f6000p-2)
        let log10Of2Lo = SIMD2<Double>(repeating: 0x1.9fef311f12b36p-42)
        let k = (x * invLog10Of2).rounded(.toNearestOrAwayFromZero)
        let f = x.addingProduct(-k, log10Of2Hi).addingProduct(-k, log10Of2Lo)
        let expF = exp10Poly(f)
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let bits = unsafeBitCast(k + magic, to: SIMD2<Int64>.self)
        let scale = unsafeBitCast((bits &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        return expF * scale
    }

    @usableFromInline
    @inline(never)
    static func exp10Cold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let isNaN = x .!= x
        let isOverflow = x .> SIMD2<Double>(repeating: 309.0)
        let isUnderflow = x .< SIMD2<Double>(repeating: -325.0)
        let safeX = x.replacing(with: 0.0, where: isNaN .| isOverflow .| isUnderflow)

        let invLog10Of2 = SIMD2<Double>(repeating: 3.32192809488736218e+00)
        let log10Of2Hi = SIMD2<Double>(repeating: 0x1.34413509f6000p-2)
        let log10Of2Lo = SIMD2<Double>(repeating: 0x1.9fef311f12b36p-42)
        let k = (safeX * invLog10Of2).rounded(.toNearestOrAwayFromZero)
        let f = safeX.addingProduct(-k, log10Of2Hi).addingProduct(-k, log10Of2Lo)
        let expF = exp10Poly(f)
        var result = splitScalePow2(expF, k: k)
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }

    @inline(__always)
    static func splitScalePow2(_ value: SIMD2<Double>, k: SIMD2<Double>) -> SIMD2<Double> {
        let k1 = (k * 0.5).rounded(.toNearestOrAwayFromZero)
        let k2 = k - k1
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let bits1 = unsafeBitCast(k1 + magic, to: SIMD2<Int64>.self)
        let bits2 = unsafeBitCast(k2 + magic, to: SIMD2<Int64>.self)
        let scale1 = unsafeBitCast((bits1 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((bits2 &<< 52) &+ (1023 << 52), to: SIMD2<Double>.self)
        return (value * scale1) * scale2
    }

    @usableFromInline
    @inline(never)
    static func exp2Cold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let isNaN = x .!= x
        let isOverflow = x .>= SIMD4<Double>(repeating: 1024.0)
        let isUnderflow = x .< SIMD4<Double>(repeating: -1076.0)
        let safeX = x.replacing(with: 0.0, where: isNaN .| isOverflow .| isUnderflow)

        let k = safeX.rounded(.toNearestOrAwayFromZero)
        let f = safeX - k
        let expF = exp2Poly(f)
        var result = splitScalePow2(expF, k: k)
        result = result.replacing(with: SIMD4<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }

    @usableFromInline
    @inline(never)
    static func exp10Cold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let isNaN = x .!= x
        let isOverflow = x .> SIMD4<Double>(repeating: 309.0)
        let isUnderflow = x .< SIMD4<Double>(repeating: -325.0)
        let safeX = x.replacing(with: 0.0, where: isNaN .| isOverflow .| isUnderflow)

        let invLog10Of2 = SIMD4<Double>(repeating: 3.32192809488736218e+00)
        let log10Of2Hi = SIMD4<Double>(repeating: 0x1.34413509f6000p-2)
        let log10Of2Lo = SIMD4<Double>(repeating: 0x1.9fef311f12b36p-42)
        let k = (safeX * invLog10Of2).rounded(.toNearestOrAwayFromZero)
        let f = safeX.addingProduct(-k, log10Of2Hi).addingProduct(-k, log10Of2Lo)
        let expF = exp10Poly(f)
        var result = splitScalePow2(expF, k: k)
        result = result.replacing(with: SIMD4<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: 0.0, where: isUnderflow)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }

    @usableFromInline
    @inline(never)
    static func expm1Cold(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let absBits = unsafeBitCast(x, to: SIMD4<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFastLane = absBits .< 0x4086_2000_0000_0000
        let fastResult = expm1Fast(x.replacing(with: 0.0, where: .!isFastLane))

        let isNaN = x .!= x
        let isOverflow = x .> SIMD4<Double>(repeating: 715.0)
        let isUnderflow = x .< SIMD4<Double>(repeating: -40.0)
        let safeX = x.replacing(with: 0.0, where: isNaN .| isOverflow .| isUnderflow .| isFastLane)

        let invLn2 = SIMD4<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD4<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD4<Double>(repeating: 2.31904681384629956e-17)
        let k = (safeX * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = safeX.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let p = expm1Poly(r)

        let expScaled = splitScalePow2(SIMD4<Double>(repeating: 1.0) + p, k: k)
        var result = expScaled - SIMD4<Double>(repeating: 1.0)
        result = result.replacing(with: fastResult, where: isFastLane)
        result = result.replacing(with: SIMD4<Double>(repeating: .infinity), where: isOverflow)
        result = result.replacing(with: SIMD4<Double>(repeating: -1.0), where: isUnderflow)
        result = result.replacing(with: x + x, where: isNaN)
        return result
    }

    @inline(__always)
    static func splitScalePow2(_ value: SIMD4<Double>, k: SIMD4<Double>) -> SIMD4<Double> {
        let k1 = (k * 0.5).rounded(.toNearestOrAwayFromZero)
        let k2 = k - k1
        let magic = SIMD4<Double>(repeating: 6_755_399_441_055_744.0)
        let bits1 = unsafeBitCast(k1 + magic, to: SIMD4<Int64>.self)
        let bits2 = unsafeBitCast(k2 + magic, to: SIMD4<Int64>.self)
        let scale1 = unsafeBitCast((bits1 &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        let scale2 = unsafeBitCast((bits2 &<< 52) &+ (1023 << 52), to: SIMD4<Double>.self)
        return (value * scale1) * scale2
    }
}
