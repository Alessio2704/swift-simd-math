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
                    a.replacing(with: 1.0, where: .!isSmallA),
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
        let dx = x - a
        let largeA = (a .> 200.0) .& (dx * dx .< 20.0 * a)
        let midA = (a .> 20.0) .& (a .<= 200.0) .& (abs(dx) .< 0.38 * a)
        return active .& (largeA .| midA)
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
        let invA = 1.0 / a
        let sigma = (x - a) * invA
        let smallSigma = abs(sigma) .<= 0.25
        var phi = sigma - log1p(sigma)
        if any(smallSigma) {
            let v = sigma / (2.0 + sigma)
            let v2 = v * v
            let phiSmall = (sigma * v) - (2.0 * v * v2) * SpecialMathHelpers.logOddTailPoly(v2)
            phi = phi.replacing(with: phiSmall, where: smallSigma)
        }
        phi = max(phi, SIMD2<Double>.zero)
        var y = a * phi
        var expNegY = exp(-y)
        let needDD = (y .> 2.0) .| (abs(sigma) .> 0.25)
        if any(needDD) {
            let sx = x.replacing(with: 100.0, where: .!needDD)
            let sa = a.replacing(with: 100.0, where: .!needDD)
            let (dxHi, dxLo) = twoDiff(sx, sa)
            let dLog = SpecialMathHelpers.ddSub(SpecialMathHelpers.logHiLo(sx), SpecialMathHelpers.logHiLo(sa))
            let yDD = SpecialMathHelpers.ddSub(
                SIMD2DD(hi: dxHi, lo: dxLo),
                SpecialMathHelpers.ddMul(SIMD2DD(sa), dLog)
            )
            let ySafe = max(yDD.hi, SIMD2<Double>.zero)
            y = y.replacing(with: ySafe, where: needDD)
            phi = phi.replacing(with: ySafe * invA, where: needDD)
            expNegY = expNegY.replacing(
                with: SpecialMathHelpers.expHiLo(SIMD2DD(hi: -yDD.hi, lo: -yDD.lo)),
                where: needDD
            )
        }
        let isLt = x .< a
        let zMag = (2.0 * phi).squareRoot()
        let z = zMag.replacing(with: -zMag, where: isLt)
        let w = temmeAsymptoticW(z: z, invA: invA)

        let scale = expNegY * ((0.5 / Double.pi) * invA).squareRoot()
        let corr = (w * scale).replacing(with: -(w * scale), where: isLt)
        let raw = 0.5 * erfc(y.squareRoot()) + corr
        let folded = raw.replacing(with: 1.0 - raw, where: (x .>= a) .!= useUpper)
        return min(max(folded, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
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
        if all(isInterior) {
            let useTemme = gammaTemmeUseMask(x: x, shape: shape, active: isInterior)
            if all(useTemme) {
                return gammaTemmeLargeSIMD2(x: x, a: shape, useUpper: useUpperMask)
            }
            let cache = GammaShapeCache.make(shape: shape, active: isInterior)
            let (cdf, _) = gammaCDFAndFrontSIMD2(
                x: x, shape: shape, cache: cache,
                useUpper: useUpperMask, active: isInterior,
                checkTemme: any(useTemme)
            )
            return cdf
        }
        var res = SIMD2<Double>.zero
        let sx = x.replacing(with: 1.0, where: .!isInterior)
        let sa = shape.replacing(with: 1.0, where: .!isInterior)
        let useTemme = gammaTemmeUseMask(x: sx, shape: sa, active: isInterior)
        if all(useTemme) {
            return gammaTemmeLargeSIMD2(x: sx, a: sa, useUpper: useUpperMask)
        }
        let cache = GammaShapeCache.make(shape: sa, active: isInterior)
        let (cdf, _) = gammaCDFAndFrontSIMD2(
            x: sx, shape: sa, cache: cache,
            useUpper: useUpperMask, active: isInterior,
            checkTemme: any(useTemme)
        )
        res = res.replacing(with: cdf, where: isInterior)

        res = res.replacing(with: useUpper ? 1.0 : 0.0, where: isValid .& (x .<= 0.0))
        res = res.replacing(with: useUpper ? 0.0 : 1.0, where: isValid .& (x .== .infinity))
        return res.replacing(with: .nan, where: .!isValid)
    }

    @inlinable
    @inline(__always)
    static func gammaFrontSIMD2(
        x: SIMD2<Double>,
        shape a: SIMD2<Double>,
        cache: GammaShapeCache
    ) -> SIMD2<Double> {
        let isSmall = a .< IncompleteGammaConstants.largeShapeBound.splat
        if all(isSmall) {
            let lnX = SpecialMathHelpers.logHiLo(x)
            let (pHi, pErr) = twoProd(a, lnX.hi)
            let pLo = pErr.addingProduct(a, lnX.lo)
            let (sHi, sErr) = twoDiff(pHi, x)
            let (eHi, eErr) = twoDiff(sHi, cache.logGammaSmall)
            let (argHi, argLo) = twoSum(eHi, eErr + sErr + pLo)
            return SpecialMathHelpers.expHiLo(SIMD2DD(hi: argHi, lo: argLo))
        }
        let isLarge = .!isSmall
        if all(isLarge) {
            let (dxHi, dxLo) = twoDiff(x, a)
            let dx = SIMD2DD(hi: dxHi, lo: dxLo)
            let smallU = abs(dxHi) .<= 0.1 * a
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
            let largeU = .!smallU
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
            }
            return cache.sqrtAOver2Pi * SpecialMathHelpers.expHiLo(expArg)
        }
        var front = SIMD2<Double>.zero
        if any(isLarge) {
            let sa = a.replacing(with: 12.0, where: .!isLarge)
            let sx = x.replacing(with: 12.0, where: .!isLarge)
            let (dxHi, dxLo) = twoDiff(sx, sa)
            let dx = SIMD2DD(hi: dxHi, lo: dxLo)
            let smallU = isLarge .& (abs(dxHi) .<= 0.1 * sa)
            var expArg = SIMD2DD(.zero)
            if any(smallU) {
                let (denHi, denLo) = twoSum(sx, sa)
                let v = SpecialMathHelpers.ddDiv(dx, SIMD2DD(hi: denHi, lo: denLo))
                let v2 = v.hi * v.hi
                let tail = (2.0 * sa * v.hi * v2) * SpecialMathHelpers.logOddTailPoly(v2)
                let lead = SpecialMathHelpers.ddMul(SIMD2DD(hi: -dx.hi, lo: -dx.lo), v)
                let arg = SpecialMathHelpers.ddSub(
                    SpecialMathHelpers.ddAdd(lead, SIMD2DD(tail)),
                    SIMD2DD(cache.stirlingA)
                )
                expArg = expArg.replacing(with: arg, where: smallU)
            }
            let largeU = isLarge .& (.!smallU)
            if any(largeU) {
                let lnX = SpecialMathHelpers.logHiLo(sx)
                let (dlHi, dlErr) = twoDiff(lnX.hi, cache.lnA.hi)
                let dlLo = dlErr + (lnX.lo - cache.lnA.lo)
                let (pHi, pErr) = twoProd(sa, dlHi)
                let pLo = pErr.addingProduct(sa, dlLo)
                let (sHi, sErr) = twoDiff(pHi, dxHi)
                let (eHi, eErr) = twoDiff(sHi, cache.stirlingA)
                let (argHi, argLo) = twoSum(eHi, eErr + sErr + pLo - dxLo)
                expArg = expArg.replacing(with: SIMD2DD(hi: argHi, lo: argLo), where: largeU)
            }
            let val = cache.sqrtAOver2Pi * SpecialMathHelpers.expHiLo(expArg)
            front = front.replacing(with: val, where: isLarge)
        }
        if any(isSmall) {
            let sa = a.replacing(with: 1.0, where: isLarge)
            let sx = x.replacing(with: 1.0, where: isLarge)
            let lnX = SpecialMathHelpers.logHiLo(sx)
            let (pHi, pErr) = twoProd(sa, lnX.hi)
            let pLo = pErr.addingProduct(sa, lnX.lo)
            let (sHi, sErr) = twoDiff(pHi, sx)
            let (eHi, eErr) = twoDiff(sHi, cache.logGammaSmall)
            let (argHi, argLo) = twoSum(eHi, eErr + sErr + pLo)
            front = front.replacing(with: SpecialMathHelpers.expHiLo(SIMD2DD(hi: argHi, lo: argLo)), where: isSmall)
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
        let front = gammaFrontSIMD2(x: x, shape: shape, cache: cache)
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
        let smallUpper = useSeries .& useUpper .& (shape .< 0.25)
        if all(useSeries) {
            if all(smallUpper) {
                return (gammaUpperSmallShapeSIMD2(x: x, a: shape, active: smallUpper), front)
            }
            let base: SIMD2<Double>
            if all(useUpper), any((.!smallUpper) .& (front .< 0.001)) {
                base = gammaUpperSmallFrontSIMD2(x: x, a: shape, front: front, active: useSeries .& (.!smallUpper))
            } else {
                let sum = gammaSeriesSIMD2(x: x, a: shape, active: useSeries .& (.!smallUpper))
                let pVal = min(max(sum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
                base = pVal.replacing(with: 1.0 - pVal, where: useUpper)
            }
            if any(smallUpper) {
                return (
                    base.replacing(
                        with: gammaUpperSmallShapeSIMD2(x: x, a: shape, active: smallUpper), where: smallUpper), front
                )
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
            let safeX = x.replacing(with: 100.0, where: .!useTemme)
            let safeA = shape.replacing(with: 100.0, where: .!useTemme)
            let tVal = gammaTemmeLargeSIMD2(x: safeX, a: safeA, useUpper: useUpper)
            cdf = cdf.replacing(with: tVal, where: useTemme)
        }
        if any(useSeries) {
            let remSeries = useSeries .& (.!smallUpper)
            if any(remSeries) {
                if all(useUpper), any(remSeries .& (front .< 0.001)) {
                    cdf = cdf.replacing(
                        with: gammaUpperSmallFrontSIMD2(x: x, a: shape, front: front, active: remSeries),
                        where: remSeries)
                } else {
                    let sum = gammaSeriesSIMD2(x: x, a: shape, active: remSeries)
                    let pVal = min(max(sum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
                    let val = pVal.replacing(with: 1.0 - pVal, where: useUpper)
                    cdf = cdf.replacing(with: val, where: remSeries)
                }
            }
            if any(smallUpper) {
                cdf = cdf.replacing(
                    with: gammaUpperSmallShapeSIMD2(x: x, a: shape, active: smallUpper),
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

    @usableFromInline
    @inline(never)
    static func gammaUpperSmallShapeSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let sx = x.replacing(with: 0.5, where: .!initialActive)
        let sa = a.replacing(with: 0.1, where: .!initialActive)
        // Degree-12 Chebyshev polynomial for lgamma(1 + a) / a on (0, 0.25] (avoids 1 + a rounding).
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
        poly = hornerStep(poly, sa, -0.5772156649015329)
        let t = sa * (log(sx) - poly)
        let lead = -expm1(t)
        let xaOverG = exp(t)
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
        return min(max(q, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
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
        if all((x .< 1.0e25) .& (a .< 1.0e25)) {
            let eps = SIMD2<Double>(repeating: 1.0e-15)
            var active = remActive
            var ap = a.replacing(with: 1.0, where: .!remActive)
            let sx = x.replacing(with: 0.0, where: .!remActive)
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
            return (1.0 - pVal).replacing(with: 1.0, where: skip)
        }
        let sum = gammaSeriesSIMD2(x: x, a: a, active: remActive)
        let pVal = min(max(sum * front, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
        return (1.0 - pVal).replacing(with: 1.0, where: skip)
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
        var active = initialActive
        var b = sx + 1.0 - sa
        var d = 1.0 / b.replacing(with: 1.0, where: abs(b) .< fpMin)
        var deltaH = d
        var h = d
        var di = SIMD2<Double>.zero
        let eps = SIMD2<Double>(repeating: 1.0e-15)
        if all((sx .< 1.0e50) .& (sa .< 1.0e50)) {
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
            return h
        }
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
        return h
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
        let active0 = isInterior .& (.!isExp)

        var res = SIMD2<Double>.zero
        if any(isExp) {
            let su = u.replacing(with: 0.5, where: .!isExp)
            let val = isUpper ? -log(su) : -log1p(-su)
            res = res.replacing(with: val, where: isExp)
        }
        if any(active0) {
            let solved = solveGammaInvSIMD2(
                target: u.replacing(with: 0.5, where: .!active0),
                a: a.replacing(with: 1.0, where: .!active0),
                isUpper: isUpper,
                initialActive: active0
            )
            res = res.replacing(with: solved, where: active0)
        }

        res = res.replacing(with: isUpper ? .infinity : 0.0, where: isZero)
        res = res.replacing(with: isUpper ? 0.0 : .infinity, where: isOne)
        return res.replacing(with: .nan, where: .!isValid)
    }

    @inlinable
    static func solveGammaInvSIMD2(
        target rawTarget: SIMD2<Double>,
        a: SIMD2<Double>,
        isUpper: Bool,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let cache = GammaShapeCache.make(shape: a, active: initialActive)
        let isLargeA = initialActive .& (a .>= IncompleteGammaConstants.largeShapeBound.splat)
        let useUpperMask: SIMDMask<SIMD2<Int64>> =
            isUpper ? (rawTarget .<= 0.5) : (rawTarget .> 0.5)
        let tailTarget =
            isUpper
            ? rawTarget.replacing(with: 1.0 - rawTarget, where: .!useUpperMask)
            : rawTarget.replacing(with: 1.0 - rawTarget, where: useUpperMask)

        let clampedTail = min(
            max(tailTarget, SIMD2<Double>(repeating: 1.0e-300)),
            SIMD2<Double>(repeating: 0.5)
        )
        let zMag = 1.4142135623730950488 * erfcinv(2.0 * clampedTail)
        let z = zMag.replacing(with: -zMag, where: .!useUpperMask)

        var x = SIMD2<Double>.zero
        let needWH = initialActive .& (.!isLargeA)
        if any(needWH) {
            let sa = a.replacing(with: 1.0, where: .!needWH)
            let d = 1.0 / (9.0 * sa)
            let w = 1.0 - d + z * d.squareRoot()
            let badW = .!(w .> 0.1) .| .!(w .< .infinity)
            let wh = (sa * w * w * w).replacing(with: max(SIMD2<Double>(repeating: 1.0e-12), sa * 0.01), where: badW)
            x = x.replacing(with: wh, where: needWH)
        }
        if any(isLargeA) {
            let safeLargeA = a.replacing(with: 12.0, where: .!isLargeA)
            let sqrtA = safeLargeA.squareRoot()
            let invSqrtA = 1.0 / sqrtA
            let invA = invSqrtA * invSqrtA
            let z2 = z * z
            let z3 = z * z2
            let z4 = z2 * z2
            let z5 = z * z4
            let cf =
                safeLargeA
                + z * sqrtA
                + (z2 - 1.0) * (1.0 / 3.0)
                + (z3 - 7.0 * z) * (invSqrtA * (1.0 / 36.0))
                - (3.0 * z4 + 7.0 * z2 - 16.0) * (invA * (1.0 / 810.0))
                + (9.0 * z5 + 256.0 * z3 - 433.0 * z) * (invA * invSqrtA * (1.0 / 38_880.0))
            let validCF = (cf .> safeLargeA * 0.1) .& (cf .< .infinity)
            let safeCF = cf.replacing(with: safeLargeA * 0.1, where: .!validCF)
            x = x.replacing(with: safeCF, where: isLargeA)
        }
        let minPos = SIMD2<Double>(repeating: Double.leastNormalMagnitude)
        let pSmall = isUpper ? (1.0 - rawTarget) : rawTarget
        let needSubOne = initialActive .& (a .< 1.0) .& (pSmall .> 0.0) .& (pSmall .<= 0.6)
        if any(needSubOne) {
            let logGammaAPlus1 = cache.logGammaSmall + log(a)
            let safePSmall = max(pSmall, minPos)
            let xLt1Raw = exp((log(safePSmall) + logGammaAPlus1) / a)
            let xLt1 = xLt1Raw.replacing(with: minPos, where: (.!(xLt1Raw .< .infinity)) .| (xLt1Raw .<= 0.0))
            x = x.replacing(with: xLt1, where: needSubOne)
        }
        x = max(x, minPos)

        let aScale = min(a, SIMD2<Double>(repeating: 1.0))
        let fTol = 2.0e-15 * aScale * max(tailTarget, SIMD2<Double>(repeating: 1.0e-300))
        var lo = SIMD2<Double>.zero
        var hi = SIMD2<Double>(repeating: .infinity)
        var prevSpan = hi
        var active = initialActive

        for iter in 0..<64 {
            if !any(active) { break }
            let (cdf, front) = gammaCDFAndFrontSIMD2(
                x: x, shape: a, cache: cache, useUpper: useUpperMask, active: active)
            let f = (cdf - tailTarget).replacing(with: tailTarget - cdf, where: useUpperMask)
            active .&= abs(f) .> fTol
            if !any(active) { break }

            lo = lo.replacing(with: x, where: active .& (f .< 0.0))
            hi = hi.replacing(with: x, where: active .& (f .>= 0.0))
            let span = hi - lo
            active .&= span .> 4.0e-15 * max(minPos, x)
            if !any(active) { break }

            let invX = 1.0 / x
            let pdf = front * invX
            let dLogPdf = (a - 1.0) * invX - 1.0
            let (next, halleyDone) = halleyBracketSIMD2(
                x: x, lo: lo, hi: hi, f: f, pdf: pdf, dLogPdf: dLogPdf,
                prevSpan: prevSpan, iter: iter
            )
            prevSpan = span
            let stepDone = halleyDone .| (abs(next - x) .<= 4.0e-15 * max(minPos, x))
            x = x.replacing(with: next, where: active)
            active .&= .!stepDone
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
        dLogPdf: SIMD2<Double>,
        prevSpan: SIMD2<Double>,
        iter: Int
    ) -> (next: SIMD2<Double>, converged: SIMDMask<SIMD2<Int64>>) {
        let hiInf = hi .== .infinity
        let geoMid = (lo * hi).squareRoot()
        let ariMid = 0.5 * (lo + hi)
        let finiteMid = ariMid.replacing(with: geoMid, where: (lo .> 0.0) .& (hi .> 100.0 * lo))
        let midpoint = finiteMid.replacing(with: x * 2.0, where: hiInf)

        let safePdf = pdf.replacing(with: 1.0, where: pdf .<= 1.0e-300)
        let newton = f / safePdf
        let denom = 1.0 - 0.5 * newton * dLogPdf
        let step = newton / denom.replacing(with: 1.0, where: denom .<= 0.5)
        let cand = x - step

        let span = hi - lo
        let minPos = SIMD2<Double>(repeating: Double.leastNormalMagnitude)
        let stalled =
            if iter >= 4 {
                (.!hiInf) .& (prevSpan .< .infinity) .& (span .> 0.75 * prevSpan)
                    .& (abs(step) .> 1.0e-6 * max(minPos, x))
            } else {
                SIMDMask<SIMD2<Int64>>(repeating: false)
            }
        let inBounds = (cand .> lo) .& (cand .< hi) .& (pdf .> 1.0e-300) .& (.!stalled)
        let converged =
            inBounds
            .& (abs(step) .<= 1.0e-8 * max(minPos, x))
            .& (abs(step * dLogPdf) .<= 1.0e-6)
        return (midpoint.replacing(with: cand, where: inBounds), converged)
    }
}
