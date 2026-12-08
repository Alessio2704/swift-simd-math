// MARK: - SIMD2 Exponential Variants: Native 2-Lane exp10 Kernel

extension SIMDMath {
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
}
