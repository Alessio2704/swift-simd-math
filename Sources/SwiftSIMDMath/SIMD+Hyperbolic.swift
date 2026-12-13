// MARK: - SIMD Hyperbolic & Inverse Hyperbolic Math: sinh, cosh, tanh, asinh, acosh, atanh (<= 2 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    // MARK: - Public API: sinh, cosh, tanh

    /// Evaluates IEEE-754 `sinh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= SIMD2<UInt64>(repeating: 0x4086_2000_0000_0000))) {
            return sinhCold(x)
        }
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let mag = sinhPositiveFast(ax)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `sinh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: sinh(x.lowHalf), highHalf: sinh(x.highHalf))
    }

    /// Evaluates IEEE-754 `sinh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sinh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: sinh(x.lowHalf), highHalf: sinh(x.highHalf))
    }

    /// Evaluates IEEE-754 `cosh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cosh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        if _slowPath(any(absBits .>= SIMD2<UInt64>(repeating: 0x4086_2000_0000_0000))) {
            return coshCold(x)
        }
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let e = expFast(ax)
        return SIMD2<Double>(repeating: 0.5) * (e + SIMD2<Double>(repeating: 1.0) / e)
    }

    /// Evaluates IEEE-754 `cosh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cosh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: cosh(x.lowHalf), highHalf: cosh(x.highHalf))
    }

    /// Evaluates IEEE-754 `cosh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cosh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: cosh(x.lowHalf), highHalf: cosh(x.highHalf))
    }

    /// Evaluates IEEE-754 `tanh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)
        let clamped = ax.replacing(with: SIMD2<Double>(repeating: 20.0), where: ax .>= SIMD2<Double>(repeating: 20.0))
        let clampedBits = unsafeBitCast(clamped, to: SIMD2<UInt64>.self)
        let mag = tanhPositiveFast(clamped, absBits: clampedBits)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `tanh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: tanh(x.lowHalf), highHalf: tanh(x.highHalf))
    }

    /// Evaluates IEEE-754 `tanh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tanh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: tanh(x.lowHalf), highHalf: tanh(x.highHalf))
    }

    // MARK: - Fast Positive Kernels

    @inlinable
    @inline(__always)
    static func sinhPositiveFast(_ ax: SIMD2<Double>) -> SIMD2<Double> {
        let invLn2 = SIMD2<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD2<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD2<Double>(repeating: 2.31904681384629956e-17)

        let k = (ax * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = ax.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        let r2 = r * r
        let r4 = r2 * r2

        // Even degree-12 Taylor polynomial for cosh(r) - 1 on |r| <= ln(2)/2 (< 0.02 ULP).
        let pc01 = SIMD2<Double>(repeating: 0.5)
            .addingProduct(r2, SIMD2<Double>(repeating: 4.16666666666666644e-02))
        let pc23 = SIMD2<Double>(repeating: 1.38888888888888894e-03)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.48015873015873016e-05))
        let pc45 = SIMD2<Double>(repeating: 2.75573192239858925e-07)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.08767569878680990e-09))
        let coshM1 = r2 * pc01.addingProduct(r4, pc23.addingProduct(r4, pc45))

        // Odd degree-13 Taylor polynomial for sinh(r) - r on |r| <= ln(2)/2 (< 0.002 ULP).
        let ps01 = SIMD2<Double>(repeating: 1.66666666666666657e-01)
            .addingProduct(r2, SIMD2<Double>(repeating: 8.33333333333333322e-03))
        let ps23 = SIMD2<Double>(repeating: 1.98412698412698413e-04)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.75573192239858925e-06))
        let ps45 = SIMD2<Double>(repeating: 2.50521083854417188e-08)
            .addingProduct(r2, SIMD2<Double>(repeating: 1.60590438368216146e-10))
        let sinhTail = (r * r2) * ps01.addingProduct(r4, ps23.addingProduct(r4, ps45))

        // sPos = 2^(k-1), sNeg = 2^(-k-1); valid normal powers of 2 for all 0 <= k <= 1021 (|x| < 708).
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let kShift = unsafeBitCast(k + magic, to: SIMD2<Int64>.self) &<< 52
        let bias = SIMD2<Int64>(repeating: 1022 << 52)
        let sPos = unsafeBitCast(bias &+ kShift, to: SIMD2<Double>.self)
        let sNeg = unsafeBitCast(bias &- kShift, to: SIMD2<Double>.self)
        let a = sPos - sNeg
        let b = sPos + sNeg
        return a.addingProduct(b, r) + (a * coshM1).addingProduct(b, sinhTail)
    }

    @inlinable
    @inline(__always)
    static func tanhPositiveFast(_ ax: SIMD2<Double>, absBits: SIMD2<UInt64>) -> SIMD2<Double> {
        let e2 = expFast(ax + ax)
        let mag = SIMD2<Double>(repeating: 1.0) - SIMD2<Double>(repeating: 2.0) / (e2 + SIMD2<Double>(repeating: 1.0))
        let isSmall = absBits .< SIMD2<UInt64>(repeating: 0x3FE2_0000_0000_0000)
        let t = ax * ax
        let t2 = t * t
        let t4 = t2 * t2
        let p01 = SIMD2<Double>(repeating: -3.33333333333333315e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 1.33333333333332998e-01))
        let p23 = SIMD2<Double>(repeating: -5.39682539682039483e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 2.18694885331814498e-02))
        let p45 = SIMD2<Double>(repeating: -8.86323543840872655e-03)
            .addingProduct(t, SIMD2<Double>(repeating: 3.59212637177144887e-03))
        let p67 = SIMD2<Double>(repeating: -1.45581511742611100e-03)
            .addingProduct(t, SIMD2<Double>(repeating: 5.89879842727136956e-04))
        let p89 = SIMD2<Double>(repeating: -2.38368466591282652e-04)
            .addingProduct(t, SIMD2<Double>(repeating: 9.42869008666269811e-05))
        let p1011 = SIMD2<Double>(repeating: -3.33427281963895338e-05)
            .addingProduct(t, SIMD2<Double>(repeating: 7.64136237747253556e-06))
        let q = p01.addingProduct(t2, p23)
            .addingProduct(t4, p45.addingProduct(t2, p67).addingProduct(t4, p89.addingProduct(t2, p1011)))
        return mag.replacing(with: ax.addingProduct(ax * t, q), where: isSmall)
    }

    @usableFromInline
    @inline(never)
    static func sinhCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isOverflow = ax .> SIMD2<Double>(repeating: 711.0)
        let isLarge = (ax .>= SIMD2<Double>(repeating: 708.0)) .& .!isOverflow .& .!isNaN
        let skipSmall = isNaN .| isOverflow .| isLarge
        var mag = SIMD2<Double>.zero
        if !all(skipSmall) {
            mag = sinhPositiveFast(ax.replacing(with: 0.0, where: skipSmall))
        }
        if any(isLarge) {
            let safeLarge = ax.replacing(with: SIMD2<Double>(repeating: 708.0), where: .!isLarge)
            mag = mag.replacing(with: halfExpLarge(safeLarge), where: isLarge)
        }
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: isNaN)
    }

    @usableFromInline
    @inline(never)
    static func coshCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let ax = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isOverflow = ax .> SIMD2<Double>(repeating: 711.0)
        let isLarge = (ax .>= SIMD2<Double>(repeating: 708.0)) .& .!isOverflow .& .!isNaN
        let safeSmall = ax.replacing(with: 0.0, where: isNaN .| isOverflow .| isLarge)

        let e = expFast(safeSmall)
        var mag = SIMD2<Double>(repeating: 0.5) * (e + SIMD2<Double>(repeating: 1.0) / e)
        if any(isLarge) {
            let safeLarge = ax.replacing(with: SIMD2<Double>(repeating: 708.0), where: .!isLarge)
            mag = mag.replacing(with: halfExpLarge(safeLarge), where: isLarge)
        }
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOverflow)
        return mag.replacing(with: x + x, where: isNaN)
    }

    @inline(__always)
    private static func halfExpLarge(_ a: SIMD2<Double>) -> SIMD2<Double> {
        let invLn2 = SIMD2<Double>(repeating: 1.4426950408889634)
        let ln2Hi = SIMD2<Double>(repeating: 6.93147180559945286e-01)
        let ln2Lo = SIMD2<Double>(repeating: 2.31904681384629956e-17)
        let k = (a * invLn2).rounded(.toNearestOrAwayFromZero)
        let r = a.addingProduct(-k, ln2Hi).addingProduct(-k, ln2Lo)
        return splitScalePow2(expPoly(r), k: k - SIMD2<Double>(repeating: 1.0))
    }

    // MARK: - Inverse Hyperbolic: asinh, acosh, atanh

    /// Evaluates IEEE-754 `asinh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asinh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & 0x7FFF_FFFF_FFFF_FFFF
        // Threshold |x| >= 2^28 (0x41B0_0000_0000_0000) or Inf/NaN -> cold path
        if _slowPath(any(absBits .>= SIMD2<UInt64>(repeating: 0x41B0_0000_0000_0000))) {
            return asinhCold(x)
        }
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let mag = asinhModerate(ax)
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `asinh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asinh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: asinh(x.lowHalf), highHalf: asinh(x.highHalf))
    }

    @inlinable
    @inline(__always)
    static func asinhModerate(_ ax: SIMD2<Double>) -> SIMD2<Double> {
        let isTiny = ax .< SIMD2<Double>(repeating: 0.125)
        let one = SIMD2<Double>(repeating: 1.0)
        let a2 = ax * ax
        var mag = log1pFast(ax + a2 / (one + (one + a2).squareRoot()))
        if any(isTiny) {
            let safeT = ax.replacing(with: 0.0, where: .!isTiny)
            let t = safeT * safeT
            let t2 = t * t
            let p01 = SIMD2<Double>(repeating: -1.66666666666666574e-01)
                .addingProduct(t, SIMD2<Double>(repeating: 7.49999999995599881e-02))
            let p23 = SIMD2<Double>(repeating: -4.46428568140086329e-02)
                .addingProduct(t, SIMD2<Double>(repeating: 3.03818544743809718e-02))
            let p45 = SIMD2<Double>(repeating: -2.23610133962920017e-02)
                .addingProduct(t, SIMD2<Double>(repeating: 1.67137154220973749e-02))
            let q = p01.addingProduct(t2, p23).addingProduct(t2 * t2, p45)
            mag = mag.replacing(with: safeT.addingProduct(safeT * t, q), where: isTiny)
        }
        return mag
    }

    /// Evaluates IEEE-754 `asinh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func asinh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: asinh(x.lowHalf), highHalf: asinh(x.highHalf))
    }

    /// Evaluates IEEE-754 `acosh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acosh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let valid = (x .>= SIMD2<Double>(repeating: 1.0)) .& (x .< SIMD2<Double>(repeating: 0x1.0p28))
        if _slowPath(any(.!valid)) {
            return acoshCold(x)
        }
        return acoshCore(x)
    }

    /// Evaluates IEEE-754 `acosh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acosh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: acosh(x.lowHalf), highHalf: acosh(x.highHalf))
    }

    @inlinable
    @inline(__always)
    static func acoshCore(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let t = x - one
        let t2 = t + t
        let tSq = t * t
        let tSqErr = (-tSq).addingProduct(t, t)
        let rad = t2 + tSq
        let v = rad - t2
        let radLo = ((t2 - (rad - v)) + (tSq - v)) + tSqErr
        let sq = rad.squareRoot()
        let sqDen = (sq + sq).replacing(with: one, where: sq .== .zero)
        let sqErr = (rad.addingProduct(-sq, sq) + radLo) / sqDen
        let arg = t + sq
        let argErr = (sq - arg) + t + sqErr
        return log1pFast(arg) + argErr / (one + arg)
    }

    /// Evaluates IEEE-754 `acosh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func acosh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: acosh(x.lowHalf), highHalf: acosh(x.highHalf))
    }

    /// Evaluates IEEE-754 `atanh(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atanh(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & 0x7FFF_FFFF_FFFF_FFFF
        // Threshold |x| >= 1.0 (0x3FF0_0000_0000_0000) or NaN -> cold path
        if _slowPath(any(absBits .>= SIMD2<UInt64>(repeating: 0x3FF0_0000_0000_0000))) {
            return atanhCold(x)
        }
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let mag = SIMD2<Double>(repeating: 0.5) * log1pFast((ax + ax) / (SIMD2<Double>(repeating: 1.0) - ax))
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    /// Evaluates IEEE-754 `atanh(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atanh(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: atanh(x.lowHalf), highHalf: atanh(x.highHalf))
    }

    /// Evaluates IEEE-754 `atanh(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func atanh(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: atanh(x.lowHalf), highHalf: atanh(x.highHalf))
    }

    // MARK: - Cold Paths (Large Arguments >= 2^28, Domain Boundaries, Inf, NaN)

    @usableFromInline
    @inline(never)
    static func asinhCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isInf = ax .== SIMD2<Double>(repeating: .infinity)
        let isHuge = (ax .>= SIMD2<Double>(repeating: 0x1.0p28)) .& .!isInf .& .!isNaN
        let safeSmall = ax.replacing(with: 0.0, where: isNaN .| isInf .| isHuge)

        let one = SIMD2<Double>(repeating: 1.0)
        var mag = asinhModerate(safeSmall)
        if any(isHuge) {
            let safeHuge = ax.replacing(with: one, where: .!isHuge)
            let (lnM, expInt) = mantissaLog(safeHuge)
            let hugeVal = combineNaturalLog(lnM: lnM, expInt: expInt + one)
            mag = mag.replacing(with: hugeVal, where: isHuge)
        }
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isInf)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: isNaN)
    }

    @usableFromInline
    @inline(never)
    static func acoshCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let isNaN = x .!= x
        let isDomainErr = x .< one
        let isInf = x .== SIMD2<Double>(repeating: .infinity)
        let isHuge = (x .>= SIMD2<Double>(repeating: 0x1.0p28)) .& .!isInf .& .!isNaN
        let safeMid = x.replacing(with: one, where: isNaN .| isDomainErr .| isInf .| isHuge)

        var result = acoshCore(safeMid)
        if any(isHuge) {
            let safeHuge = x.replacing(with: one, where: .!isHuge)
            let (lnM, expInt) = mantissaLog(safeHuge)
            let hugeVal = combineNaturalLog(lnM: lnM, expInt: expInt + one)
            result = result.replacing(with: hugeVal, where: isHuge)
        }
        result = result.replacing(with: SIMD2<Double>(repeating: .nan), where: isDomainErr)
        result = result.replacing(with: SIMD2<Double>(repeating: .infinity), where: isInf)
        return result.replacing(with: x + x, where: isNaN)
    }

    @usableFromInline
    @inline(never)
    static func atanhCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)
        let one = SIMD2<Double>(repeating: 1.0)
        let isNaN = x .!= x
        let isOne = ax .== one
        let isDomainErr = ax .> one
        let safe = ax.replacing(with: 0.0, where: isNaN .| isOne .| isDomainErr)

        var mag = SIMD2<Double>(repeating: 0.5) * log1pFast((safe + safe) / (one - safe))
        mag = mag.replacing(with: SIMD2<Double>(repeating: .infinity), where: isOne)
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: SIMD2<Double>(repeating: .nan), where: isDomainErr)
            .replacing(with: x + x, where: isNaN)
    }
}
