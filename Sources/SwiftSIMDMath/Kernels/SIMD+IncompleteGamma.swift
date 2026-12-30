// MARK: - SIMD Regularized Incomplete Gamma Functions: P, Q, P^-1, Q^-1

@usableFromInline
package enum IncompleteGammaConstants {
    /// Shape threshold switching from small-shape series/CF to large-shape asymptotic/Temme expansion (`shape >= 12`).
    @inlinable @inline(__always) package static var largeShapeBound: SIMDThreshold { SIMDThreshold(12.0) }
}

extension SIMDMath {
    // MARK: - Public API: regularizedLowerGamma, regularizedUpperGamma

    /// Evaluates the regularized lower incomplete gamma function `P(shape, x)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGamma(_ x: SIMD2<Double>, shape: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (x .== x) .& (shape .> 0.0) .& (shape .< .infinity)
        let isInterior = isValid .& (x .> 0.0) .& (x .< .infinity)
        if any(isInterior) {
            return regularizedGammaSIMD2(
                x: x, shape: shape, isValid: isValid, isInterior: isInterior, useUpper: false)
        }
        let res = SIMD2<Double>.zero.replacing(with: 1.0, where: isValid .& (x .== .infinity))
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates `P(shape, x)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGamma(_ x: SIMD4<Double>, shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: regularizedLowerGamma(x.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedLowerGamma(x.highHalf, shape: shape.highHalf)
        )
    }

    /// Evaluates `P(shape, x)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGamma(_ x: SIMD8<Double>, shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: regularizedLowerGamma(x.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedLowerGamma(x.highHalf, shape: shape.highHalf)
        )
    }

    /// Evaluates the regularized upper incomplete gamma function `Q(shape, x)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGamma(_ x: SIMD2<Double>, shape: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (x .== x) .& (shape .> 0.0) .& (shape .< .infinity)
        let isInterior = isValid .& (x .> 0.0) .& (x .< .infinity)
        if any(isInterior) {
            return regularizedGammaSIMD2(
                x: x, shape: shape, isValid: isValid, isInterior: isInterior, useUpper: true)
        }
        let res = SIMD2<Double>.zero.replacing(with: 1.0, where: isValid .& (x .<= 0.0))
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates `Q(shape, x)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGamma(_ x: SIMD4<Double>, shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: regularizedUpperGamma(x.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedUpperGamma(x.highHalf, shape: shape.highHalf)
        )
    }

    /// Evaluates `Q(shape, x)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGamma(_ x: SIMD8<Double>, shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: regularizedUpperGamma(x.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedUpperGamma(x.highHalf, shape: shape.highHalf)
        )
    }

    // MARK: - Core Forward Kernels

    @usableFromInline
    struct GammaShapeCache {
        @usableFromInline let logGammaSmall: SIMD2<Double>
        @usableFromInline let lnA: SIMD2DD
        @usableFromInline let stirlingA: SIMD2<Double>
        @usableFromInline let sqrtAOver2Pi: SIMD2<Double>

        @inlinable
        @inline(__always)
        init(logGammaSmall: SIMD2<Double>, lnA: SIMD2DD, stirlingA: SIMD2<Double>, sqrtAOver2Pi: SIMD2<Double>) {
            self.logGammaSmall = logGammaSmall
            self.lnA = lnA
            self.stirlingA = stirlingA
            self.sqrtAOver2Pi = sqrtAOver2Pi
        }

        @inlinable
        @inline(__always)
        static func make(shape a: SIMD2<Double>, active: SIMDMask<SIMD2<Int64>>) -> Self {
            let isSmallA = active .& (a .< IncompleteGammaConstants.largeShapeBound.splat)
            if all(isSmallA) {
                let lgSmall = SIMDMath.lgammaPositiveFast(
                    a,
                    lgammaTable: SIMDMath.lgammaTablePointer.pointer,
                    logTable: SIMDMath.logTablePointer.pointer
                )
                return Self(logGammaSmall: lgSmall, lnA: SIMD2DD(.zero), stirlingA: .zero, sqrtAOver2Pi: .zero)
            }
            let isLargeA = active .& (.!isSmallA)
            let lgSmall =
                any(isSmallA)
                ? SIMDMath.lgammaPositiveFast(
                    a.replacing(with: SIMD2(a[1], a[0]), where: .!isSmallA),
                    lgammaTable: SIMDMath.lgammaTablePointer.pointer,
                    logTable: SIMDMath.logTablePointer.pointer
                )
                : .zero
            let safeLargeA = a.replacing(with: 12.0, where: .!isLargeA)
            let hasLarge = any(isLargeA)
            let logA =
                hasLarge
                ? SpecialMathHelpers.logHiLoNormal(safeLargeA, table: SIMDMath.logTablePointer.pointer)
                : SIMD2DD(.zero)
            let stirling = hasLarge ? SpecialMathHelpers.stirlingSeries(safeLargeA) : .zero
            let sqrtScale = hasLarge ? (safeLargeA * (0.5 / Double.pi)).squareRoot() : .zero
            return Self(logGammaSmall: lgSmall, lnA: logA, stirlingA: stirling, sqrtAOver2Pi: sqrtScale)
        }
    }

    @inlinable
    @inline(__always)
    static func gammaTemmeUseMask(
        x: SIMD2<Double>,
        shape a: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMDMask<SIMD2<Int64>> {
        if _fastPath(!any(a .> 20.0)) {
            return SIMDMask<SIMD2<Int64>>(repeating: false)
        }
        return active .& (a .> 20.0) .& (abs(x - a) .< 0.25 * a)
    }

    @inlinable
    @inline(__always)
    static func hornerStep(_ acc: SIMD2<Double>, _ z: SIMD2<Double>, _ c: Double) -> SIMD2<Double> {
        SIMD2<Double>(repeating: c).addingProduct(z, acc)
    }

    @inlinable
    @inline(__always)
    static func estrinPair(_ z: SIMD2<Double>, _ d0: Double, _ d1: Double) -> SIMD2<Double> {
        SIMD2<Double>(repeating: d0).addingProduct(z, SIMD2<Double>(repeating: d1))
    }

    @inlinable
    static func temmeAsymptoticW(z: SIMD2<Double>, invA: SIMD2<Double>) -> SIMD2<Double> {
        let z2 = z * z
        let z4 = z2 * z2
        let z8 = z4 * z4

        let c0Lo = estrinPair(z, -0.33333333333333333, 0.083333333333333333)
            .addingProduct(z2, estrinPair(z, -0.014814814814814815, 0.0011574074074074074))
        let c0Mid = estrinPair(z, 0.0003527336860670194, -0.00017875514403292181)
            .addingProduct(z2, estrinPair(z, 0.39192631785224378e-4, -0.21854485106799922e-5))
        let c0Hi = estrinPair(z, -0.185406221071516e-5, 0.8296711340953086e-6)
            .addingProduct(z2, estrinPair(z, -0.17665952736826079e-6, 0.67078535434014986e-8))
        let c0Top = estrinPair(z, 0.10261809784240308e-7, -0.43820360184533532e-8)
            .addingProduct(z2, SIMD2<Double>(repeating: 0.91476995822367902e-9))
        let c0 = c0Lo.addingProduct(z4, c0Mid).addingProduct(z8, c0Hi.addingProduct(z4, c0Top))

        let c1Lo = estrinPair(z, -0.0018518518518518519, -0.0034722222222222222)
            .addingProduct(z2, estrinPair(z, 0.0026455026455026455, -0.00099022633744855967))
        let c1Mid = estrinPair(z, 0.00020576131687242798, -0.40187757201646091e-6)
            .addingProduct(z2, estrinPair(z, -0.18098550334489978e-4, 0.76491609160811101e-5))
        let c1Hi = estrinPair(z, -0.16120900894563446e-5, 0.46471278028074343e-8)
            .addingProduct(z2, estrinPair(z, 0.1378633446915721e-6, -0.5752545603517705e-7))
        let c1Top = SIMD2<Double>(repeating: 0.11951628599778147e-7)
        let c1 = c1Lo.addingProduct(z4, c1Mid).addingProduct(z8, c1Hi.addingProduct(z4, c1Top))

        let c2Lo = estrinPair(z, 0.0041335978835978836, -0.0026813271604938272)
            .addingProduct(z2, estrinPair(z, 0.00077160493827160494, 0.20093878600823045e-5))
        let c2Mid = estrinPair(z, -0.00010736653226365161, 0.52923448829120125e-4)
            .addingProduct(z2, estrinPair(z, -0.12760635188618728e-4, 0.34235787340961381e-7))
        let c2Hi = estrinPair(z, 0.13721957309062933e-5, -0.6298992138380055e-6)
            .addingProduct(z2, SIMD2<Double>(repeating: 0.14280614206064242e-6))
        let c2 = c2Lo.addingProduct(z4, c2Mid).addingProduct(z8, c2Hi)

        let c3Lo = estrinPair(z, 0.00064943415637860082, 0.00022947209362139918)
            .addingProduct(z2, estrinPair(z, -0.00046918949439525571, 0.00026772063206283885))
        let c3Mid = estrinPair(z, -0.75618016718839764e-4, -0.23965051138672967e-6)
            .addingProduct(z2, estrinPair(z, 0.11082654115347302e-4, -0.56749528269915966e-5))
        let c3 = c3Lo.addingProduct(z4, c3Mid).addingProduct(z8, SIMD2<Double>(repeating: 0.14230900732435884e-5))

        var c4 = SIMD2<Double>(repeating: 0.11375726970678419e-4)
        c4 = hornerStep(c4, z, -0.39683650471794347e-4)
        c4 = hornerStep(c4, z, 0.66414982154651222e-4)
        c4 = hornerStep(c4, z, -0.14638452578843418e-5)
        c4 = hornerStep(c4, z, -0.00029907248030319018)
        c4 = hornerStep(c4, z, 0.00078403922172006663)
        c4 = hornerStep(c4, z, -0.0008618882909167117)

        var c5 = SIMD2<Double>(repeating: -0.22914811765080952e-5)
        c5 = hornerStep(c5, z, 0.80184702563342015e-5)
        c5 = hornerStep(c5, z, -0.13594048189768693e-4)
        c5 = hornerStep(c5, z, 0.1419062920643967e-6)
        c5 = hornerStep(c5, z, 0.67977804779372078e-4)
        c5 = hornerStep(c5, z, -0.00019932570516188848)
        c5 = hornerStep(c5, z, 0.00027727532449593921)
        c5 = hornerStep(c5, z, -0.69728137583658578e-4)
        c5 = hornerStep(c5, z, -0.00033679855336635815)

        var c6 = SIMD2<Double>(repeating: -0.18329116582843376e-4)
        c6 = hornerStep(c6, z, 0.56116827531062497e-4)
        c6 = hornerStep(c6, z, -0.81539693675619688e-4)
        c6 = hornerStep(c6, z, 0.79023532326603279e-6)
        c6 = hornerStep(c6, z, 0.00027087820967180448)
        c6 = hornerStep(c6, z, -0.00059216643735369388)
        c6 = hornerStep(c6, z, 0.00053130793646399222)

        var c7 = SIMD2<Double>(repeating: -0.00010976582244684731)
        c7 = hornerStep(c7, z, 0.0002812695154763237)
        c7 = hornerStep(c7, z, -0.00033493161081142236)
        c7 = hornerStep(c7, z, 0.51717909082605922e-4)
        c7 = hornerStep(c7, z, 0.00034436760689237767)

        var c8 = SIMD2<Double>(repeating: -0.00043829709854172101)
        c8 = hornerStep(c8, z, 0.00083949872067208728)
        c8 = hornerStep(c8, z, -0.00065262391859530942)
        let c9 = SIMD2<Double>(repeating: -0.00059676129019274625)

        var w = c8.addingProduct(invA, c9)
        w = c7.addingProduct(invA, w)
        w = c6.addingProduct(invA, w)
        w = c5.addingProduct(invA, w)
        w = c4.addingProduct(invA, w)
        w = c3.addingProduct(invA, w)
        w = c2.addingProduct(invA, w)
        w = c1.addingProduct(invA, w)
        return c0.addingProduct(invA, w)
    }

    /// 53-bit Temme asymptotic expansion of `P(a, x)` / `Q(a, x)` for large `a` and `x ~ a`.
    @inlinable
    static func gammaTemmeLargeSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        useUpper: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let isHuge = a .>= 1.0e36
        if _slowPath(all(isHuge)) {
            let step = SIMD2<Double>.zero.replacing(with: 0.5, where: x .== a).replacing(with: 1.0, where: x .> a)
            return step.replacing(with: 1.0 - step, where: useUpper)
        }
        let sa0 = a.replacing(with: 100.0, where: isHuge)
        let sx0 = x.replacing(with: 100.0, where: isHuge)
        let invA = 1.0 / sa0
        let (dxHi, dxLo) = twoDiff(sx0, sa0)
        let sigma = dxHi * invA
        let smallSigma = abs(sigma) .<= 0.25
        var phi = sigma - log1p(sigma)
        var yDD = SIMD2DD(sa0 * phi)
        if any(smallSigma) {
            let (denHi, denLo) = twoSum(sx0, sa0)
            let v = SpecialMathHelpers.ddDiv(SIMD2DD(hi: dxHi, lo: dxLo), SIMD2DD(hi: denHi, lo: denLo))
            let v2 = SpecialMathHelpers.ddMul(v, v)
            let tailRest = SpecialMathHelpers.logOddTailRest27(v2.hi)
            let oneThird = SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.5555555555555p-2),
                lo: SIMD2<Double>(repeating: 0x1.5555555555555p-56)
            )
            let tailPoly = SpecialMathHelpers.ddAdd(oneThird, SIMD2DD(tailRest))
            let twoAV = SpecialMathHelpers.ddMul(SIMD2DD(2.0 * sa0), v)
            let tailDD = SpecialMathHelpers.ddMul(SpecialMathHelpers.ddMul(twoAV, v2), tailPoly)
            let lead = SpecialMathHelpers.ddMul(SIMD2DD(hi: dxHi, lo: dxLo), v)
            let ySmall = SpecialMathHelpers.ddSub(lead, tailDD)
            yDD = yDD.replacing(with: ySmall, where: smallSigma)
            phi = phi.replacing(with: max(ySmall.hi * invA, SIMD2<Double>.zero), where: smallSigma)
        }
        let needLargeDD = (abs(sigma) .> 0.25)
        if any(needLargeDD) {
            let dLog = SpecialMathHelpers.ddSub(SpecialMathHelpers.logHiLo(sx0), SpecialMathHelpers.logHiLo(sa0))
            let yLarge = SpecialMathHelpers.ddSub(
                SIMD2DD(hi: dxHi, lo: dxLo),
                SpecialMathHelpers.ddMul(SIMD2DD(sa0), dLog)
            )
            yDD = yDD.replacing(with: yLarge, where: needLargeDD)
            phi = phi.replacing(with: max(yLarge.hi * invA, SIMD2<Double>.zero), where: needLargeDD)
        }
        let ySafe = max(yDD.hi, SIMD2<Double>.zero)
        let yOver = ySafe .> 760.0
        let isLt = sx0 .< sa0
        let zMag = (2.0 * phi).squareRoot()
        let z = zMag.replacing(with: -zMag, where: isLt)
        let w = temmeAsymptoticW(z: z, invA: invA)

        let invSqrt2PiA = ((0.5 / Double.pi) * invA).squareRoot()
        let signedW = (w * invSqrt2PiA).replacing(with: -(w * invSqrt2PiA), where: isLt)
        let expNegY = SpecialMathHelpers.expHiLo(SIMD2DD(hi: -yDD.hi, lo: -yDD.lo))
        let sqrtY = ySafe.squareRoot()
        let rawSmall = 0.5 * erfc(sqrtY) + expNegY * signedW
        let rawLarge = expNegY * (0.5 * SpecialMathHelpers.erfcxSIMD2(sqrtY) + signedW)
        var raw = rawSmall.replacing(with: rawLarge, where: ySafe .> 2.0)
        raw = raw.replacing(with: 0.0, where: yOver)
        let folded = raw.replacing(with: 1.0 - raw, where: (sx0 .>= sa0) .!= useUpper)
        var res = min(max(folded, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
        if _slowPath(any(isHuge)) {
            let step = SIMD2<Double>.zero.replacing(with: 0.5, where: x .== a).replacing(with: 1.0, where: x .> a)
            res = res.replacing(with: step.replacing(with: 1.0 - step, where: useUpper), where: isHuge)
        }
        return res
    }

    @inlinable
    @inline(__always)
    static func regularizedGammaInteriorSIMD2(
        x: SIMD2<Double>,
        shape: SIMD2<Double>,
        useUpperMask: SIMDMask<SIMD2<Int64>>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let useTemme = gammaTemmeUseMask(x: x, shape: shape, active: active)
        if all(useTemme) {
            return gammaTemmeLargeSIMD2(x: x, a: shape, useUpper: useUpperMask)
        }
        var cdf = SIMD2<Double>.zero
        if any(useTemme) {
            let tx = x.replacing(with: 100.0, where: .!useTemme)
            let ta = shape.replacing(with: 100.0, where: .!useTemme)
            cdf = cdf.replacing(with: gammaTemmeLargeSIMD2(x: tx, a: ta, useUpper: useUpperMask), where: useTemme)
        }
        let nonTemme = active .& (.!useTemme)
        let smallUpper = nonTemme .& (shape .< 0.25) .& ((x .< shape + 1.0) .| ((3.0 * x * (x - shape)) .< 1.0))
        if any(smallUpper) {
            cdf = cdf.replacing(
                with: gammaUpperSmallShapeSIMD2(x: x, a: shape, useUpper: useUpperMask, active: smallUpper),
                where: smallUpper)
        }
        let stdRem = nonTemme .& (.!smallUpper)
        if any(stdRem) {
            let cache = GammaShapeCache.make(shape: shape, active: stdRem)
            let (stdCdf, _) = gammaCDFAndFrontSIMD2(
                x: x, shape: shape, cache: cache,
                useUpper: useUpperMask, active: stdRem, checkTemme: false)
            cdf = cdf.replacing(with: stdCdf, where: stdRem)
        }
        return cdf
    }

    @inlinable
    @inline(__always)
    static func regularizedGammaSIMD2(
        x: SIMD2<Double>,
        shape: SIMD2<Double>,
        isValid: SIMDMask<SIMD2<Int64>>,
        isInterior: SIMDMask<SIMD2<Int64>>,
        useUpper: Bool
    ) -> SIMD2<Double> {
        let useUpperMask = SIMDMask<SIMD2<Int64>>(repeating: useUpper)
        let isHuge = isInterior .& (shape .>= 1.0e36)
        if _slowPath(all(isHuge)) {
            let step = SIMD2<Double>.zero.replacing(with: 0.5, where: x .== shape)
                .replacing(with: 1.0, where: x .> shape)
            return step.replacing(with: 1.0 - step, where: useUpperMask)
        }
        let remInterior = isInterior .& (.!isHuge)
        if all(remInterior) {
            return regularizedGammaInteriorSIMD2(
                x: x, shape: shape, useUpperMask: useUpperMask, active: remInterior)
        }
        var res = SIMD2<Double>.zero
        if any(remInterior) {
            let sx = x.replacing(with: 1.0, where: .!remInterior)
            let sa = shape.replacing(with: 1.0, where: .!remInterior)
            let cdf = regularizedGammaInteriorSIMD2(
                x: sx, shape: sa, useUpperMask: useUpperMask, active: remInterior)
            res = res.replacing(with: cdf, where: remInterior)
        }
        if _slowPath(any(isHuge)) {
            let step = SIMD2<Double>.zero.replacing(with: 0.5, where: x .== shape)
                .replacing(with: 1.0, where: x .> shape)
            res = res.replacing(with: step.replacing(with: 1.0 - step, where: useUpperMask), where: isHuge)
        }

        res = res.replacing(with: useUpper ? 1.0 : 0.0, where: isValid .& (x .<= 0.0))
        res = res.replacing(with: useUpper ? 0.0 : 1.0, where: isValid .& (x .== .infinity))
        return res.replacing(with: .nan, where: .!isValid)
    }

    @inlinable
    @inline(__always)
    static func gammaLargeFrontArgSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        cache: GammaShapeCache,
        laneMask: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2DD {
        let (dxHi, dxLo) = twoDiff(x, a)
        let dx = SIMD2DD(hi: dxHi, lo: dxLo)
        let smallU = laneMask .& (abs(dxHi) .<= 0.1 * a)
        var expArg = SIMD2DD(.zero)
        if any(smallU) {
            let (denHi, denLo) = twoSum(x, a)
            let v = SpecialMathHelpers.ddDiv(dx, SIMD2DD(hi: denHi, lo: denLo))
            let v2 = v.hi * v.hi
            let tail = (2.0 * a * v.hi * v2) * SpecialMathHelpers.logOddTailPoly(v2)
            let lead = SpecialMathHelpers.ddMul(SIMD2DD(hi: -dx.hi, lo: -dx.lo), v)
            let arg = SpecialMathHelpers.ddSub(
                SpecialMathHelpers.ddAdd(lead, SIMD2DD(tail)),
                SIMD2DD(cache.stirlingA)
            )
            expArg = expArg.replacing(with: arg, where: smallU)
        }
        let largeU = laneMask .& (.!smallU)
        if any(largeU) {
            let lnX = SpecialMathHelpers.logHiLo(x)
            let (dlHi, dlErr) = twoDiff(lnX.hi, cache.lnA.hi)
            let dlLo = dlErr + (lnX.lo - cache.lnA.lo)
            let (pHi, pErr) = twoProd(a, dlHi)
            let pLo = pErr.addingProduct(a, dlLo)
            let (sHi, sErr) = twoDiff(pHi, dxHi)
            let (eHi, eErr) = twoDiff(sHi, cache.stirlingA)
            let (argHi, argLo) = twoSum(eHi, eErr + sErr + pLo - dxLo)
            expArg = expArg.replacing(with: SIMD2DD(hi: argHi, lo: argLo), where: largeU)
            let exactLogMask = largeU .& (a .>= 256.0) .& (x .> 0.01 * a) .& (x .< 100.0 * a)
            if _slowPath(any(exactLogMask)) {
                let dLog = SpecialMathHelpers.ddLogExact(SpecialMathHelpers.ddDiv(SIMD2DD(x), SIMD2DD(a)))
                let exactArg = SpecialMathHelpers.ddSub(
                    SpecialMathHelpers.ddSub(SpecialMathHelpers.ddMul(SIMD2DD(a), dLog), dx),
                    SIMD2DD(cache.stirlingA)
                )
                expArg = expArg.replacing(with: exactArg, where: exactLogMask)
            }
        }
        return expArg
    }

    @inlinable
    @inline(__always)
    static func gammaSmallFrontSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        cache: GammaShapeCache
    ) -> SIMD2<Double> {
        let isTiny = a .< 1.0e-10
        let lnX = SpecialMathHelpers.logHiLo(x)
        let (pHi, pErr) = twoProd(a, lnX.hi)
        let pLo = pErr.addingProduct(a, lnX.lo)
        let (sHi, sErr) = twoDiff(pHi, x)
        let (eHi, eErr) = twoDiff(sHi, cache.logGammaSmall)
        let (argHi, argLo) = twoSum(eHi, eErr + sErr + pLo)
        var front = SpecialMathHelpers.expHiLo(SIMD2DD(hi: argHi, lo: argLo))
        if _slowPath(any(isTiny)) {
            let sa = a.replacing(with: 1.0e-12, where: .!isTiny)
            let poly = gammaLgamma1PlusAOverA(sa)
            let tinyArgDD = SpecialMathHelpers.ddAdd(
                SpecialMathHelpers.logHiLo(sa),
                SpecialMathHelpers.ddSub(
                    SpecialMathHelpers.ddMul(SIMD2DD(sa), SpecialMathHelpers.ddSub(lnX, SIMD2DD(poly))),
                    SIMD2DD(x)
                )
            )
            front = front.replacing(with: SpecialMathHelpers.expHiLo(tinyArgDD), where: isTiny)
        }
        return front
    }

    @inlinable
    @inline(__always)
    static func gammaFrontSIMD2(
        x: SIMD2<Double>,
        shape a: SIMD2<Double>,
        cache: GammaShapeCache,
        active: SIMDMask<SIMD2<Int64>> = SIMDMask<SIMD2<Int64>>(repeating: true)
    ) -> SIMD2<Double> {
        let isSmall = active .& (a .< IncompleteGammaConstants.largeShapeBound.splat)
        if all(isSmall) {
            return gammaSmallFrontSIMD2(x: x, a: a, cache: cache)
        }
        let isLarge = active .& (.!isSmall)
        if all(isLarge) {
            let expArg = gammaLargeFrontArgSIMD2(x: x, a: a, cache: cache, laneMask: isLarge)
            return cache.sqrtAOver2Pi * SpecialMathHelpers.expHiLo(expArg)
        }
        var front = SIMD2<Double>.zero
        if any(isLarge) {
            let sa = a.replacing(with: 12.0, where: .!isLarge)
            let sx = x.replacing(with: 12.0, where: .!isLarge)
            let expArg = gammaLargeFrontArgSIMD2(x: sx, a: sa, cache: cache, laneMask: isLarge)
            let val = cache.sqrtAOver2Pi * SpecialMathHelpers.expHiLo(expArg)
            front = front.replacing(with: val, where: isLarge)
        }
        if any(isSmall) {
            let sa = a.replacing(with: 1.0, where: .!isSmall)
            let sx = x.replacing(with: 1.0, where: .!isSmall)
            front = front.replacing(with: gammaSmallFrontSIMD2(x: sx, a: sa, cache: cache), where: isSmall)
        }
        return front
    }

    @inlinable
    @inline(__always)
    static func gammaCDFAndFrontSIMD2(
        x: SIMD2<Double>,
        shape: SIMD2<Double>,
        cache: GammaShapeCache,
        useUpper: SIMDMask<SIMD2<Int64>>,
        active: SIMDMask<SIMD2<Int64>>,
        checkTemme: Bool = true
    ) -> (cdf: SIMD2<Double>, front: SIMD2<Double>) {
        let front = gammaFrontSIMD2(x: x, shape: shape, cache: cache, active: active)
        let useTemme =
            checkTemme
            ? gammaTemmeUseMask(x: x, shape: shape, active: active)
            : SIMDMask<SIMD2<Int64>>(repeating: false)
        if checkTemme, all(useTemme) {
            return (gammaTemmeLargeSIMD2(x: x, a: shape, useUpper: useUpper), front)
        }
        let remActive = active .& (.!useTemme)
        let useSeries = remActive .& ((x .< shape + 1.0) .| ((3.0 * x * (x - shape)) .< 1.0))
        let useCF = remActive .& (.!useSeries)
        let smallUpper = useSeries .& (shape .< 0.25)
        if all(useSeries) {
            if all(smallUpper) {
                return (gammaUpperSmallShapeSIMD2(x: x, a: shape, useUpper: useUpper, active: smallUpper), front)
            }
            let remSeries = useSeries .& (.!smallUpper)
            let smallFront = remSeries .& useUpper .& (front .< 0.001)
            let stdSeries = remSeries .& (.!smallFront)
            var base = SIMD2<Double>.zero
            if any(stdSeries) {
                let sum = gammaSeriesSIMD2(x: x, a: shape, active: stdSeries)
                let pVal = min(max(sum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
                base = base.replacing(with: pVal.replacing(with: 1.0 - pVal, where: useUpper), where: stdSeries)
            }
            if any(smallFront) {
                base = base.replacing(
                    with: gammaUpperSmallFrontSIMD2(x: x, a: shape, front: front, active: smallFront),
                    where: smallFront)
            }
            if any(smallUpper) {
                base = base.replacing(
                    with: gammaUpperSmallShapeSIMD2(x: x, a: shape, useUpper: useUpper, active: smallUpper),
                    where: smallUpper)
            }
            return (base, front)
        }
        if all(useCF) {
            let h = gammaContinuedFractionSIMD2(x: x, a: shape, active: useCF)
            let qVal = min(max(front * h, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
            return ((1.0 - qVal).replacing(with: qVal, where: useUpper), front)
        }
        var cdf = SIMD2<Double>.zero
        if any(useTemme) {
            let safeX = x.replacing(with: SIMD2(x[1], x[0]), where: .!useTemme)
            let safeA = shape.replacing(with: SIMD2(shape[1], shape[0]), where: .!useTemme)
            let safeU = SIMDMask<SIMD2<Int64>>(repeating: useTemme[0] ? useUpper[0] : useUpper[1])
            let tVal = gammaTemmeLargeSIMD2(x: safeX, a: safeA, useUpper: safeU)
            cdf = cdf.replacing(with: tVal, where: useTemme)
        }
        if any(useSeries) {
            let remSeries = useSeries .& (.!smallUpper)
            let smallFront = remSeries .& useUpper .& (front .< 0.001)
            let stdSeries = remSeries .& (.!smallFront)
            if any(stdSeries) {
                let sum = gammaSeriesSIMD2(x: x, a: shape, active: stdSeries)
                let pVal = min(max(sum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
                let val = pVal.replacing(with: 1.0 - pVal, where: useUpper)
                cdf = cdf.replacing(with: val, where: stdSeries)
            }
            if any(smallFront) {
                cdf = cdf.replacing(
                    with: gammaUpperSmallFrontSIMD2(x: x, a: shape, front: front, active: smallFront),
                    where: smallFront)
            }
            if any(smallUpper) {
                cdf = cdf.replacing(
                    with: gammaUpperSmallShapeSIMD2(x: x, a: shape, useUpper: useUpper, active: smallUpper),
                    where: smallUpper)
            }
        }
        if any(useCF) {
            let h = gammaContinuedFractionSIMD2(x: x, a: shape, active: useCF)
            let qVal = min(max(front * h, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
            let val = (1.0 - qVal).replacing(with: qVal, where: useUpper)
            cdf = cdf.replacing(with: val, where: useCF)
        }
        return (cdf, front)
    }

    /// Degree-12 Chebyshev polynomial for `lgamma(1 + a) / a` on `(0, 0.25]` (avoids `1 + a` rounding).
    @inlinable
    @inline(__always)
    static func gammaLgamma1PlusAOverA(_ sa: SIMD2<Double>) -> SIMD2<Double> {
        var poly = SIMD2<Double>(repeating: -0.019216942486934566)
        poly = hornerStep(poly, sa, 0.05222651189476372)
        poly = hornerStep(poly, sa, -0.07971438897993256)
        poly = hornerStep(poly, sa, 0.09731822082452883)
        poly = hornerStep(poly, sa, -0.1108551727227578)
        poly = hornerStep(poly, sa, 0.1254520162427758)
        poly = hornerStep(poly, sa, -0.14404509653662378)
        poly = hornerStep(poly, sa, 0.1695569072480433)
        poly = hornerStep(poly, sa, -0.2073855412484273)
        poly = hornerStep(poly, sa, 0.2705808082159214)
        poly = hornerStep(poly, sa, -0.40068563438413923)
        poly = hornerStep(poly, sa, 0.8224670334241025)
        return hornerStep(poly, sa, -0.5772156649015329)
    }

    @usableFromInline
    @inline(never)
    static func gammaUpperSmallShapeSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        useUpper: SIMDMask<SIMD2<Int64>>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let sx = x.replacing(with: 0.5, where: .!initialActive)
        let sa = a.replacing(with: 0.1, where: .!initialActive)
        let poly = gammaLgamma1PlusAOverA(sa)
        let lnDiff = SpecialMathHelpers.ddSub(SpecialMathHelpers.logHiLo(sx), SIMD2DD(poly))
        let tDD = SpecialMathHelpers.ddMul(SIMD2DD(sa), lnDiff)
        let lead = -expm1(tDD.hi) - exp(tDD.hi) * tDD.lo
        let xaOverG = SpecialMathHelpers.expHiLo(tDD)
        var term = SIMD2<Double>(repeating: 1.0)
        var sum = SIMD2<Double>.zero
        var active = initialActive
        for k in 1...64 {
            if !any(active) { break }
            let dk = Double(k)
            term *= -sx / dk
            let add = term / (sa + dk)
            sum += add.replacing(with: 0.0, where: .!active)
            active .&= abs(add) .> abs(sum) * 1.0e-16
        }
        let q = lead - (sa * xaOverG) * sum
        let p = xaOverG * (1.0 + sa * sum)
        return min(max(p.replacing(with: q, where: useUpper), SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
    }

    @usableFromInline
    @inline(never)
    static func gammaUpperSmallFrontSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        front: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let isSmallFront = initialActive .& (front .< 0.001)
        let skip = isSmallFront .& ((front * (a + 1.0)) .< (1.0e-17 * a * (a + 1.0 - x)))
        if all(skip) {
            return SIMD2<Double>(repeating: 1.0)
        }
        let remActive = initialActive .& (.!skip)
        let block8Mask = remActive .& (x .< 1.0e25) .& (a .< 1.0e25)
        let fallbackMask = remActive .& (.!block8Mask)
        var result = SIMD2<Double>(repeating: 1.0)
        if any(block8Mask) {
            let eps = SIMD2<Double>(repeating: 1.0e-15)
            var active = block8Mask
            var ap = a.replacing(with: 1.0, where: .!block8Mask)
            let sx = x.replacing(with: 0.0, where: .!block8Mask)
            var term = (1.0 / ap).replacing(with: 0.0, where: .!active)
            var blockSum = term
            let x2 = sx * sx
            let x3 = x2 * sx
            let x4 = x2 * x2
            let x5 = x4 * sx
            let x6 = x4 * x2
            let x7 = x4 * x3
            let x8 = x4 * x4
            for _ in 0..<250 {
                let ap1 = ap + 1.0
                let ap2 = ap + 2.0
                let ap3 = ap + 3.0
                let ap4 = ap + 4.0
                let ap5 = ap + 5.0
                let ap6 = ap + 6.0
                let ap7 = ap + 7.0
                let ap8 = ap + 8.0
                let d78 = ap7 * ap8
                let d678 = ap6 * d78
                let d5678 = ap5 * d678
                let d34 = ap3 * ap4
                let d234 = ap2 * d34
                let d1234 = ap1 * d234
                let invD = 1.0 / (d1234 * d5678)
                let hiNum = (sx * d234 + x2 * d34 + x3 * ap4 + x4) * d5678
                let loNum = x5 * d678 + x6 * d78 + x7 * ap8 + x8
                let delta = term * (hiNum + loNum) * invD
                let nextTerm = term * x8 * invD
                blockSum += delta.replacing(with: 0.0, where: .!active)
                term = nextTerm.replacing(with: 0.0, where: .!active)
                ap = ap8
                let keepGoing =
                    (term .> blockSum * eps) .& ((.!isSmallFront) .| ((front * term) .> 1.0e-17))
                active = keepGoing
                if !any(active) { break }
            }
            let pVal = min(max(blockSum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
            result = result.replacing(with: 1.0 - pVal, where: block8Mask)
        }
        if _slowPath(any(fallbackMask)) {
            let sum = gammaSeriesSIMD2(x: x, a: a, active: fallbackMask)
            let pVal = min(max(sum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
            result = result.replacing(with: 1.0 - pVal, where: fallbackMask)
        }
        return result.replacing(with: 1.0, where: skip)
    }

    @inlinable
    static func gammaSeriesSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let eps = SIMD2<Double>(repeating: 1.0e-15)
        let block8Mask = initialActive .& (x .< 1.0e25) .& (a .< 1.0e25)
        let block4Mask = initialActive .& (.!block8Mask) .& (x .< 1.0e50) .& (a .< 1.0e50)
        let singleMask = initialActive .& (.!block8Mask) .& (.!block4Mask)
        var sum = SIMD2<Double>.zero

        if any(block8Mask) {
            var active = block8Mask
            var ap = a.replacing(with: 1.0, where: .!block8Mask)
            let sx = x.replacing(with: 0.0, where: .!block8Mask)
            var term = (1.0 / ap).replacing(with: 0.0, where: .!active)
            var blockSum = term
            let x2 = sx * sx
            let x3 = x2 * sx
            let x4 = x2 * x2
            let x5 = x4 * sx
            let x6 = x4 * x2
            let x7 = x4 * x3
            let x8 = x4 * x4
            for _ in 0..<250 {
                let ap1 = ap + 1.0
                let ap2 = ap + 2.0
                let ap3 = ap + 3.0
                let ap4 = ap + 4.0
                let ap5 = ap + 5.0
                let ap6 = ap + 6.0
                let ap7 = ap + 7.0
                let ap8 = ap + 8.0
                let d78 = ap7 * ap8
                let d678 = ap6 * d78
                let d5678 = ap5 * d678
                let d34 = ap3 * ap4
                let d234 = ap2 * d34
                let d1234 = ap1 * d234
                let invD = 1.0 / (d1234 * d5678)
                let hiNum = (sx * d234 + x2 * d34 + x3 * ap4 + x4) * d5678
                let loNum = x5 * d678 + x6 * d78 + x7 * ap8 + x8
                let delta = term * (hiNum + loNum) * invD
                let nextTerm = term * x8 * invD
                blockSum += delta.replacing(with: 0.0, where: .!active)
                term = nextTerm.replacing(with: 0.0, where: .!active)
                ap = ap8
                let keepGoing = term .> blockSum * eps
                active = keepGoing
                if !any(active) { break }
            }
            sum = sum.replacing(with: blockSum, where: block8Mask)
        }

        if any(block4Mask) {
            var active = block4Mask
            var ap = a.replacing(with: 1.0, where: .!block4Mask)
            let sx = x.replacing(with: 0.0, where: .!block4Mask)
            var term = (1.0 / ap).replacing(with: 0.0, where: .!active)
            var blockSum = term
            let x2 = sx * sx
            let x3 = x2 * sx
            let x4 = x2 * x2
            for _ in 0..<500 {
                let ap1 = ap + 1.0
                let ap2 = ap + 2.0
                let ap3 = ap + 3.0
                let ap4 = ap + 4.0
                let d34 = ap3 * ap4
                let d234 = ap2 * d34
                let invD = 1.0 / (ap1 * d234)
                let delta =
                    term
                    * (sx * d234 + x2 * d34 + x3 * ap4 + x4)
                    * invD
                let nextTerm = term * x4 * invD
                blockSum += delta.replacing(with: 0.0, where: .!active)
                term = nextTerm.replacing(with: 0.0, where: .!active)
                ap = ap4
                let keepGoing = term .> blockSum * eps
                active = keepGoing
                if !any(active) { break }
            }
            sum = sum.replacing(with: blockSum, where: block4Mask)
        }

        if any(singleMask) {
            var active = singleMask
            var ap = a.replacing(with: 1.0, where: .!singleMask)
            var term = (1.0 / ap).replacing(with: 0.0, where: .!active)
            var singleSum = term
            for _ in 0..<2000 {
                if !any(active) { break }
                ap += 1.0
                let nextTerm = (term * (x / ap)).replacing(with: 0.0, where: .!active)
                singleSum += nextTerm
                term = nextTerm
                let keepGoing = nextTerm .> singleSum * eps
                active = keepGoing
            }
            sum = sum.replacing(with: singleSum, where: singleMask)
        }
        return sum
    }

    @inlinable
    static func gammaContinuedFractionSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let fpMin = SIMD2<Double>(repeating: 1.0e-300)
        let sx = x.replacing(with: 2.0, where: .!initialActive)
        let sa = a.replacing(with: 1.0, where: .!initialActive)
        let eps = SIMD2<Double>(repeating: 1.0e-15)
        let block2Mask = initialActive .& (sx .< 1.0e50) .& (sa .< 1.0e50)
        let singleMask = initialActive .& (.!block2Mask)
        var result = SIMD2<Double>.zero
        if any(block2Mask) {
            var active = block2Mask
            var b = sx + 1.0 - sa
            var d = 1.0 / b.replacing(with: 1.0, where: abs(b) .< fpMin)
            var h = d
            var di = SIMD2<Double>.zero
            var w = d * d
            for _ in 1...1000 {
                let i1 = di + 1.0
                let i2 = di + 2.0
                di = i2
                let a1 = i1 * (sa - i1)
                let a2 = i2 * (sa - i2)
                let b1 = b + 2.0
                let b2 = b + 4.0
                b = b2
                let p1 = b1.addingProduct(a1, d)
                let q2 = a2.addingProduct(b2, p1)
                let invQ2 = 1.0 / q2
                let a1InvQ = a1 * invQ2
                let nextD = p1 * invQ2
                let dh12 = -(a1InvQ * b2) * w
                let nextH = h + dh12
                let nextW = (a1InvQ * (a2 * invQ2)) * w
                d = nextD
                w = nextW
                h = h.replacing(with: nextH, where: active)
                let thresh = abs(nextH) * eps
                active .&= (abs(dh12) .> thresh) .| (abs(nextW) .> thresh * abs(nextD))
                if !any(active) { break }
            }
            result = result.replacing(with: h, where: block2Mask)
        }
        if _slowPath(any(singleMask)) {
            var active = singleMask
            var b = sx + 1.0 - sa
            var d = 1.0 / b.replacing(with: 1.0, where: abs(b) .< fpMin)
            var deltaH = d
            var h = d
            var di = SIMD2<Double>.zero
            for _ in 1...2000 {
                di += 1.0
                let an = di * (sa - di)
                b += 2.0
                let denom = b + an * d
                let nextD = 1.0 / denom
                let nextDeltaH = (-an * d * nextD) * deltaH
                let nextH = h + nextDeltaH
                d = nextD
                deltaH = nextDeltaH
                h = h.replacing(with: nextH, where: active)
                active .&= abs(nextDeltaH) .> nextH * eps
                if !any(active) { break }
            }
            result = result.replacing(with: h, where: singleMask)
        }
        return result
    }

    // MARK: - Public API: regularizedLowerGammaInv, regularizedUpperGammaInv

    /// Evaluates the inverse regularized lower incomplete gamma function `P^-1(shape, p)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGammaInv(_ p: SIMD2<Double>, shape: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (p .>= 0.0) .& (p .<= 1.0) .& (shape .> 0.0) .& (shape .< .infinity)
        let isInterior = isValid .& (p .> 0.0) .& (p .< 1.0)
        if any(isInterior) {
            return regularizedGammaInvSIMD2(
                target: p, shape: shape, isValid: isValid, isInterior: isInterior, isUpper: false)
        }
        let res = SIMD2<Double>.zero.replacing(with: .infinity, where: isValid .& (p .== 1.0))
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates `P^-1(shape, p)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGammaInv(_ p: SIMD4<Double>, shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: regularizedLowerGammaInv(p.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedLowerGammaInv(p.highHalf, shape: shape.highHalf)
        )
    }

    /// Evaluates `P^-1(shape, p)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedLowerGammaInv(_ p: SIMD8<Double>, shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: regularizedLowerGammaInv(p.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedLowerGammaInv(p.highHalf, shape: shape.highHalf)
        )
    }

    /// Evaluates the inverse regularized upper incomplete gamma function `Q^-1(shape, q)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGammaInv(_ q: SIMD2<Double>, shape: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (q .>= 0.0) .& (q .<= 1.0) .& (shape .> 0.0) .& (shape .< .infinity)
        let isInterior = isValid .& (q .> 0.0) .& (q .< 1.0)
        if any(isInterior) {
            return regularizedGammaInvSIMD2(
                target: q, shape: shape, isValid: isValid, isInterior: isInterior, isUpper: true)
        }
        let res = SIMD2<Double>.zero.replacing(with: .infinity, where: isValid .& (q .== 0.0))
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates `Q^-1(shape, q)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGammaInv(_ q: SIMD4<Double>, shape: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: regularizedUpperGammaInv(q.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedUpperGammaInv(q.highHalf, shape: shape.highHalf)
        )
    }

    /// Evaluates `Q^-1(shape, q)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedUpperGammaInv(_ q: SIMD8<Double>, shape: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: regularizedUpperGammaInv(q.lowHalf, shape: shape.lowHalf),
            highHalf: regularizedUpperGammaInv(q.highHalf, shape: shape.highHalf)
        )
    }

    // MARK: - Core Inverse Kernels

    @inlinable
    @inline(__always)
    static func regularizedGammaInvSIMD2(
        target u: SIMD2<Double>,
        shape a: SIMD2<Double>,
        isValid: SIMDMask<SIMD2<Int64>>,
        isInterior: SIMDMask<SIMD2<Int64>>,
        isUpper: Bool
    ) -> SIMD2<Double> {
        let isZero = isValid .& (u .== 0.0)
        let isOne = isValid .& (u .== 1.0)
        let isExp = isInterior .& (a .== 1.0)
        let isHuge = isInterior .& (.!isExp) .& (a .>= 1.0e38)
        let active0 = isInterior .& (.!isExp) .& (.!isHuge)

        var res = SIMD2<Double>.zero
        if any(isExp) {
            let su = u.replacing(with: 0.5, where: .!isExp)
            let val = isUpper ? -log(su) : -log1p(-su)
            res = res.replacing(with: val, where: isExp)
        }
        if _slowPath(any(isHuge)) {
            res = res.replacing(with: a, where: isHuge)
        }
        if any(active0) {
            let tu = all(active0) ? u : u.replacing(with: SIMD2(u[1], u[0]), where: .!active0)
            let ta = all(active0) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!active0)
            let solved = solveGammaInvSIMD2(target: tu, a: ta, isUpper: isUpper, initialActive: active0)
            res = res.replacing(with: solved, where: active0)
        }

        res = res.replacing(with: isUpper ? .infinity : 0.0, where: isZero)
        res = res.replacing(with: isUpper ? 0.0 : .infinity, where: isOne)
        return res.replacing(with: .nan, where: .!isValid)
    }

    @inlinable
    @inline(__always)
    static func logGammaAPlus1SIMD2(_ a: SIMD2<Double>, cache: GammaShapeCache) -> SIMD2<Double> {
        let tiny = a .< 0.25
        let mid = (.!tiny) .& (a .< IncompleteGammaConstants.largeShapeBound.splat)
        let large = a .>= IncompleteGammaConstants.largeShapeBound.splat
        var out = SIMD2<Double>.zero
        if _slowPath(any(tiny)) {
            let sa = a.replacing(with: 0.1, where: .!tiny)
            out = out.replacing(with: sa * gammaLgamma1PlusAOverA(sa), where: tiny)
        }
        if any(mid) {
            out = out.replacing(with: cache.logGammaSmall + log(a), where: mid)
        }
        if any(large) {
            let sa = a.replacing(with: 12.0, where: .!large)
            let st = (sa + 0.5) * cache.lnA.hi - sa + MathConstants.halfLn2PiHi + cache.stirlingA
            out = out.replacing(with: st, where: large)
        }
        return out
    }

    @inlinable
    @inline(__always)
    static func gammaInvInitialGuessSIMD2(
        tailTarget: SIMD2<Double>,
        a: SIMD2<Double>,
        cache: GammaShapeCache,
        useUpperMask: SIMDMask<SIMD2<Int64>>,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> (guess: SIMD2<Double>, underflowed: SIMDMask<SIMD2<Int64>>) {
        let isLargeA = initialActive .& (a .>= IncompleteGammaConstants.largeShapeBound.splat)
        let smallLowerA = initialActive .& (.!useUpperMask) .& (a .< 1.0)
        let needZ = initialActive .& (.!smallLowerA)
        var z = SIMD2<Double>.zero
        if any(needZ) {
            let st =
                all(needZ)
                ? tailTarget : tailTarget.replacing(with: SIMD2(tailTarget[1], tailTarget[0]), where: .!needZ)
            let zMag = 1.4142135623730950488 * erfcinv(2.0 * min(st, SIMD2<Double>(repeating: 0.5)))
            z = zMag.replacing(with: -zMag, where: .!useUpperMask)
        }
        var x = SIMD2<Double>.zero
        var needLowerTail = smallLowerA
        let needWH = initialActive .& (.!isLargeA) .& (.!smallLowerA)
        if any(needWH) {
            let sa = a.replacing(with: 1.0, where: .!needWH)
            let d = 1.0 / (9.0 * sa)
            let w = 1.0 - d + z * d.squareRoot()
            let badW = .!(w .> 0.15) .| .!(w .< .infinity)
            let wh = (sa * w * w * w).replacing(with: max(SIMD2<Double>(repeating: 1.0e-12), sa * 0.01), where: badW)
            x = x.replacing(with: wh, where: needWH)
            needLowerTail .|= needWH .& (.!useUpperMask) .& (badW .| (sa .< 1.0) .| (tailTarget .< 1.0e-6))
        }
        if any(isLargeA) {
            let safeLargeA = a.replacing(with: 12.0, where: .!isLargeA)
            let sqrtA = safeLargeA.squareRoot()
            let invSqrtA = 1.0 / sqrtA
            let invA = invSqrtA * invSqrtA
            let (z2, z3) = (z * z, z * z * z)
            let (z4, z5) = (z2 * z2, z * z2 * z2)
            let cf0: SIMD2<Double> = safeLargeA + z * sqrtA + (z2 - 1.0) * (1.0 / 3.0)
            let cf1: SIMD2<Double> = (z3 - 7.0 * z) * (invSqrtA * (1.0 / 36.0))
            let cf2: SIMD2<Double> = (3.0 * z4 + 7.0 * z2 - 16.0) * (invA * (1.0 / 810.0))
            let cf3: SIMD2<Double> = (9.0 * z5 + 256.0 * z3 - 433.0 * z) * (invA * invSqrtA * (1.0 / 38_880.0))
            let cf = ((cf0 + cf1) - cf2) + cf3
            let validCF = (cf .> safeLargeA * 0.1) .& (cf .< .infinity)
            x = x.replacing(with: cf.replacing(with: safeLargeA * 0.1, where: .!validCF), where: isLargeA)
            needLowerTail .|= isLargeA .& (.!useUpperMask) .& (.!validCF)
        }
        let underflowed: SIMDMask<SIMD2<Int64>>
        if any(needLowerTail) {
            let lnX0 = (log(tailTarget) + logGammaAPlus1SIMD2(a, cache: cache)) / a
            let x0 = exp(lnX0)
            let isUnder = needLowerTail .& ((lnX0 .< -744.0) .| (x0 .== 0.0))
            underflowed = isUnder
            x = x.replacing(with: x0, where: needLowerTail .& (.!isUnder) .& (x0 .< .infinity))
        } else {
            underflowed = SIMDMask<SIMD2<Int64>>(repeating: false)
        }
        let smallUpperA = initialActive .& useUpperMask .& (a .< 1.0)
        var smallUpperUnder = SIMDMask<SIMD2<Int64>>(repeating: false)
        let tinyLargeX = smallUpperA .& (a .< 1.0e-10) .& (tailTarget .<= 0.25 * a)
        if _slowPath(any(smallUpperA)) {
            let sa = a.replacing(with: 1.0, where: .!smallUpperA)
            if any(tinyLargeX) {
                let t = -log(tailTarget.replacing(with: 1.0e-12, where: .!tinyLargeX) / sa)
                let xUp = max(SIMD2<Double>(repeating: 1.0), t - log(max(t, SIMD2<Double>(repeating: 1.0))))
                x = x.replacing(with: xUp, where: tinyLargeX)
            }
            let smallUpperSmallX = smallUpperA .& (.!tinyLargeX)
            if any(smallUpperSmallX) {
                let safeT = tailTarget.replacing(with: 0.5, where: .!smallUpperSmallX)
                let safeA = a.replacing(with: 1.0, where: .!smallUpperSmallX)
                let lnX0 = (log1p(-safeT) + logGammaAPlus1SIMD2(safeA, cache: cache)) / safeA
                let x0 = exp(lnX0)
                let isSmallUnder = smallUpperSmallX .& ((lnX0 .< -744.0) .| (x0 .== 0.0))
                smallUpperUnder = isSmallUnder
                let useEst = smallUpperSmallX .& (.!isSmallUnder) .& (lnX0 .< -2.0)
                x = x.replacing(with: x0, where: useEst)
            }
        }
        let needUpperTail =
            initialActive .& useUpperMask .& (tailTarget .< 1.0e-6) .& (a .< 12.0)
            .& (.!tinyLargeX) .& (.!smallUpperUnder)
            .& ((a .>= 1.0) .| (tailTarget .<= 0.25 * a))
        if _slowPath(any(needUpperTail)) {
            let sa = a.replacing(with: 1.0, where: .!needUpperTail)
            let t = -log(tailTarget.replacing(with: 1.0e-6, where: .!needUpperTail))
            let xUp = max(0.5 * t, t + (sa - 1.0) * log(t) - cache.logGammaSmall)
            x = x.replacing(with: xUp, where: needUpperTail .& (xUp .> 0.0) .& (xUp .< .infinity))
        }
        return (x, underflowed .| smallUpperUnder)
    }

    @inlinable
    static func solveGammaInvSIMD2(
        target rawTarget: SIMD2<Double>,
        a: SIMD2<Double>,
        isUpper: Bool,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let useUpperMask: SIMDMask<SIMD2<Int64>> = isUpper ? (rawTarget .<= 0.5) : (rawTarget .> 0.5)
        let tailTarget =
            isUpper
            ? rawTarget.replacing(with: 1.0 - rawTarget, where: .!useUpperMask)
            : rawTarget.replacing(with: 1.0 - rawTarget, where: useUpperMask)
        var savedX = SIMD2<Double>.zero
        var remInit = initialActive
        let fastSmallLower = remInit .& (.!useUpperMask) .& (a .< 0.05)
        if _slowPath(any(fastSmallLower)) {
            let exact = gammaSmallAExactSIMD2(
                a: a, tailTarget: tailTarget, useUpperMask: useUpperMask, active: fastSmallLower)
            savedX = savedX.replacing(with: exact.value, where: exact.mask)
            remInit .&= .!exact.mask
            if !any(remInit) { return savedX }
        }
        let ra = all(remInit) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!remInit)
        let rt =
            all(remInit)
            ? tailTarget : tailTarget.replacing(with: SIMD2(tailTarget[1], tailTarget[0]), where: .!remInit)
        let ru =
            all(remInit)
            ? useUpperMask : SIMDMask<SIMD2<Int64>>(repeating: remInit[0] ? useUpperMask[0] : useUpperMask[1])
        let workActive = SIMDMask<SIMD2<Int64>>(repeating: true)
        let cache = GammaShapeCache.make(shape: ra, active: workActive)
        let minSub = SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
        let (guess, underflowed) = gammaInvInitialGuessSIMD2(
            tailTarget: rt, a: ra, cache: cache, useUpperMask: ru, initialActive: workActive)
        var x = max(guess, minSub)
        let fTol = 2.0e-15 * min(ra, SIMD2<Double>(repeating: 1.0)) * rt
        var lo = SIMD2<Double>.zero
        var hi = SIMD2<Double>(repeating: .infinity)
        var prevSpan = hi
        var active = (.!underflowed) .& (ra .< 1.0e7)
        if _slowPath(any(underflowed)) {
            let (pMin, _) = gammaCDFAndFrontSIMD2(
                x: minSub, shape: ra, cache: cache, useUpper: ru, active: underflowed)
            let reallyZero = underflowed .& (pMin .>= rt).replacing(with: pMin .<= rt, where: ru)
            x = x.replacing(with: 0.0, where: reallyZero)
            let retry = underflowed .& (.!reallyZero)
            active .|= retry
            x = x.replacing(with: minSub, where: retry)
        }
        let tinyRatioUpper = active .& ru .& (ra .< 1.0e-10) .& (rt .> 0.25 * ra)
        if _slowPath(any(tinyRatioUpper)) {
            let solvedTiny = solveGammaUpperTinyRatioSIMD2(q: rt, a: ra, active: tinyRatioUpper)
            x = x.replacing(with: solvedTiny, where: tinyRatioUpper)
            active .&= .!tinyRatioUpper
        }
        let smallAExact = active .& (ra .< 0.25) .& (x .< 4.0e-18)
        if _slowPath(any(smallAExact)) {
            let exact = gammaSmallAExactSIMD2(a: ra, tailTarget: rt, useUpperMask: ru, active: smallAExact)
            x = x.replacing(with: exact.value, where: exact.mask)
            active .&= .!exact.mask
        }
        let logSpaceUpper = active .& ru .& (rt .< 1.0e-290) .& ((ra .>= 1.0e-10) .| (rt .<= 0.25 * ra))
        if _slowPath(any(logSpaceUpper)) {
            let solvedLog = solveGammaUpperLogSpaceSIMD2(q: rt, a: ra, xInit: x, cache: cache, active: logSpaceUpper)
            x = x.replacing(with: solvedLog, where: logSpaceUpper)
            active .&= .!logSpaceUpper
        }
        let logSpaceLower = active .& (.!ru) .& (rt .< 1.0e-290)
        if _slowPath(any(logSpaceLower)) {
            let solvedLog = solveGammaLowerLogSpaceSIMD2(p: rt, a: ra, xInit: x, cache: cache, active: logSpaceLower)
            x = x.replacing(with: solvedLog, where: logSpaceLower)
            active .&= .!logSpaceLower
        }
        for iter in 0..<64 {
            if !any(active) { break }
            let (cdf, front) = gammaCDFAndFrontSIMD2(x: x, shape: ra, cache: cache, useUpper: ru, active: active)
            let f = (cdf - rt).replacing(with: rt - cdf, where: ru)
            active .&= abs(f) .> fTol
            if !any(active) { break }
            lo = lo.replacing(with: x, where: active .& (f .< 0.0))
            hi = hi.replacing(with: x, where: active .& (f .>= 0.0))
            let span = hi - lo
            active .&= span .> 4.0e-15 * max(minSub, x)
            if !any(active) { break }
            let subX = x .< 1.0e-150
            let invX = 1.0 / x.replacing(with: 1.0, where: subX)
            var pdf = front * invX
            var dLogPdf = (ra - 1.0) * invX - 1.0
            var d2LogPdf = abs(ra - 1.0) * (invX * invX)
            if _slowPath(any(subX)) {
                pdf = pdf.replacing(with: front / x, where: subX)
                dLogPdf = dLogPdf.replacing(with: (ra - 1.0) / x - 1.0, where: subX)
                d2LogPdf = d2LogPdf.replacing(with: .infinity, where: subX)
            }
            let (next, halleyDone) = halleyBracketSIMD2(
                x: x, lo: lo, hi: hi, f: f, pdf: pdf, logPdfDeriv: (d1: dLogPdf, d2: d2LogPdf),
                prevSpan: prevSpan, iter: iter)
            prevSpan = span
            let stepDone = halleyDone .| (abs(next - x) .<= 4.0e-15 * max(minSub, x))
            x = x.replacing(with: next, where: active)
            active .&= .!stepDone
        }
        return all(remInit) ? x : savedX.replacing(with: x, where: remInit)
    }

    @usableFromInline
    @inline(never)
    static func gammaSmallAExactSIMD2(
        a: SIMD2<Double>,
        tailTarget: SIMD2<Double>,
        useUpperMask: SIMDMask<SIMD2<Int64>>,
        active smallAExact: SIMDMask<SIMD2<Int64>>
    ) -> (value: SIMD2<Double>, mask: SIMDMask<SIMD2<Int64>>) {
        let safeA = all(smallAExact) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!smallAExact)
        let safeT =
            all(smallAExact)
            ? tailTarget : tailTarget.replacing(with: SIMD2(tailTarget[1], tailTarget[0]), where: .!smallAExact)
        let safeUpper =
            all(smallAExact)
            ? useUpperMask : SIMDMask<SIMD2<Int64>>(repeating: smallAExact[0] ? useUpperMask[0] : useUpperMask[1])
        let (omHi, omLo) = twoDiff(SIMD2<Double>(repeating: 1.0), safeT)
        let lowerDD = SIMD2DD(hi: safeT, lo: .zero).replacing(
            with: SIMD2DD(hi: omHi, lo: omLo), where: safeUpper)
        let isSub = lowerDD.hi .< Double.leastNormalMagnitude
        let normDD = lowerDD.replacing(
            with: SIMD2DD(hi: lowerDD.hi * 0x1.0p512, lo: lowerDD.lo * 0x1.0p512), where: isSub)
        let ln2Exact = SIMD2DD(
            hi: SIMD2<Double>(repeating: 0x1.62e42fefa39efp-1),
            lo: SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-56)
        )
        let rawLn = SpecialMathHelpers.ddLogExact(normDD)
        let lnTargetDD = rawLn.replacing(
            with: SpecialMathHelpers.ddSub(rawLn, SIMD2DD(hi: 512.0 * ln2Exact.hi, lo: 512.0 * ln2Exact.lo)),
            where: isSub)
        let poly = gammaLgamma1PlusAOverA(safeA)
        let under = lnTargetDD.hi .< -746.0 * safeA
        let denA = safeA.replacing(with: 1.0, where: under)
        let lnX0DD = SpecialMathHelpers.ddAdd(
            SpecialMathHelpers.ddDiv(lnTargetDD.replacing(with: SIMD2DD(.zero), where: under), SIMD2DD(denA)),
            SIMD2DD(poly)
        ).replacing(with: SIMD2DD(SIMD2<Double>(repeating: -1000.0)), where: under)
        let takeExact = smallAExact .& (under .| (lnX0DD.hi .< -40.0))
        return (SpecialMathHelpers.expHiLo(lnX0DD).replacing(with: 0.0, where: under), takeExact)
    }

    @usableFromInline
    @inline(never)
    static func solveGammaUpperTinyRatioSIMD2(
        q: SIMD2<Double>,
        a: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let sub = max(q, a) .< 1.0e-150
        let sq = q.replacing(with: q * 0x1.0p500, where: sub)
        let saScaled = a.replacing(with: a * 0x1.0p500, where: sub)
        let rDD = SpecialMathHelpers.ddDiv(SIMD2DD(sq), SIMD2DD(saScaled))
        let sa = a.replacing(with: 1.0e-12, where: .!initialActive)
        let poly = gammaLgamma1PlusAOverA(sa)
        let gammaDD = SIMD2DD(
            hi: SIMD2<Double>(repeating: 0x1.2788cfc6fb619p-1),
            lo: SIMD2<Double>(repeating: -0x1.6cb90701fbfabp-58)
        )
        let polyRem = sa * (0.8224670334241025 - 0.40068563438413923 * sa)
        let u0DD = SpecialMathHelpers.ddSub(SpecialMathHelpers.ddAdd(rDD, gammaDD), SIMD2DD(polyRem))
        let minUDD = SIMD2DD(SIMD2<Double>(repeating: 0.01))
        var uDD = u0DD.replacing(with: minUDD, where: u0DD.hi .< 0.01)
        var active = initialActive .& (uDD.hi .<= 746.0)
        for _ in 0..<8 {
            if !any(active) { break }
            let suDD = uDD.replacing(with: SIMD2DD(SIMD2<Double>(repeating: 1.0)), where: .!active)
            let x = SpecialMathHelpers.expHiLo(SIMD2DD(hi: -suDD.hi, lo: -suDD.lo))
            let t = sa * (-suDD.hi - poly)
            let smallT = abs(t) .< 1.0e-2
            let safeT = t.replacing(with: 1.0, where: smallT)
            let emHi: SIMD2<Double> = (1.0 / 120.0) + t * ((1.0 / 720.0) + t * (1.0 / 5040.0))
            let emMid: SIMD2<Double> = (1.0 / 6.0) + t * ((1.0 / 24.0) + t * emHi)
            let em1m1Poly = t * (0.5 + t * emMid)
            let em1m1 = ((expm1(safeT) - safeT) / safeT).replacing(with: em1m1Poly, where: smallT)
            var term = SIMD2<Double>(repeating: 1.0)
            var sum = SIMD2<Double>.zero
            var serActive = active
            for k in 1...32 {
                if !any(serActive) { break }
                let dk = Double(k)
                term *= -x / dk
                let add = term / (sa + dk)
                sum += add.replacing(with: 0.0, where: .!serActive)
                serActive .&= abs(add) .> abs(sum) * 1.0e-16
            }
            let uPlusPolyDD = SpecialMathHelpers.ddAdd(SpecialMathHelpers.ddSub(suDD, gammaDD), SIMD2DD(polyRem))
            let scaledUDD = SpecialMathHelpers.ddAdd(
                uPlusPolyDD,
                SpecialMathHelpers.ddMul(uPlusPolyDD, SIMD2DD(em1m1))
            )
            let qOverADD = SpecialMathHelpers.ddSub(scaledUDD, SIMD2DD(exp(t) * sum))
            let gDD = SpecialMathHelpers.ddSub(qOverADD, rDD)
            let dg = exp(t - x)
            let step = (gDD.hi + gDD.lo) / dg
            let rawNext = SpecialMathHelpers.ddSub(suDD, SIMD2DD(step))
            let floorDD = SIMD2DD(SIMD2<Double>(repeating: 1.0e-15))
            let nextUDD = rawNext.replacing(with: floorDD, where: rawNext.hi .< 1.0e-15)
            uDD = uDD.replacing(with: nextUDD, where: active)
            active .&= (abs(step) .> 1.0e-16) .& (nextUDD.hi .<= 746.0)
        }
        return SpecialMathHelpers.expHiLo(SIMD2DD(hi: -uDD.hi, lo: -uDD.lo)).replacing(
            with: 0.0, where: uDD.hi .> 746.0)
    }

    @usableFromInline
    @inline(never)
    static func solveGammaLowerLogSpaceSIMD2(
        p: SIMD2<Double>,
        a: SIMD2<Double>,
        xInit: SIMD2<Double>,
        cache: GammaShapeCache,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let lnTargetDD = SpecialMathHelpers.logHiLo(p.replacing(with: 1.0e-300, where: .!initialActive))
        let sa = a.replacing(with: 1.0, where: .!initialActive)
        let isTiny = sa .< 1.0e-10
        let isSmall = (.!isTiny) .& (sa .< IncompleteGammaConstants.largeShapeBound.splat)
        let isLarge = (.!isTiny) .& (.!isSmall)
        let lgSmallDD =
            any(isSmall)
            ? SpecialMathHelpers.lgammaHiLo(
                sa.replacing(with: 1.0, where: .!isSmall),
                lgammaTable: Self.lgammaTablePointer.pointer)
            : SIMD2DD(.zero)
        let halfLn2PiDD = SIMD2DD(
            hi: SIMD2<Double>(repeating: MathConstants.halfLn2PiHi),
            lo: SIMD2<Double>(repeating: MathConstants.halfLn2PiLo)
        )
        let minSub = SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
        var x = max(min(xInit, sa + 1.0), minSub).replacing(with: 1.0, where: .!initialActive)
        var active = initialActive

        for _ in 0..<16 {
            if !any(active) { break }
            let sx = x.replacing(with: 1.0, where: .!active)
            let lnXDD = SpecialMathHelpers.logHiLo(sx)
            var lnFrontDD = SIMD2DD(.zero)
            if any(isLarge .& active) {
                let largeMask = isLarge .& active
                let arg = gammaLargeFrontArgSIMD2(x: sx, a: sa, cache: cache, laneMask: largeMask)
                let halfLnA = SIMD2DD(hi: 0.5 * cache.lnA.hi, lo: 0.5 * cache.lnA.lo)
                lnFrontDD = lnFrontDD.replacing(
                    with: SpecialMathHelpers.ddSub(SpecialMathHelpers.ddAdd(arg, halfLnA), halfLn2PiDD),
                    where: largeMask)
            }
            if _slowPath(any(isSmall)) {
                let aLnX = SpecialMathHelpers.ddMul(SIMD2DD(sa), lnXDD)
                lnFrontDD = lnFrontDD.replacing(
                    with: SpecialMathHelpers.ddSub(SpecialMathHelpers.ddSub(aLnX, SIMD2DD(sx)), lgSmallDD),
                    where: isSmall)
            }
            if _slowPath(any(isTiny)) {
                let lnA = SpecialMathHelpers.logHiLo(sa)
                let poly = gammaLgamma1PlusAOverA(sa)
                let aTerm = SpecialMathHelpers.ddMul(
                    SIMD2DD(sa), SpecialMathHelpers.ddSub(lnXDD, SIMD2DD(poly)))
                lnFrontDD = lnFrontDD.replacing(
                    with: SpecialMathHelpers.ddSub(SpecialMathHelpers.ddAdd(lnA, aTerm), SIMD2DD(sx)),
                    where: isTiny)
            }
            let s = gammaSeriesSIMD2(x: sx, a: sa, active: active)
            let lnPDD = SpecialMathHelpers.ddAdd(
                lnFrontDD, SpecialMathHelpers.logHiLo(max(s, SIMD2<Double>(repeating: 1.0e-300))))
            let fDD = SpecialMathHelpers.ddSub(lnPDD, lnTargetDD)
            let f = fDD.hi + fDD.lo
            let rawStep = -f * sx * s
            let maxStep = 0.5 * sx
            let step = min(max(rawStep, -maxStep), maxStep)
            let next = max(sx + step, minSub)
            x = x.replacing(with: next, where: active)
            active .&= (abs(step) .> 2.0e-15 * sx) .& (abs(f) .> 2.0e-15)
        }
        return x
    }

    @usableFromInline
    @inline(never)
    static func solveGammaUpperLogSpaceSIMD2(
        q: SIMD2<Double>,
        a: SIMD2<Double>,
        xInit: SIMD2<Double>,
        cache: GammaShapeCache,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let lnTargetDD = SpecialMathHelpers.logHiLo(q.replacing(with: 1.0e-300, where: .!initialActive))
        let sa = a.replacing(with: 1.0, where: .!initialActive)
        let isTiny = sa .< 1.0e-10
        let isSmall = (.!isTiny) .& (sa .< IncompleteGammaConstants.largeShapeBound.splat)
        let isLarge = (.!isTiny) .& (.!isSmall)
        let lgSmallDD =
            any(isSmall)
            ? SpecialMathHelpers.lgammaHiLo(
                sa.replacing(with: 1.0, where: .!isSmall),
                lgammaTable: Self.lgammaTablePointer.pointer)
            : SIMD2DD(.zero)
        let lnTargetEffDD =
            any(isTiny)
            ? lnTargetDD.replacing(
                with: SpecialMathHelpers.ddSub(lnTargetDD, SpecialMathHelpers.logHiLo(sa)),
                where: isTiny)
            : lnTargetDD
        let halfLn2PiDD = SIMD2DD(
            hi: SIMD2<Double>(repeating: MathConstants.halfLn2PiHi),
            lo: SIMD2<Double>(repeating: MathConstants.halfLn2PiLo)
        )
        var x = max(xInit, sa + 1.0).replacing(with: 700.0, where: .!initialActive)
        var active = initialActive

        for _ in 0..<16 {
            if !any(active) { break }
            let sx = x.replacing(with: 700.0, where: .!active)
            let lnXDD = SpecialMathHelpers.logHiLo(sx)
            var lnFrontDD = SIMD2DD(.zero)
            if any(isLarge .& active) {
                let largeMask = isLarge .& active
                let arg = gammaLargeFrontArgSIMD2(x: sx, a: sa, cache: cache, laneMask: largeMask)
                let halfLnA = SIMD2DD(hi: 0.5 * cache.lnA.hi, lo: 0.5 * cache.lnA.lo)
                lnFrontDD = lnFrontDD.replacing(
                    with: SpecialMathHelpers.ddSub(SpecialMathHelpers.ddAdd(arg, halfLnA), halfLn2PiDD),
                    where: largeMask)
            }
            if _slowPath(any(isSmall)) {
                let aLnX = SpecialMathHelpers.ddMul(SIMD2DD(sa), lnXDD)
                lnFrontDD = lnFrontDD.replacing(
                    with: SpecialMathHelpers.ddSub(SpecialMathHelpers.ddSub(aLnX, SIMD2DD(sx)), lgSmallDD),
                    where: isSmall)
            }
            if _slowPath(any(isTiny)) {
                let poly = gammaLgamma1PlusAOverA(sa)
                let aTerm = SpecialMathHelpers.ddMul(
                    SIMD2DD(sa), SpecialMathHelpers.ddSub(lnXDD, SIMD2DD(poly)))
                lnFrontDD = lnFrontDD.replacing(
                    with: SpecialMathHelpers.ddSub(aTerm, SIMD2DD(sx)),
                    where: isTiny)
            }
            let h = gammaContinuedFractionSIMD2(x: sx, a: sa, active: active)
            let lnQDD = SpecialMathHelpers.ddAdd(
                lnFrontDD, SpecialMathHelpers.logHiLo(max(h, SIMD2<Double>(repeating: 1.0e-300))))
            let fDD = SpecialMathHelpers.ddSub(lnQDD, lnTargetEffDD)
            let f = fDD.hi + fDD.lo
            let rawStep = f * sx * h
            let maxStep = 0.5 * sx
            let step = min(max(rawStep, -maxStep), maxStep)
            let next = sx + step
            x = x.replacing(with: next, where: active)
            active .&= (abs(step) .> 2.0e-15 * sx) .& (abs(f) .> 2.0e-15)
        }
        return x
    }

    @inlinable
    @inline(__always)
    static func halleyBracketSIMD2(
        x: SIMD2<Double>,
        lo: SIMD2<Double>,
        hi: SIMD2<Double>,
        f: SIMD2<Double>,
        pdf: SIMD2<Double>,
        logPdfDeriv: (d1: SIMD2<Double>, d2: SIMD2<Double>),
        prevSpan: SIMD2<Double>,
        iter: Int
    ) -> (next: SIMD2<Double>, converged: SIMDMask<SIMD2<Int64>>) {
        let hiInf = hi .== .infinity
        let geoMid = (lo * hi).squareRoot()
        let ariMid = 0.5 * (lo + hi)
        let finiteMid = ariMid.replacing(with: geoMid, where: (lo .> 0.0) .& (hi .> 100.0 * lo))
        let midpoint = finiteMid.replacing(with: x * 2.0, where: hiInf)

        let pdfPos = (pdf .> 0.0) .& (pdf .< .infinity)
        let safePdf = pdf.replacing(with: 1.0, where: .!pdfPos)
        let newton = f / safePdf
        let denom = 1.0 - 0.5 * newton * logPdfDeriv.d1
        let finiteDenom = (denom .> 0.5) .& (denom .< .infinity)
        let step = newton / denom.replacing(with: 1.0, where: .!finiteDenom)
        let cand = x - step

        let span = hi - lo
        let minSub = SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
        let stalled =
            if iter >= 4 {
                (.!hiInf) .& (prevSpan .< .infinity) .& (span .> 0.75 * prevSpan)
                    .& ((abs(step) .> 1.0e-6 * max(minSub, x)) .| (abs(step * logPdfDeriv.d1) .> 0.25))
            } else {
                SIMDMask<SIMD2<Int64>>(repeating: false)
            }
        let stepTiny =
            pdfPos
            .& (abs(step) .< .infinity)
            .& ((abs(newton) .<= 4.0e-15 * max(minSub, x))
                .| ((cand .== x) .& (abs(newton) .<= 0.5 * x)))
        let inBounds =
            (cand .> lo) .& (cand .< hi) .& pdfPos .& (.!stalled)
            .& (abs(step) .< .infinity)
        let accept = inBounds .| stepTiny
        let halleyEarly =
            inBounds
            .& (abs(step) .<= 1.0e-7 * max(minSub, x))
            .& (abs(step * logPdfDeriv.d1) .<= 1.0e-5)
            .& (step * step * logPdfDeriv.d2 .<= 1.0e-10)
        return (midpoint.replacing(with: cand, where: accept), stepTiny .| halleyEarly)
    }
}
