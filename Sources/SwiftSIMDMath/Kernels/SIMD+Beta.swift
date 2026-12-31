// MARK: - SIMD Beta Family: lbeta, regularizedIncompleteBeta (I_x), regularizedIncompleteBetaInv (I_p^-1)

@usableFromInline
package enum BetaConstants {
    /// Shape threshold switching `regularizedIncompleteBetaInv` and large-shape CF helpers (`min(a, b) >= 100`).
    @inlinable @inline(__always) package static var largeShapeBound: SIMDThreshold { SIMDThreshold(100.0) }
    /// Shape threshold switching `regularizedIncompleteBeta` CDF to the uniform asymptotic expansion near the mean (`min(a, b) >= 10_000`).
    @inlinable @inline(__always) package static var asymShapeBound: SIMDThreshold { SIMDThreshold(10_000.0) }
}

extension SpecialMathHelpers {
    @usableFromInline
    @inline(never)
    static func lbetaOneLargeCancellationHiLo(_ slo: SIMD2<Double>, _ shi: SIMD2<Double>) -> SIMD2DD {
        let (sumHi, sumLo) = SIMDMath.twoSum(shi, slo)
        let sumDD = SIMD2DD(hi: sumHi, lo: sumLo)
        let v = ddDiv(SIMD2DD(slo), ddAdd(SIMD2DD(shi), sumDD))
        let v2 = ddMul(v, v)
        let v2d = v2.hi
        var tailD = SIMD2<Double>(repeating: 1.0 / 25.0)
        tailD = SIMD2<Double>(repeating: 1.0 / 23.0).addingProduct(v2d, tailD)
        tailD = SIMD2<Double>(repeating: 1.0 / 21.0).addingProduct(v2d, tailD)
        tailD = SIMD2<Double>(repeating: 1.0 / 19.0).addingProduct(v2d, tailD)
        tailD = SIMD2<Double>(repeating: 1.0 / 17.0).addingProduct(v2d, tailD)
        let oddTail = ddOddRecipHorner(v2, tail: tailD)
        let tail1p = ddMul(SIMD2DD(hi: 2.0 * v.hi, lo: 2.0 * v.lo), ddMul(v2, oddTail))
        let halfLog1pR = ddAdd(v, SIMD2DD(hi: 0.5 * tail1p.hi, lo: 0.5 * tail1p.lo))
        let logDiff = ddAdd(ddMul(SIMD2DD(-slo), v), ddMul(SIMD2DD(shi), tail1p))
        let stirDiff = ddSub(ddStirlingRemainder(sumDD), ddStirlingRemainder(SIMD2DD(shi)))
        let lnSum = ddLogExact(sumDD)
        let negLgRatio = ddSub(
            ddSub(ddAdd(logDiff, ddMul(SIMD2DD(slo), lnSum)), ddSub(halfLog1pR, stirDiff)),
            ddLgammaShifted24(SIMD2DD(slo))
        )
        return SIMD2DD(hi: -negLgRatio.hi, lo: -negLgRatio.lo)
    }

    @usableFromInline
    @inline(never)
    static func lbetaSmallCancellationHiLo(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2DD {
        let (sHi, sLo) = SIMDMath.twoSum(a, b)
        let lgA = ddLgammaShifted24(SIMD2DD(a))
        let lgB = ddLgammaShifted24(SIMD2DD(b))
        let lgS = ddLgammaShifted24(SIMD2DD(hi: sHi, lo: sLo))
        return ddSub(ddAdd(lgA, lgB), lgS)
    }

    @usableFromInline
    @inline(never)
    static func lbetaPsiCorrection(_ sumHi: SIMD2<Double>, _ sumLo: SIMD2<Double>, lgSum: SIMD2DD) -> SIMD2DD {
        let active = sumLo .!= 0.0
        let s = sumHi.replacing(with: 1.0, where: .!active)
        let lo = sumLo.replacing(with: 0.0, where: .!active)
        let y = s + 2.0
        let invY = 1.0 / y
        let psi = SIMDMath.log(y) - 0.5 * invY - (1.0 / 12.0) * invY * invY - 1.0 / s - 1.0 / (s + 1.0)
        return ddAdd(lgSum, SIMD2DD(lo * psi))
    }

    /// Double-double `lbeta(a, b) = ln(Gamma(a) * Gamma(b) / Gamma(a + b))` for positive finite `a, b`.
    @inlinable
    @inline(__always)
    static func lbetaHiLo(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2DD {
        let threshold = GammaConstants.stirlingThreshold.splat
        let lo = SIMDMath.min(a, b)
        let hi = SIMDMath.max(a, b)
        if all(hi .< threshold) {
            let lgammaTable = SIMDMath.lgammaTablePointer.pointer
            let lgLo = lgammaSmallHiLo(lo, lgammaTable: lgammaTable)
            let lgHi = lgammaSmallHiLo(hi, lgammaTable: lgammaTable)
            let (sumHi, sumLo) = SIMDMath.twoSum(lo, hi)
            var lgSum = lgammaHiLo(sumHi, lgammaTable: lgammaTable)
            if _slowPath(any(sumLo .!= 0.0)) {
                lgSum = lbetaPsiCorrection(sumHi, sumLo, lgSum: lgSum)
            }
            let (abHi, abErr) = SIMDMath.twoSum(lgLo.hi, lgHi.hi)
            let (sHi, sErr) = SIMDMath.twoDiff(abHi, lgSum.hi)
            let (rHi, rLo) = SIMDMath.fastTwoSum(sHi, sErr + abErr + lgLo.lo + lgHi.lo - lgSum.lo)
            var res = SIMD2DD(hi: rHi, lo: rLo)
            let isOneOne = (lo .== 1.0) .& (hi .== 1.0)
            let nearZero = (SIMDMath.abs(res.hi) .< 0.025) .& (.!isOneOne)
            if any(nearZero) {
                let safeLo = lo.replacing(with: 2.0, where: .!nearZero)
                let safeHi = hi.replacing(with: 2.0, where: .!nearZero)
                res = res.replacing(with: lbetaSmallCancellationHiLo(safeLo, safeHi), where: nearZero)
            }
            return res.replacing(with: SIMD2DD(.zero), where: isOneOne)
        }
        if all(lo .>= threshold) {
            return lbetaBothLargeHiLo(lo, hi, logTable: SIMDMath.logTablePointer.pointer)
        }
        if all((hi .>= threshold) .& (lo .< threshold) .& (lo .<= 0.25 * hi)) {
            return lbetaOneLargeHiLo(
                lo, hi, lgammaTable: SIMDMath.lgammaTablePointer.pointer, logTable: SIMDMath.logTablePointer.pointer)
        }
        return lbetaMixedHiLo(
            lo, hi, lgammaTable: SIMDMath.lgammaTablePointer.pointer, logTable: SIMDMath.logTablePointer.pointer)
    }

    @usableFromInline
    @inline(never)
    static func lbetaMixedHiLo(
        _ lo: SIMD2<Double>, _ hi: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>, logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2DD {
        let threshold = GammaConstants.stirlingThreshold.splat
        let oneLarge = (lo .< threshold) .& (hi .>= threshold) .& (lo .<= 0.25 * hi)
        let bothLarge = (lo .>= threshold) .& (hi .>= threshold) .& (.!oneLarge)
        let direct = (.!oneLarge) .& (.!bothLarge)
        let flipLo = SIMD2(lo[1], lo[0])
        let flipHi = SIMD2(hi[1], hi[0])
        var res = SIMD2DD(.zero)
        if any(direct) {
            let a = lo.replacing(with: flipLo, where: .!direct)
            let b = hi.replacing(with: flipHi, where: .!direct)
            res = res.replacing(with: lbetaDirectHiLo(a, b, lgammaTable: lgammaTable), where: direct)
        }
        if any(oneLarge) {
            let a = lo.replacing(with: flipLo, where: .!oneLarge)
            let b = hi.replacing(with: flipHi, where: .!oneLarge)
            res = res.replacing(
                with: lbetaOneLargeHiLo(a, b, lgammaTable: lgammaTable, logTable: logTable), where: oneLarge)
        }
        if any(bothLarge) {
            let a = lo.replacing(with: flipLo, where: .!bothLarge)
            let b = hi.replacing(with: flipHi, where: .!bothLarge)
            res = res.replacing(with: lbetaBothLargeHiLo(a, b, logTable: logTable), where: bothLarge)
        }
        return res
    }

    @usableFromInline
    @inline(never)
    static func lbetaDirectHiLo(
        _ slo: SIMD2<Double>, _ shi: SIMD2<Double>, lgammaTable: UnsafePointer<LgammaTableEntry>
    ) -> SIMD2DD {
        let (sumHi, sumLo) = SIMDMath.twoSum(slo, shi)
        var lgSum = lgammaHiLo(sumHi, lgammaTable: lgammaTable)
        if _slowPath(any(sumLo .!= 0.0)) { lgSum = lbetaPsiCorrection(sumHi, sumLo, lgSum: lgSum) }
        let lgLo = lgammaHiLo(slo, lgammaTable: lgammaTable)
        let lgHi = lgammaHiLo(shi, lgammaTable: lgammaTable)
        let (abHi, abErr) = SIMDMath.twoSum(lgLo.hi, lgHi.hi)
        let (sHi, sErr) = SIMDMath.twoDiff(abHi, lgSum.hi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(sHi, sErr + abErr + lgLo.lo + lgHi.lo - lgSum.lo)
        var res = SIMD2DD(hi: rHi, lo: rLo)
        let isOneOne = (slo .== 1.0) .& (shi .== 1.0)
        let nearZero = (slo .< 24.0) .& (shi .< 24.0) .& (SIMDMath.abs(res.hi) .< 0.025) .& (.!isOneOne)
        if any(nearZero) {
            let sa = slo.replacing(with: 2.0, where: .!nearZero)
            let sb = shi.replacing(with: 2.0, where: .!nearZero)
            res = res.replacing(with: lbetaSmallCancellationHiLo(sa, sb), where: nearZero)
        }
        return res.replacing(with: SIMD2DD(.zero), where: isOneOne)
    }

    @usableFromInline
    @inline(never)
    static func lbetaOneLargeHiLo(
        _ slo: SIMD2<Double>, _ shi: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>, logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2DD {
        let hugeHi = shi .>= 0x1.0p500
        let safeHi = _slowPath(any(hugeHi)) ? shi.replacing(with: 16.0, where: hugeHi) : shi
        let (sumHi0, sumLo0) = SIMDMath.twoSum(safeHi, slo)
        let sumHi = _slowPath(any(hugeHi)) ? sumHi0.replacing(with: shi, where: hugeHi) : sumHi0
        let sumLo = _slowPath(any(hugeHi)) ? sumLo0.replacing(with: 0.0, where: hugeHi) : sumLo0
        let invSum = 1.0 / sumHi
        let vRaw = sterbenzDiv(slo, safeHi, sumHi0, sumLo0)
        let v = _slowPath(any(hugeHi)) ? vRaw.replacing(with: SIMD2DD(.zero), where: hugeHi) : vRaw
        let v2 = v.hi * v.hi
        let tail1p = 2.0 * v.hi * v2 * logOddTailPoly(v2)
        let stirRaw = stirlingSeriesFromInv(invSum) - stirlingSeries(safeHi)
        let stirDiff = _slowPath(any(hugeHi)) ? stirRaw.replacing(with: 0.0, where: hugeHi) : stirRaw
        let lnSum0 = logHiLoLarge(sumHi, table: logTable)
        let (pLnHi, pLnErr) = SIMDMath.twoProd(slo, lnSum0.hi)
        let pLnLo = pLnErr.addingProduct(slo, lnSum0.lo.addingProduct(sumLo, invSum))
        let (pVHi, pVErr) = SIMDMath.twoProd(slo, v.hi)
        let pVLo = pVErr.addingProduct(slo, v.lo)
        let lgSlo = lgammaSmallHiLo(slo, lgammaTable: lgammaTable)
        let (s0Hi, s0Err) = SIMDMath.twoDiff(lgSlo.hi, pLnHi)
        let (s1Hi, s1Err) = SIMDMath.twoSum(s0Hi, pVHi)
        let (s2Hi, s2Err) = SIMDMath.twoSum(s1Hi, v.hi)
        let (s3Hi, s3Err) = SIMDMath.twoSum(s2Hi, (0.5 - safeHi) * tail1p)
        let (rHi, rLo) = SIMDMath.fastTwoSum(
            s3Hi, s0Err + s1Err + s2Err + s3Err + lgSlo.lo - pLnLo + pVLo + v.lo - stirDiff)
        var res = SIMD2DD(hi: rHi, lo: rLo)
        let nearZero = SIMDMath.abs(res.hi) .< 0.025
        if _slowPath(any(nearZero)) {
            let nearSmall = nearZero .& (shi .< 24.0)
            let nearLarge = nearZero .& (shi .>= 24.0)
            if any(nearSmall) {
                let sLo = slo.replacing(with: 2.0, where: .!nearSmall)
                let sHi = shi.replacing(with: 24.0, where: .!nearSmall)
                res = res.replacing(with: lbetaSmallCancellationHiLo(sLo, sHi), where: nearSmall)
            }
            if any(nearLarge) {
                let sLo = slo.replacing(with: 1.0, where: .!nearLarge)
                let sHi = shi.replacing(with: 24.0, where: .!nearLarge)
                res = res.replacing(with: lbetaOneLargeCancellationHiLo(sLo, sHi), where: nearLarge)
            }
        }
        return res
    }

    @usableFromInline
    @inline(never)
    static func lbetaBothLargeHugeHiLo(
        _ sa: SIMD2<Double>, _ sb: SIMD2<Double>, logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2DD {
        let a4 = sa * 0.25
        let b4 = sb * 0.25
        let (sum4Hi, sum4Lo) = SIMDMath.twoSum(a4, b4)
        let invSum4 = 1.0 / sum4Hi
        let lnA4 = logHiLoLarge(a4, table: logTable)
        let lnSum40 = logHiLoLarge(sum4Hi, table: logTable)
        let (lnSum4Hi, lnSum4Lo) = (lnSum40.hi, lnSum40.lo.addingProduct(sum4Lo, invSum4))
        let smallMu = (4.0 * a4) .<= sum4Hi
        let (ln1mHi, ln1mLo, halfDiff): (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)
        if all(smallMu) {
            let v = sterbenzDiv(-a4, sum4Hi, b4, sum4Lo)
            let v2 = v.hi * v.hi
            let (tHi, tErr) = SIMDMath.fastTwoSum(2.0 * v.hi, 2.0 * v.hi * v2 * logOddTailPoly(v2))
            let (sHi, sLo) = SIMDMath.fastTwoSum(tHi, tErr + 2.0 * v.lo)
            (ln1mHi, ln1mLo, halfDiff) = (sHi, sLo, -lnA4.hi - sHi)
        } else {
            let lnB4 = logHiLoLarge(b4, table: logTable)
            let (dBHi, dBErr) = SIMDMath.twoDiff(lnB4.hi, lnSum4Hi)
            if !any(smallMu) {
                (ln1mHi, ln1mLo, halfDiff) = (dBHi, dBErr + (lnB4.lo - lnSum4Lo), (lnSum4Hi - lnA4.hi) - lnB4.hi)
            } else {
                let (dHi, dLo) = SIMDMath.fastTwoSum(dBHi, dBErr + (lnB4.lo - lnSum4Lo))
                let v = sterbenzDiv(
                    -a4.replacing(with: 1.0, where: .!smallMu),
                    sum4Hi.replacing(with: 1025.0, where: .!smallMu),
                    b4.replacing(with: 1024.0, where: .!smallMu),
                    sum4Lo.replacing(with: 0.0, where: .!smallMu))
                let v2 = v.hi * v.hi
                let (tHi, tErr) = SIMDMath.fastTwoSum(2.0 * v.hi, 2.0 * v.hi * v2 * logOddTailPoly(v2))
                let (sHi, sLo) = SIMDMath.fastTwoSum(tHi, tErr + 2.0 * v.lo)
                (ln1mHi, ln1mLo) = (dHi.replacing(with: sHi, where: smallMu), dLo.replacing(with: sLo, where: smallMu))
                halfDiff = ((lnSum4Hi - lnA4.hi) - lnB4.hi).replacing(with: -lnA4.hi - sHi, where: smallMu)
            }
        }
        let (dAHi, dAErr) = SIMDMath.twoDiff(lnA4.hi, lnSum4Hi)
        let dALo = dAErr + (lnA4.lo - lnSum4Lo)
        let (pAHi, pAErr) = SIMDMath.twoProd(sa, dAHi)
        let pALo = pAErr.addingProduct(sa, dALo)
        let (pBHi, pBErr) = SIMDMath.twoProd(sb, ln1mHi)
        let pBLo = pBErr.addingProduct(sb, ln1mLo)
        let (abHi, abErr) = SIMDMath.twoSum(pAHi, pBHi)
        let stirDiff = stirlingSeries(sa) + stirlingSeries(sb) - stirlingSeriesFromInv(invSum4 * 0.25)
        let halfLog = (MathConstants.halfLn2PiHi - MathConstants.ln2SplitHi) + 0.5 * halfDiff
        let (sHi, sErr) = SIMDMath.twoSum(abHi, halfLog)
        let (rHi, rLo) = SIMDMath.fastTwoSum(
            sHi, sErr + abErr + pALo + pBLo + stirDiff + (MathConstants.halfLn2PiLo - MathConstants.ln2SplitLo)
        )
        let ovf = .!(abHi .> -.infinity) .| .!(abHi .< .infinity)
        return SIMD2DD(hi: rHi, lo: rLo).replacing(with: SIMD2DD(SIMD2<Double>(repeating: -.infinity)), where: ovf)
    }

    @usableFromInline
    @inline(never)
    static func lbetaBothLargeHiLo(
        _ sa: SIMD2<Double>, _ sb: SIMD2<Double>, logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2DD {
        let isHuge = sb .>= 0x1.0p1020
        if _slowPath(all(isHuge)) {
            return lbetaBothLargeHugeHiLo(sa, sb, logTable: logTable)
        }
        let hasHuge = any(isHuge)
        let workA = _slowPath(hasHuge) ? sa.replacing(with: 16.0, where: isHuge) : sa
        let workB = _slowPath(hasHuge) ? sb.replacing(with: 16.0, where: isHuge) : sb
        let (sumHi, sumLo) = SIMDMath.twoSum(workA, workB)
        let invSum = 1.0 / sumHi
        let lnSa = logHiLoLarge(workA, table: logTable)
        let lnSum0 = logHiLoLarge(sumHi, table: logTable)
        let (lnSumHi, lnSumLo) = (lnSum0.hi, lnSum0.lo.addingProduct(sumLo, invSum))
        let smallMu = (4.0 * workA) .<= sumHi
        let (ln1mHi, ln1mLo, halfDiff): (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)
        if all(smallMu) {
            let v = sterbenzDiv(-workA, sumHi, workB, sumLo)
            let v2 = v.hi * v.hi
            let (tHi, tErr) = SIMDMath.fastTwoSum(2.0 * v.hi, 2.0 * v.hi * v2 * logOddTailPoly(v2))
            let (sHi, sLo) = SIMDMath.fastTwoSum(tHi, tErr + 2.0 * v.lo)
            (ln1mHi, ln1mLo, halfDiff) = (sHi, sLo, -lnSa.hi - sHi)
        } else {
            let lnSb = logHiLoLarge(workB, table: logTable)
            let (dBHi, dBErr) = SIMDMath.twoDiff(lnSb.hi, lnSumHi)
            if !any(smallMu) {
                (ln1mHi, ln1mLo, halfDiff) = (dBHi, dBErr + (lnSb.lo - lnSumLo), (lnSumHi - lnSa.hi) - lnSb.hi)
            } else {
                let (dHi, dLo) = SIMDMath.fastTwoSum(dBHi, dBErr + (lnSb.lo - lnSumLo))
                let vSa = -workA.replacing(with: 1.0, where: .!smallMu)
                let vSb = workB.replacing(with: 1024.0, where: .!smallMu)
                let vSumHi = sumHi.replacing(with: 1025.0, where: .!smallMu)
                let v = sterbenzDiv(vSa, vSumHi, vSb, sumLo.replacing(with: 0.0, where: .!smallMu))
                let v2 = v.hi * v.hi
                let (tHi, tErr) = SIMDMath.fastTwoSum(2.0 * v.hi, 2.0 * v.hi * v2 * logOddTailPoly(v2))
                let (sHi, sLo) = SIMDMath.fastTwoSum(tHi, tErr + 2.0 * v.lo)
                (ln1mHi, ln1mLo) = (dHi.replacing(with: sHi, where: smallMu), dLo.replacing(with: sLo, where: smallMu))
                halfDiff = ((lnSumHi - lnSa.hi) - lnSb.hi).replacing(with: -lnSa.hi - sHi, where: smallMu)
            }
        }
        let (dAHi, dAErr) = SIMDMath.twoDiff(lnSa.hi, lnSumHi)
        let dALo = dAErr + (lnSa.lo - lnSumLo)
        let (pAHi, pAErr) = SIMDMath.twoProd(workA, dAHi)
        let pALo = pAErr.addingProduct(workA, dALo)
        let (pBHi, pBErr) = SIMDMath.twoProd(workB, ln1mHi)
        let pBLo = pBErr.addingProduct(workB, ln1mLo)
        let (abHi, abErr) = SIMDMath.twoSum(pAHi, pBHi)
        let stirDiff = stirlingSeries(workA) + stirlingSeries(workB) - stirlingSeriesFromInv(invSum)
        let halfLog = MathConstants.halfLn2PiHi + 0.5 * halfDiff
        let (sHi, sErr) = SIMDMath.twoSum(abHi, halfLog)
        let (rHi, rLo) = SIMDMath.fastTwoSum(
            sHi, sErr + abErr + pALo + pBLo + stirDiff + MathConstants.halfLn2PiLo
        )
        let normalRes = SIMD2DD(hi: rHi, lo: rLo)
        if _slowPath(hasHuge) {
            let hugeRes = lbetaBothLargeHugeHiLo(
                sa.replacing(with: 16.0, where: .!isHuge),
                sb.replacing(with: 0x1.0p1020, where: .!isHuge),
                logTable: logTable)
            return normalRes.replacing(with: hugeRes, where: isHuge)
        }
        return normalRes
    }
}

extension SIMDMath {
    // MARK: - Public API: lbeta

    /// Evaluates IEEE-754 `lbeta(a, b) = ln(Gamma(a) * Gamma(b) / Gamma(a + b))` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func lbeta(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        if all((a .> 0.0) .& (a .< .infinity) .& (b .> 0.0) .& (b .< .infinity)) {
            return SpecialMathHelpers.lbetaHiLo(a, b).hi
        }
        return lbetaCold(a, b)
    }

    @usableFromInline
    @inline(never)
    static func lbetaCold(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (a .> 0.0) .& (b .> 0.0)
        let isInf = isValid .& ((a .== .infinity) .| (b .== .infinity))
        let isFinite = isValid .& (.!isInf)
        var res = SIMD2<Double>.zero

        if any(isFinite) {
            let sa = a.replacing(with: 2.0, where: .!isFinite)
            let sb = b.replacing(with: 2.0, where: .!isFinite)
            res = res.replacing(with: SpecialMathHelpers.lbetaHiLo(sa, sb).hi, where: isFinite)
        }

        res = res.replacing(with: -.infinity, where: isInf)
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates IEEE-754 `lbeta(a, b)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func lbeta(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        let allFinite = all((a .> 0.0) .& (a .< .infinity) .& (b .> 0.0) .& (b .< .infinity))
        if allFinite {
            let thr = GammaConstants.stirlingThreshold.value
            let lo = Self.min(a, b)
            let hi = Self.max(a, b)
            let r0 = hi[0] < thr ? 0 : (lo[0] < thr && lo[0] <= 0.25 * hi[0] ? 1 : 2)
            let r1 = hi[1] < thr ? 0 : (lo[1] < thr && lo[1] <= 0.25 * hi[1] ? 1 : 2)
            let r2 = hi[2] < thr ? 0 : (lo[2] < thr && lo[2] <= 0.25 * hi[2] ? 1 : 2)
            let r3 = hi[3] < thr ? 0 : (lo[3] < thr && lo[3] <= 0.25 * hi[3] ? 1 : 2)
            if r0 != r1, r2 != r3 {
                if r0 == r2 || r1 == r3 {
                    let p0 = SpecialMathHelpers.lbetaHiLo(SIMD2(a[0], a[2]), SIMD2(b[0], b[2])).hi
                    let p1 = SpecialMathHelpers.lbetaHiLo(SIMD2(a[1], a[3]), SIMD2(b[1], b[3])).hi
                    return SIMD4<Double>(p0[0], p1[0], p0[1], p1[1])
                }
                let p0 = SpecialMathHelpers.lbetaHiLo(SIMD2(a[0], a[3]), SIMD2(b[0], b[3])).hi
                let p1 = SpecialMathHelpers.lbetaHiLo(SIMD2(a[1], a[2]), SIMD2(b[1], b[2])).hi
                return SIMD4<Double>(p0[0], p1[0], p1[1], p0[1])
            }
        }
        return SIMD4<Double>(lowHalf: lbeta(a.lowHalf, b.lowHalf), highHalf: lbeta(a.highHalf, b.highHalf))
    }

    /// Evaluates IEEE-754 `lbeta(a, b)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func lbeta(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: lbeta(a.lowHalf, b.lowHalf), highHalf: lbeta(a.highHalf, b.highHalf))
    }

    // MARK: - Public API: regularizedIncompleteBeta, regularizedIncompleteBetaInv

    /// Evaluates the regularized incomplete beta function `I_x(a, b)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBeta(
        _ x: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>
    ) -> SIMD2<Double> {
        let isValid = (x .== x) .& (a .> 0.0) .& (a .< .infinity) .& (b .> 0.0) .& (b .< .infinity)
        let isInterior = isValid .& (x .> 0.0) .& (x .< 1.0)
        let isA1 = isInterior .& (a .== 1.0)
        let isB1 = isInterior .& (.!isA1) .& (b .== 1.0)
        let remInterior = isInterior .& (.!isA1) .& (.!isB1)
        if all(isA1) {
            return (-expm1(b * log1p(-x))).replacing(with: x, where: b .== 1.0)
        }
        if all(isB1) {
            return pow(x, a)
        }
        var res = SIMD2<Double>.zero

        if any(isA1) {
            let sx = x.replacing(with: 0.5, where: .!isA1)
            let sb = b.replacing(with: 1.0, where: .!isA1)
            let val = (-expm1(sb * log1p(-sx))).replacing(with: sx, where: sb .== 1.0)
            res = res.replacing(with: val, where: isA1)
        }
        if any(isB1) {
            let sx = x.replacing(with: 0.5, where: .!isB1)
            let sa = a.replacing(with: 1.0, where: .!isB1)
            res = res.replacing(with: pow(sx, sa), where: isB1)
        }
        if any(remInterior) {
            let sx = all(remInterior) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!remInterior)
            let sa = all(remInterior) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!remInterior)
            let sb = all(remInterior) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!remInterior)
            var giantHandled = SIMDMask<SIMD2<Int64>>(repeating: false)
            if _slowPath(any(remInterior .& (max(sa, sb) .>= 1.0e8))) {
                let giant = betaGiantShapeSIMD2(x: sx, a: sa, b: sb, active: remInterior)
                res = res.replacing(with: giant.res, where: giant.handled)
                giantHandled = giant.handled
            }
            let rem = remInterior .& (.!giantHandled)
            let isTiny = rem .& (min(sa, sb) .< 0.05)
            let isStd = rem .& (.!isTiny)
            if _slowPath(any(isTiny)) {
                let tx = sx.replacing(with: 0.5, where: .!isTiny)
                let ta = sa.replacing(with: 1.0e-12, where: .!isTiny)
                let tb = sb.replacing(with: 2.0, where: .!isTiny)
                res = res.replacing(
                    with: betaTinyShapeSIMD2(x: tx, oneMinusX: 1.0 - tx, a: ta, b: tb, active: isTiny), where: isTiny)
            }
            if any(isStd) {
                let mx = all(isStd) ? sx : sx.replacing(with: 0.5, where: .!isStd)
                let ma = all(isStd) ? sa : sa.replacing(with: 2.0, where: .!isStd)
                let mb = all(isStd) ? sb : sb.replacing(with: 2.0, where: .!isStd)
                let skipLogBeta = isStd .& (min(ma, mb) .>= 8.0) .& (max(ma, mb) .>= 256.0)
                let logBeta: SIMD2DD
                if all(skipLogBeta) {
                    logBeta = SIMD2DD(.zero)
                } else if any(skipLogBeta) {
                    let la = ma.replacing(with: SIMD2(ma[1], ma[0]), where: skipLogBeta)
                    let lb = mb.replacing(with: SIMD2(mb[1], mb[0]), where: skipLogBeta)
                    logBeta = SpecialMathHelpers.lbetaHiLo(la, lb)
                } else {
                    logBeta = SpecialMathHelpers.lbetaHiLo(ma, mb)
                }
                let (cdf, _) = betaCDFAndFrontSIMD2(
                    x: mx, oneMinusX: 1.0 - mx, alpha: ma, beta: mb, logBeta: logBeta,
                    useUpper: SIMDMask<SIMD2<Int64>>(repeating: false), active: isStd
                )
                res = res.replacing(with: cdf, where: isStd)
            }
        }

        res = res.replacing(with: 0.0, where: isValid .& (x .<= 0.0))
        res = res.replacing(with: 1.0, where: isValid .& (x .>= 1.0))
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates `I_x(a, b)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBeta(
        _ x: SIMD4<Double>, a: SIMD4<Double>, b: SIMD4<Double>
    ) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: regularizedIncompleteBeta(x.lowHalf, a: a.lowHalf, b: b.lowHalf),
            highHalf: regularizedIncompleteBeta(x.highHalf, a: a.highHalf, b: b.highHalf)
        )
    }

    /// Evaluates `I_x(a, b)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBeta(
        _ x: SIMD8<Double>, a: SIMD8<Double>, b: SIMD8<Double>
    ) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: regularizedIncompleteBeta(x.lowHalf, a: a.lowHalf, b: b.lowHalf),
            highHalf: regularizedIncompleteBeta(x.highHalf, a: a.highHalf, b: b.highHalf)
        )
    }

    // MARK: - Core Beta Helpers

    /// Overflow-safe mean `a / (a + b)` for positive finite `a, b`.
    @inlinable
    @inline(__always)
    static func betaMeanSIMD2(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        let big = (a .>= 0x1.0p1020) .| (b .>= 0x1.0p1020)
        let sa = _slowPath(any(big)) ? a.replacing(with: a * 0.25, where: big) : a
        let sb = _slowPath(any(big)) ? b.replacing(with: b * 0.25, where: big) : b
        return sa / (sa + sb)
    }

    @inlinable
    @inline(__always)
    static func betaUseAsymMask(
        x: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>, active: SIMDMask<SIMD2<Int64>>
    ) -> SIMDMask<SIMD2<Int64>> {
        let sMin = min(a, b)
        let cand = active .& (sMin .>= BetaConstants.asymShapeBound.splat)
        if _fastPath(!any(cand)) { return cand }
        let p0 = betaMeanSIMD2(a, b)
        let minP = min(p0, 1.0 - p0)
        let dx = abs(x - p0)
        return cand .& (dx .<= 0.25 * minP) .& (sMin * dx * dx .<= 9.0 * minP * minP * (1.0 - minP))
    }

    /// Cold-path handler for giant-shape (`>= 1e8`) step and Poisson limits of `I_x(a, b)`.
    @usableFromInline
    @inline(never)
    static func betaGiantShapeSIMD2(
        x sx: SIMD2<Double>, a sa: SIMD2<Double>, b sb: SIMD2<Double>, active: SIMDMask<SIMD2<Int64>>
    ) -> (res: SIMD2<Double>, handled: SIMDMask<SIMD2<Int64>>) {
        let isHuge = active .& (min(sa, sb) .>= 1.0e38)
        let safeSa = sa.replacing(with: 1.0, where: isHuge)
        let safeSb = sb.replacing(with: 1.0, where: isHuge)
        let isPoissonB =
            active .& (.!isHuge) .& (sb .>= 1.0e8)
            .& ((sb .>= 1.0e38)
                .| ((safeSa .< 1.0e38)
                    .& (max(safeSa, SIMD2<Double>(repeating: 1.0)) * safeSa.squareRoot() .< 1.0e-7 * sb)
                    .& (abs(safeSa - 1.0) * sx * sx .< 1.0e-14)))
        let isPoissonA =
            active .& (.!isHuge) .& (.!isPoissonB) .& (sa .>= 1.0e8)
            .& ((sa .>= 1.0e38)
                .| ((safeSb .< 1.0e38)
                    .& (max(safeSb, SIMD2<Double>(repeating: 1.0)) * safeSb.squareRoot() .< 1.0e-7 * sa)
                    .& (abs(safeSb - 1.0) * (1.0 - sx) * (1.0 - sx) .< 1.0e-14)))
        var res = SIMD2<Double>.zero
        if any(isHuge) {
            let lhs = sx * sb
            let rhs = (1.0 - sx) * sa
            let step = SIMD2<Double>.zero
                .replacing(with: 0.5, where: lhs .== rhs)
                .replacing(with: 1.0, where: lhs .> rhs)
            res = res.replacing(with: step, where: isHuge)
        }
        if any(isPoissonB) {
            res = res.replacing(
                with: betaPoissonBranchSIMD2(x: sx, shape: sa, big: sb, useUpper: false, active: isPoissonB),
                where: isPoissonB)
        }
        if any(isPoissonA) {
            res = res.replacing(
                with: betaPoissonBranchSIMD2(x: sx, shape: sb, big: sa, useUpper: true, active: isPoissonA),
                where: isPoissonA)
        }
        return (res, isHuge .| isPoissonB .| isPoissonA)
    }

    /// Evaluates `P(shape, uDD)` or `Q(shape, uDD)` with double-double `uDD` via 1st-order `front` correction.
    @usableFromInline
    @inline(never)
    static func betaPoissonBranchSIMD2(
        x: SIMD2<Double>,
        shape: SIMD2<Double>,
        big: SIMD2<Double>,
        useUpper: Bool,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let px = x.replacing(with: 0.5, where: .!active)
        let ps = shape.replacing(with: 1.0, where: .!active)
        let pb = big.replacing(with: 1.0e8, where: .!active)
        let (scHi, scLo) = twoSum(pb, 0.5 * (ps - 1.0))
        let logArgDD =
            useUpper
            ? SpecialMathHelpers.logHiLo(px).replacing(
                with: SpecialMathHelpers.log1pNegHiLo((1.0 - px).replacing(with: 0.1, where: px .< 0.75)),
                where: px .>= 0.75)
            : SpecialMathHelpers.logHiLo(1.0 - px).replacing(
                with: SpecialMathHelpers.log1pNegHiLo(px.replacing(with: 0.1, where: px .> 0.25)),
                where: px .<= 0.25)
        let negLogDD = SIMD2DD(hi: -logArgDD.hi, lo: -logArgDD.lo)
        let ovf = .!(scHi * negLogDD.hi .< .infinity)
        let subU = active .& (negLogDD.hi .> 0.0) .& (.!ovf) .& (scHi * negLogDD.hi .< Double.leastNormalMagnitude)
        let remActive = active .& (.!subU)
        var res = SIMD2<Double>.zero
        if any(remActive) {
            let uDD = SpecialMathHelpers.ddMul(SIMD2DD(hi: scHi, lo: scLo), negLogDD)
                .replacing(with: SIMD2DD(SIMD2<Double>(repeating: .infinity)), where: ovf)
            res = betaPoissonGammaSIMD2(uDD: uDD, shape: ps, useUpper: useUpper, active: remActive)
        }
        if _slowPath(any(subU)) {
            let safeSc = scHi.replacing(with: 1.0, where: .!subU)
            let safeNL = negLogDD.hi.replacing(with: 1.0, where: .!subU)
            let lnScDD = SpecialMathHelpers.ddAdd(
                SpecialMathHelpers.logHiLo(safeSc),
                SIMD2DD(scLo.replacing(with: 0.0, where: .!subU) / safeSc))
            let lnNLDD = SpecialMathHelpers.ddAdd(
                SpecialMathHelpers.logHiLo(safeNL),
                SIMD2DD(negLogDD.lo.replacing(with: 0.0, where: .!subU) / safeNL))
            let lnUDD = SpecialMathHelpers.ddAdd(lnScDD, lnNLDD)
            let smallS = ps .<= 0.25
            let tDD: SIMD2DD
            if all(smallS) {
                let poly = gammaLgamma1PlusAOverA(ps)
                tDD = SpecialMathHelpers.ddMul(SIMD2DD(ps), SpecialMathHelpers.ddSub(lnUDD, SIMD2DD(poly)))
            } else {
                let lg1p = SpecialMathHelpers.lgammaHiLo(
                    ps.replacing(with: 1.0, where: smallS) + 1.0,
                    lgammaTable: lgammaTablePointer.pointer)
                var merged = SpecialMathHelpers.ddSub(SpecialMathHelpers.ddMul(SIMD2DD(ps), lnUDD), lg1p)
                if any(smallS) {
                    let sSmall = ps.replacing(with: 0.1, where: .!smallS)
                    let poly = gammaLgamma1PlusAOverA(sSmall)
                    let tSmall = SpecialMathHelpers.ddMul(
                        SIMD2DD(sSmall), SpecialMathHelpers.ddSub(lnUDD, SIMD2DD(poly)))
                    merged = merged.replacing(with: tSmall, where: smallS)
                }
                tDD = merged
            }
            let under = tDD.hi .< -760.0
            let safeT = tDD.replacing(with: SIMD2DD(.zero), where: under)
            let val: SIMD2<Double>
            if useUpper {
                val = (-expm1(safeT.hi) - exp(safeT.hi) * safeT.lo).replacing(with: 1.0, where: under)
            } else {
                val = SpecialMathHelpers.expHiLo(safeT).replacing(with: 0.0, where: under)
            }
            res = res.replacing(with: min(max(val, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0)), where: subU)
        }
        return res
    }

    @usableFromInline
    @inline(never)
    static func betaPoissonGammaSIMD2(
        uDD: SIMD2DD,
        shape: SIMD2<Double>,
        useUpper: Bool,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let uHi = uDD.hi
        let interior = active .& (uHi .> 0.0) .& (uHi .< .infinity)
        var res = SIMD2<Double>.zero.replacing(
            with: 1.0, where: active .& (useUpper ? (uHi .<= 0.0) : (uHi .>= .infinity)))
        if any(interior) {
            let safeU = uHi.replacing(with: 1.0, where: .!interior)
            let safeS = shape.replacing(with: 1.0, where: .!interior)
            let cache = GammaShapeCache.make(shape: safeS, active: interior)
            let (cdf, front) = gammaCDFAndFrontSIMD2(
                x: safeU,
                shape: safeS,
                cache: cache,
                useUpper: SIMDMask<SIMD2<Int64>>(repeating: useUpper),
                active: interior
            )
            let rawDelta = (front / safeU) * uDD.lo
            let delta = rawDelta.replacing(with: 0.0, where: .!(abs(rawDelta) .< .infinity))
            let corr = useUpper ? (cdf - delta) : (cdf + delta)
            res = res.replacing(
                with: min(max(corr, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0)),
                where: interior)
        }
        return res
    }

    /// Digamma function `psi(x)` for positive finite `x` to full binary64 precision.
    @inlinable
    @inline(__always)
    static func digammaSIMD2(_ x: SIMD2<Double>) -> SIMD2<Double> {
        var r = x
        var acc = SIMD2<Double>.zero
        if any(r .< 14.0) {
            for _ in 0..<14 {
                let need = r .< 14.0
                if !any(need) { break }
                acc = acc.replacing(with: acc - 1.0 / r, where: need)
                r = r.replacing(with: r + 1.0, where: need)
            }
        }
        let inv = 1.0 / r
        let inv2 = inv * inv
        let pHi: SIMD2<Double> = (1.0 / 132.0) - inv2 * (691.0 / 32_760.0)
        let pMid: SIMD2<Double> = (1.0 / 252.0) - inv2 * ((1.0 / 240.0) - inv2 * pHi)
        let pLo: SIMD2<Double> = (1.0 / 12.0) - inv2 * ((1.0 / 120.0) - inv2 * pMid)
        let asym = log(r) - 0.5 * inv - inv2 * pLo
        return acc + asym
    }

    /// Cancellation-free `lgamma(1 + a) + lgamma(b) - lgamma(a + b)` for `a < 1e-3, b >= 1e-3`.
    @inlinable
    @inline(__always)
    static func betaLnABTinySIMD2(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        let lg1A = a * gammaLgamma1PlusAOverA(a)
        let bigB = b .>= 0x1.0p500
        if all(bigB) {
            return lg1A - a * log(b)
        }
        var z = b.replacing(with: 16.0, where: bigB)
        var acc = SIMD2<Double>.zero
        if any(z .< 16.0) {
            for _ in 0..<16 {
                let need = z .< 16.0
                if !any(need) { break }
                acc = acc.replacing(with: acc + log1p(a / z), where: need)
                z = z.replacing(with: z + 1.0, where: need)
            }
        }
        let v = a / (2.0 * z + a)
        let v2 = v * v
        let aMinusLog =
            v * (1.0 - a)
            - (2.0 * v * v2 * SpecialMathHelpers.logOddTailPoly(v2)) * (z + a - 0.5)
        let zp = z + a
        let r = 1.0 / z
        let rp = 1.0 / zp
        let dr = a * r * rp
        let r2 = r * r
        let rp2 = rp * rp
        let rrp = r * rp
        let s2 = r2 + rrp + rp2
        let rrp2 = rrp * rrp
        let rrp3 = rrp2 * rrp
        let rrp4 = rrp2 * rrp2
        let rrp5 = rrp4 * rrp
        let d1 = (1.0 / 12.0) * dr
        let d3 = (-1.0 / 360.0) * dr * s2
        let d5 = (1.0 / 1260.0) * dr * ((r2 + rp2) * s2 - rrp2)
        let d7 = (-7.0 / 1680.0) * dr * rrp3
        let d9 = (9.0 / 1188.0) * dr * rrp4
        let d11 = (-691.0 * 11.0 / 360_360.0) * dr * rrp5
        let stirDiff = d1 + d3 + d5 + d7 + d9 + d11
        let lgDiff = (-a * log(z) + aMinusLog + stirDiff + acc)
            .replacing(with: -a * log(b), where: bigB)
        return lg1A + lgDiff
    }

    @inlinable
    @inline(__always)
    static func betaScaleExpMulSIMD2(
        _ argDD: SIMD2DD, cf: SIMD2<Double>, active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let subFront = active .& (argDD.hi .< -700.0)
        var raw = SIMD2<Double>.zero
        let normalFront = active .& (.!subFront)
        if any(normalFront) {
            let safeArg = argDD.replacing(with: SIMD2DD(.zero), where: .!normalFront)
            raw = raw.replacing(with: SpecialMathHelpers.expHiLo(safeArg) * cf, where: normalFront)
        }
        if _slowPath(any(subFront)) {
            let safeCf = cf.replacing(with: 1.0, where: (.!subFront) .| (cf .<= 0.0))
            let totalDD = SpecialMathHelpers.ddAdd(argDD, SpecialMathHelpers.logHiLo(safeCf))
            let zeroOut = (.!subFront) .| (cf .<= 0.0) .| (totalDD.hi .< -760.0)
            let safeTotal = totalDD.replacing(with: SIMD2DD(.zero), where: zeroOut)
            let val = SpecialMathHelpers.expHiLo(safeTotal).replacing(with: 0.0, where: zeroOut)
            raw = raw.replacing(with: val, where: subFront)
        }
        return min(max(raw, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
    }

    @usableFromInline
    @inline(never)
    static func betaTinyASIMD2(
        x: SIMD2<Double>, oneMinusX: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let sA = all(active) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!active)
        let sB = all(active) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!active)
        let lnAB = betaLnABTinySIMD2(sA, sB)
        let sx = all(active) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!active)
        let sy = all(active) ? oneMinusX : oneMinusX.replacing(with: SIMD2(oneMinusX[1], oneMinusX[0]), where: .!active)
        let lnXDD = SpecialMathHelpers.logHiLo(sx).replacing(
            with: SpecialMathHelpers.log1pNegHiLo(sy.replacing(with: 0.1, where: sx .< 0.75)),
            where: sx .>= 0.75)
        let ln1mXDD = SpecialMathHelpers.logHiLo(sy).replacing(
            with: SpecialMathHelpers.log1pNegHiLo(sx.replacing(with: 0.1, where: sy .< 0.75)),
            where: sy .>= 0.75)
        let reflect = x .>= (sA + 1.0) / (sA + sB + 2.0)
        let argDD = SpecialMathHelpers.ddSub(
            SpecialMathHelpers.ddAdd(
                SpecialMathHelpers.ddMul(SIMD2DD(sA), lnXDD),
                SpecialMathHelpers.ddMul(SIMD2DD(sB), ln1mXDD)),
            SIMD2DD(lnAB))
        var res = SIMD2<Double>.zero
        let direct = active .& (.!reflect)
        if any(direct) {
            let underflow = argDD.hi .< -1500.0
            let cfActive = direct .& (.!underflow)
            let cf = betaContinuedFractionSIMD2(x: x, oneMinusX: oneMinusX, a: sA, b: sB, active: cfActive)
            let raw = betaScaleExpMulSIMD2(argDD, cf: cf, active: cfActive).replacing(with: 0.0, where: underflow)
            res = res.replacing(with: raw, where: direct)
        }
        let reflected = active .& reflect
        if any(reflected) {
            let logRatioDD = SpecialMathHelpers.ddSub(SpecialMathHelpers.logHiLo(sA), SpecialMathHelpers.logHiLo(sB))
            let scaleArgDD = SpecialMathHelpers.ddAdd(argDD, logRatioDD)
            let underflow = scaleArgDD.hi .< -1500.0
            let cfActive = reflected .& (.!underflow)
            let cf = betaContinuedFractionSIMD2(x: oneMinusX, oneMinusX: x, a: sB, b: sA, active: cfActive)
            let tail = betaScaleExpMulSIMD2(scaleArgDD, cf: cf, active: cfActive).replacing(with: 0.0, where: underflow)
            res = res.replacing(with: 1.0 - tail, where: reflected)
        }
        return res
    }

    @usableFromInline
    @inline(never)
    static func betaTinyBSIMD2(
        x: SIMD2<Double>, oneMinusX: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let sA = all(active) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!active)
        let sB = all(active) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!active)
        let lnBA = betaLnABTinySIMD2(sB, sA)
        let sx = all(active) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!active)
        let sy = all(active) ? oneMinusX : oneMinusX.replacing(with: SIMD2(oneMinusX[1], oneMinusX[0]), where: .!active)
        let lnXDD = SpecialMathHelpers.logHiLo(sx).replacing(
            with: SpecialMathHelpers.log1pNegHiLo(sy.replacing(with: 0.1, where: sx .< 0.75)),
            where: sx .>= 0.75)
        let ln1mXDD = SpecialMathHelpers.logHiLo(sy).replacing(
            with: SpecialMathHelpers.log1pNegHiLo(sx.replacing(with: 0.1, where: sy .< 0.75)),
            where: sy .>= 0.75)
        let reflect = x .>= (sA + 1.0) / (sA + sB + 2.0)
        var res = SIMD2<Double>.zero
        let direct = active .& (.!reflect)
        if any(direct) {
            let argDD = SpecialMathHelpers.ddSub(
                SpecialMathHelpers.ddAdd(
                    SpecialMathHelpers.ddMul(SIMD2DD(sA), lnXDD),
                    SpecialMathHelpers.ddMul(SIMD2DD(sB), ln1mXDD)
                ),
                SIMD2DD(lnBA)
            )
            let logRatioDD = SpecialMathHelpers.ddSub(SpecialMathHelpers.logHiLo(sB), SpecialMathHelpers.logHiLo(sA))
            let scaleArgDD = SpecialMathHelpers.ddAdd(argDD, logRatioDD)
            let underflow = scaleArgDD.hi .< -1500.0
            let cfActive = direct .& (.!underflow)
            let cf = betaContinuedFractionSIMD2(x: x, oneMinusX: oneMinusX, a: sA, b: sB, active: cfActive)
            let raw = betaScaleExpMulSIMD2(scaleArgDD, cf: cf, active: cfActive).replacing(with: 0.0, where: underflow)
            res = res.replacing(with: raw, where: direct)
        }
        let reflected = active .& reflect
        if any(reflected) {
            let y = oneMinusX
            let arg = sB * ln1mXDD.hi - lnBA
            var term = SIMD2<Double>(repeating: 1.0)
            var sum = SIMD2<Double>.zero
            var serActive = reflected
            for k in 1...80 {
                if !any(serActive) { break }
                let dk = Double(k)
                term *= ((dk - sA) / dk) * y
                let add = term / (sB + dk)
                sum += add.replacing(with: 0.0, where: .!serActive)
                serActive .&= abs(add) .> abs(sum) * 1.0e-16
            }
            let rawRef = min(max(-expm1(arg) - (sB * exp(arg)) * sum, .zero), SIMD2<Double>(repeating: 1.0))
            res = res.replacing(with: rawRef, where: reflected)
        }
        return res
    }

    @usableFromInline
    @inline(never)
    static func betaBothTinySIMD2(
        x: SIMD2<Double>, oneMinusX: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let sub = max(a, b) .< 1.0e-150
        let sa = a.replacing(with: a * 0x1.0p500, where: sub)
        let sb = b.replacing(with: b * 0x1.0p500, where: sub)
        let ratio = sb / (sa + sb)
        let compRatio = sa / (sa + sb)
        let ab = a * b
        let s = a + b
        let a2b2 = a * a + b * b
        let lnGammaRatio =
            ab
            * (1.6449340668482264 - 1.2020569031595942 * s
                + 1.0823232337111381 * (a2b2 + 1.5 * ab) - 1.0369277551433699 * s * (a2b2 + ab))
        var res = SIMD2<Double>.zero
        let lo = active .& (x .<= 0.5)
        if any(lo) {
            let sx = x.replacing(with: 0.25, where: .!lo)
            var term = SIMD2<Double>(repeating: 1.0)
            var sum = SIMD2<Double>.zero
            var serActive = lo
            for k in 1...60 {
                if !any(serActive) { break }
                let dk = Double(k)
                term *= ((dk - b) / dk) * sx
                let add = term / (a + dk)
                sum += add.replacing(with: 0.0, where: .!serActive)
                serActive .&= abs(add) .> abs(sum) * 1.0e-16
            }
            let valLo = ratio * exp(a * log(sx) + lnGammaRatio) * (1.0 + a * sum)
            res = res.replacing(with: min(max(valLo, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0)), where: lo)
        }
        let hi = active .& (x .> 0.5)
        if any(hi) {
            let y = oneMinusX.replacing(with: 0.25, where: .!hi)
            let arg = b * log(y) + lnGammaRatio
            var term = SIMD2<Double>(repeating: 1.0)
            var sum = SIMD2<Double>.zero
            var serActive = hi
            for k in 1...60 {
                if !any(serActive) { break }
                let dk = Double(k)
                term *= ((dk - a) / dk) * y
                let add = term / (b + dk)
                sum += add.replacing(with: 0.0, where: .!serActive)
                serActive .&= abs(add) .> abs(sum) * 1.0e-16
            }
            let valHi = ratio - compRatio * (expm1(arg) + (b * exp(arg)) * sum)
            res = res.replacing(with: min(max(valHi, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0)), where: hi)
        }
        return res
    }

    /// Overflow/underflow-safe `I_x(a, b)` when `min(a, b) < 1e-3` (down to `Double.leastNonzeroMagnitude`).
    @usableFromInline
    @inline(never)
    static func betaTinyShapeSIMD2(
        x: SIMD2<Double>, oneMinusX: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let bothTiny = initialActive .& (a .< 1.0e-3) .& (b .< 1.0e-3)
        var res = SIMD2<Double>.zero
        if any(bothTiny) {
            res = res.replacing(
                with: betaBothTinySIMD2(x: x, oneMinusX: oneMinusX, a: a, b: b, active: bothTiny),
                where: bothTiny)
        }
        let oneTiny = initialActive .& (.!bothTiny)
        if any(oneTiny) {
            let bIsTiny = a .> b
            let tinyA = oneTiny .& (.!bIsTiny)
            let tinyB = oneTiny .& bIsTiny
            if any(tinyA) {
                res = res.replacing(
                    with: betaTinyASIMD2(x: x, oneMinusX: oneMinusX, a: a, b: b, active: tinyA),
                    where: tinyA)
            }
            if any(tinyB) {
                res = res.replacing(
                    with: betaTinyBSIMD2(x: x, oneMinusX: oneMinusX, a: a, b: b, active: tinyB),
                    where: tinyB)
            }
        }
        return res
    }

    /// Computes Temme series inversion coefficients `d_n` for `u / w(u) = sum_{n=0}^{order} d_n u^n`.
    @inlinable
    static func betaAsymEvalSumSIMD2(
        r0: SIMD2<Double>, r1: SIMD2<Double>, z: SIMD2<Double>, h: SIMD2<Double>,
        initialActive: SIMDMask<SIMD2<Int64>>, clampOver: Bool
    ) -> SIMD2<Double> {
        let minH = Swift.min(h[0], h[1])
        let maxOrder = (clampOver && minH >= 10_000.0) ? 10 : (minH >= 100_000.0 ? 12 : (minH >= 10_000.0 ? 16 : 18))
        let strideLen = maxOrder + 1
        let (rBase, powBase) = (strideLen, 2 * strideLen)
        let alpha = 2.0 / h.squareRoot()
        return withUnsafeTemporaryAllocation(of: SIMD2<Double>.self, capacity: 3 * strideLen) { buf in
            guard let base = buf.baseAddress else { return .zero }
            base[0] = SIMD2<Double>(repeating: 1.0)
            base[rBase] = SIMD2<Double>(repeating: 1.0)
            var (r1Pow, r0Pow) = (r1, r0)
            for j in 1...maxOrder {
                let deg = j + 2
                r1Pow *= r1
                r0Pow *= r0
                let bk = (2.0 / Double(deg)) * (r1Pow + ((deg & 1) == 0 ? r0Pow : -r0Pow))
                var sq = SIMD2<Double>.zero
                for i in 1..<j { sq += base[i] * base[j - i] }
                base[j] = 0.5 * (bk - sq)
            }
            for k in 1...maxOrder {
                var acc = SIMD2<Double>.zero
                for j in 1...k { acc += base[j] * base[rBase + k - j] }
                base[rBase + k] = -acc
            }
            for k in 0...maxOrder { base[powBase + k] = base[rBase + k] }
            var iPrev = (0.5 * Double.pi.squareRoot()) * SpecialMathHelpers.erfcxSIMD2(z)
            var iCurr = SIMD2<Double>(repeating: 0.5)
            var (zPow, alphaPow, sum) = (SIMD2<Double>(repeating: 1.0), alpha, iPrev)
            var laneActive = initialActive
            sum = sum.replacing(with: sum + base[1] * alphaPow * iCurr, where: laneActive)
            var prevSmall = abs(base[1] * alphaPow * iCurr) .<= 1.0e-16 * abs(sum)
            for n in 2...maxOrder {
                let dnVal = (-1.0 / Double(n - 1)) * base[powBase + n]
                alphaPow *= alpha
                zPow *= z
                let iVal = 0.5 * zPow + (0.5 * Double(n - 1)) * iPrev
                iPrev = iCurr
                iCurr = iVal
                let term = dnVal * alphaPow * iVal
                sum = sum.replacing(with: sum + term, where: laneActive)
                let small = abs(term) .<= 1.0e-16 * abs(sum)
                laneActive .&= .!(small .& prevSmall)
                if !any(laneActive) { break }
                prevSmall = small
                if n < maxOrder {
                    for k in stride(from: maxOrder, through: 1, by: -1) {
                        var conv = SIMD2<Double>.zero
                        for j in 0...k { conv += base[powBase + j] * base[rBase + k - j] }
                        base[powBase + k] = conv
                    }
                }
            }
            return sum
        }
    }

    @usableFromInline
    struct BetaAsymptoticCoreResult {
        @usableFromInline let z2DD: SIMD2DD
        @usableFromInline let stirDiff, sum, h: SIMD2<Double>
        @usableFromInline let z2Over, invert: SIMDMask<SIMD2<Int64>>

        @inlinable @inline(__always)
        init(
            z2DD: SIMD2DD, stirDiff: SIMD2<Double>, sum: SIMD2<Double>,
            h: SIMD2<Double>, z2Over: SIMDMask<SIMD2<Int64>>, invert: SIMDMask<SIMD2<Int64>>
        ) {
            self.z2DD = z2DD
            self.stirDiff = stirDiff
            self.sum = sum
            self.h = h
            self.z2Over = z2Over
            self.invert = invert
        }
    }

    @inlinable
    @inline(__always)
    static func betaDDDivByInv(_ num: SIMD2DD, den: SIMD2<Double>, invDen: SIMD2<Double>) -> SIMD2DD {
        let q1 = num.hi * invDen
        let (pHi, pErr) = twoProd(q1, den)
        let q2 = ((num.hi - pHi) - pErr + num.lo) * invDen
        let (rHi, rLo) = fastTwoSum(q1, q2)
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    @inlinable
    @inline(__always)
    static func betaPhiDD(_ uDD: SIMD2DD) -> SIMD2DD {
        let den = SpecialMathHelpers.ddAdd(SIMD2DD(SIMD2<Double>(repeating: 2.0)), uDD)
        let invDen = 1.0 / den.hi
        let q1 = uDD.hi * invDen
        let r = SpecialMathHelpers.ddSub(uDD, SpecialMathHelpers.ddMul(SIMD2DD(q1), den))
        let (tHi, tLo) = fastTwoSum(q1, (r.hi + r.lo) * invDen)
        let tu = SIMD2DD(hi: tHi, lo: tLo)
        let tu2 = SpecialMathHelpers.ddMul(tu, tu)
        let oneThird = SIMD2DD(
            hi: SIMD2<Double>(repeating: 0x1.5555555555555p-2),
            lo: SIMD2<Double>(repeating: 0x1.5555555555555p-56))
        return SpecialMathHelpers.ddSub(
            SpecialMathHelpers.ddMul(uDD, tu),
            SpecialMathHelpers.ddMul(
                SpecialMathHelpers.ddMul(SIMD2DD(hi: 2.0 * tu.hi, lo: 2.0 * tu.lo), tu2),
                SpecialMathHelpers.ddAdd(oneThird, SIMD2DD(SpecialMathHelpers.logOddTailRest27(tu2.hi)))))
    }

    /// Shared core for the 18-term Temme / DiDonato-Morris (TOMS 708) uniform asymptotic expansion.
    @usableFromInline
    @inline(never)
    static func betaAsymptoticLargeCoreSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        useUpper: SIMDMask<SIMD2<Int64>>,
        clampOver: Bool
    ) -> BetaAsymptoticCoreResult {
        let (omxHi, omxLo) = twoDiff(SIMD2<Double>(repeating: 1.0), x)
        let xDD = SIMD2DD(x)
        let yDD = SIMD2DD(hi: omxHi, lo: omxLo)
        let bigSum = (a .>= 0x1.0p1020) .| (b .>= 0x1.0p1020)
        let aS = _slowPath(any(bigSum)) ? a.replacing(with: a * 0.25, where: bigSum) : a
        let bS = _slowPath(any(bigSum)) ? b.replacing(with: b * 0.25, where: bigSum) : b
        let rawLamDD = SpecialMathHelpers.ddSub(
            SpecialMathHelpers.ddMul(SIMD2DD(aS), yDD),
            SpecialMathHelpers.ddMul(SIMD2DD(bS), xDD)
        )
        let swapped = rawLamDD.hi .< 0.0
        let sa = a.replacing(with: b, where: swapped)
        let sb = b.replacing(with: a, where: swapped)
        let saS = aS.replacing(with: bS, where: swapped)
        let sbS = bS.replacing(with: aS, where: swapped)
        let lamDD = rawLamDD.replacing(with: SIMD2DD(hi: -rawLamDD.hi, lo: -rawLamDD.lo), where: swapped)
        let invert = swapped .!= useUpper

        let invSumS = 1.0 / (saS + sbS)
        let invSum = _slowPath(any(bigSum)) ? invSumS.replacing(with: invSumS * 0.25, where: bigSum) : invSumS
        let r0 = saS * invSumS
        let r1 = sbS * invSumS
        let h = 2.0 * sa * r1
        let uDD = SpecialMathHelpers.ddDiv(SIMD2DD(hi: -lamDD.hi, lo: -lamDD.lo), SIMD2DD(saS))
        let vDD = SpecialMathHelpers.ddDiv(lamDD, SIMD2DD(sbS))
        let z2DD = SpecialMathHelpers.ddAdd(
            SpecialMathHelpers.ddMul(SIMD2DD(sa), betaPhiDD(uDD)),
            SpecialMathHelpers.ddMul(SIMD2DD(sb), betaPhiDD(vDD)))
        let z2Safe = max(z2DD.hi, SIMD2<Double>.zero)
        let z2Over = clampOver ? (z2Safe .> 760.0) : SIMDMask<SIMD2<Int64>>(repeating: false)
        if clampOver, all(z2Over) {
            return BetaAsymptoticCoreResult(
                z2DD: z2DD, stirDiff: .zero, sum: .zero, h: h, z2Over: z2Over, invert: invert)
        }
        let z =
            clampOver
            ? z2Safe.replacing(with: 1.0, where: z2Over).squareRoot()
            : min(z2Safe.squareRoot(), SIMD2<Double>(repeating: 1.0e8))
        let sum = betaAsymEvalSumSIMD2(r0: r0, r1: r1, z: z, h: h, initialActive: .!z2Over, clampOver: clampOver)
        let stirDiff =
            SpecialMathHelpers.stirlingSeries(sa)
            + SpecialMathHelpers.stirlingSeries(sb) - SpecialMathHelpers.stirlingSeriesFromInv(invSum)
        return BetaAsymptoticCoreResult(z2DD: z2DD, stirDiff: stirDiff, sum: sum, h: h, z2Over: z2Over, invert: invert)
    }

    /// Full-precision 18-term Temme / DiDonato-Morris (TOMS 708) uniform asymptotic expansion
    /// for `min(a, b) >= 10_000` inside `|x - p0| <= 0.25 * min(p0, q0)` near the mean.
    @usableFromInline
    @inline(never)
    static func betaAsymptoticLargeSIMD2(
        x: SIMD2<Double>, y _: SIMD2<Double>,
        a: SIMD2<Double>, b: SIMD2<Double>,
        useUpper: SIMDMask<SIMD2<Int64>>
    ) -> (cdf: SIMD2<Double>, front: SIMD2<Double>) {
        let core = betaAsymptoticLargeCoreSIMD2(x: x, a: a, b: b, useUpper: useUpper, clampOver: true)
        if all(core.z2Over) {
            return (SIMD2<Double>.zero.replacing(with: 1.0, where: core.invert), .zero)
        }
        let sqrtPi = Double.pi.squareRoot()
        let expScale = SpecialMathHelpers.expHiLo(SIMD2DD(hi: -core.z2DD.hi, lo: -core.z2DD.lo)) * exp(-core.stirDiff)
        let raw = (expScale / sqrtPi) * core.sum
        let clamped = min(max(raw, .zero), SIMD2<Double>(repeating: 1.0)).replacing(with: 0.0, where: core.z2Over)
        let asymFront = ((0.5 * core.h.squareRoot() / sqrtPi) * expScale).replacing(with: 0.0, where: core.z2Over)
        return (clamped.replacing(with: 1.0 - clamped, where: core.invert), asymFront)
    }

    @inlinable
    @inline(__always)
    static func betaOnePhiLogDD(
        logShape: (val: SIMD2<Double>, inv: SIMD2<Double>),
        phiShape: (val: SIMD2<Double>, inv: SIMD2<Double>),
        argLogDD: SIMD2DD, sumDD: SIMD2DD, signedLam: SIMD2DD, mask: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2DD {
        let ratio = betaDDDivByInv(
            SpecialMathHelpers.ddMul(argLogDD, sumDD), den: logShape.val, invDen: logShape.inv)
        let rSafe = ratio.replacing(with: SIMD2DD(SIMD2<Double>(repeating: 1.0)), where: .!mask)
        let lnR = SpecialMathHelpers.ddAdd(SpecialMathHelpers.logHiLo(rSafe.hi), SIMD2DD(rSafe.lo / rSafe.hi))
        let tSafe = betaDDDivByInv(signedLam, den: phiShape.val, invDen: phiShape.inv)
            .replacing(with: SIMD2DD(.zero), where: .!mask)
        let term = SpecialMathHelpers.ddAdd(SpecialMathHelpers.ddMul(SIMD2DD(logShape.val), lnR), signedLam)
        return SpecialMathHelpers.ddSub(term, SpecialMathHelpers.ddMul(SIMD2DD(phiShape.val), betaPhiDD(tSafe)))
    }

    @usableFromInline
    @inline(never)
    static func betaLargeFrontArgDD(
        x: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>, allowUnderflowShortcut: Bool = false
    ) -> (argDD: SIMD2DD, badRatio: SIMDMask<SIMD2<Int64>>) {
        let sx = all(active) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!active)
        let sa = all(active) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!active)
        let sb = all(active) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!active)
        let (fastSum, invA, invB) = (sa + sb, 1.0 / sa, 1.0 / sb)
        let (fastRX, fastRY) = ((sx * fastSum) * invA, ((1.0 - sx) * fastSum) * invB)
        let noOvf = active .& (sa .< 0x1.0p1020) .& (sb .< 0x1.0p1020) .& (fastSum .< .infinity)
        let (nearX, nearY) = (abs(fastRX - 1.0) .<= 0.25, abs(fastRY - 1.0) .<= 0.25)
        if allowUnderflowShortcut {
            let (dX, dY) = (fastRX - 1.0, fastRY - 1.0)
            let clearlyLive = noOvf .& nearX .& nearY .& ((sa * dX * dX + sb * dY * dY) .< 1200.0)
            if !any(clearlyLive) {
                let fastOk =
                    (fastRX .> 1.0e-300) .& (fastRY .> 1.0e-300) .& (fastRX .< 1.0e300) .& (fastRY .< 1.0e300)
                    .& (min(sa, sb) .< 1.0e20)
                let tX = sa * log(fastRX.replacing(with: 1.0, where: .!fastOk))
                let tY = sb * log(fastRY.replacing(with: 1.0, where: .!fastOk))
                let errBound = 1.0e-13 * (sa + sb + abs(tX) + abs(tY))
                if all(active .& fastOk .& (tX + tY + errBound .< -825.0)) {
                    return (SIMD2DD(tX + tY), SIMDMask<SIMD2<Int64>>(repeating: false))
                }
            }
        }
        let safeMin = SIMD2<Double>(repeating: Double.leastNormalMagnitude)
        let usePhiBoth = noOvf .& nearX .& nearY
        let usePhiY = noOvf .& (.!nearX) .& nearY .& (sa .< 1500.0) .& (fastRX .>= 2.0 * safeMin)
        let usePhiX = noOvf .& nearX .& (.!nearY) .& (sb .< 1500.0) .& (fastRY .>= 2.0 * safeMin)
        let useFastPhi = usePhiBoth .| usePhiY .| usePhiX
        let needExact = active .& (.!useFastPhi)
        let (omxHi, omxLo) = twoDiff(SIMD2<Double>(repeating: 1.0), sx)
        let yDD = SIMD2DD(hi: omxHi, lo: omxLo)
        var (logTerm, badRatio) = (SIMD2DD(.zero), SIMDMask<SIMD2<Int64>>(repeating: false))
        var sumDD = SIMD2DD(.zero)
        if any(usePhiY .| usePhiX .| needExact) {
            let (sHi, sLo) = twoSum(sa, sb)
            sumDD = SIMD2DD(hi: sHi, lo: sLo)
        }
        if any(useFastPhi) {
            let rawLam = SpecialMathHelpers.ddSub(
                SpecialMathHelpers.ddMul(SIMD2DD(sa), yDD), SpecialMathHelpers.ddMul(SIMD2DD(sb), SIMD2DD(sx)))
            let negLam = SIMD2DD(hi: -rawLam.hi, lo: -rawLam.lo)
            if any(usePhiBoth) {
                let uSafe = betaDDDivByInv(negLam, den: sa, invDen: invA).replacing(
                    with: SIMD2DD(.zero), where: .!usePhiBoth)
                let vSafe = betaDDDivByInv(rawLam, den: sb, invDen: invB).replacing(
                    with: SIMD2DD(.zero), where: .!usePhiBoth)
                let z2 = SpecialMathHelpers.ddAdd(
                    SpecialMathHelpers.ddMul(SIMD2DD(sa), betaPhiDD(uSafe)),
                    SpecialMathHelpers.ddMul(SIMD2DD(sb), betaPhiDD(vSafe)))
                logTerm = logTerm.replacing(with: SIMD2DD(hi: -z2.hi, lo: -z2.lo), where: usePhiBoth)
            }
            if any(usePhiY) {
                let valY = betaOnePhiLogDD(
                    logShape: (sa, invA), phiShape: (sb, invB), argLogDD: SIMD2DD(sx), sumDD: sumDD,
                    signedLam: rawLam, mask: usePhiY)
                logTerm = logTerm.replacing(with: valY, where: usePhiY)
            }
            if any(usePhiX) {
                let valX = betaOnePhiLogDD(
                    logShape: (sb, invB), phiShape: (sa, invA), argLogDD: yDD, sumDD: sumDD,
                    signedLam: negLam, mask: usePhiX)
                logTerm = logTerm.replacing(with: valX, where: usePhiX)
            }
        }
        if _slowPath(any(needExact)) {
            let ratioX = SpecialMathHelpers.ddDiv(SpecialMathHelpers.ddMul(SIMD2DD(sx), sumDD), SIMD2DD(sa))
            let ratioY = SpecialMathHelpers.ddDiv(SpecialMathHelpers.ddMul(yDD, sumDD), SIMD2DD(sb))
            let exactBad = (ratioX.hi .< safeMin) .| (ratioY.hi .< safeMin)
            badRatio = badRatio.replacing(with: exactBad, where: needExact)
            let oneDD = SIMD2DD(SIMD2<Double>(repeating: 1.0))
            let lnRX = SpecialMathHelpers.ddLogExact(ratioX.replacing(with: oneDD, where: exactBad .| (.!needExact)))
            let lnRY = SpecialMathHelpers.ddLogExact(ratioY.replacing(with: oneDD, where: exactBad .| (.!needExact)))
            let exactTerm = SpecialMathHelpers.ddAdd(
                SpecialMathHelpers.ddMul(SIMD2DD(sa), lnRX), SpecialMathHelpers.ddMul(SIMD2DD(sb), lnRY))
            logTerm = logTerm.replacing(with: exactTerm, where: needExact)
        }
        let invSum = 1.0 / fastSum
        let halfLog = 0.5 * log((sa * invSum) * sb * (0.5 / Double.pi))
        let stirDiff =
            SpecialMathHelpers.stirlingSeriesFromInv(invA) + SpecialMathHelpers.stirlingSeriesFromInv(invB)
            - SpecialMathHelpers.stirlingSeriesFromInv(invSum)
        return (SpecialMathHelpers.ddAdd(logTerm, SIMD2DD(halfLog - stirDiff)), badRatio)
    }

    @inlinable
    @inline(__always)
    static func betaSlowFrontArgSIMD2(
        x: SIMD2<Double>,
        oneMinusX: SIMD2<Double>,
        alpha: SIMD2<Double>,
        beta: SIMD2<Double>,
        logBeta: SIMD2DD,
        slowFront: SIMDMask<SIMD2<Int64>>
    ) -> (argHi: SIMD2<Double>, front: SIMD2<Double>) {
        let sx = all(slowFront) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!slowFront)
        let sy =
            all(slowFront)
            ? oneMinusX : oneMinusX.replacing(with: SIMD2(oneMinusX[1], oneMinusX[0]), where: .!slowFront)
        let sa = all(slowFront) ? alpha : alpha.replacing(with: SIMD2(alpha[1], alpha[0]), where: .!slowFront)
        let sb = all(slowFront) ? beta : beta.replacing(with: SIMD2(beta[1], beta[0]), where: .!slowFront)
        let (omxHi, omxLo) = twoDiff(SIMD2<Double>(repeating: 1.0), sx)
        let smallX = (sx .<= 0.125) .& (sb .> 4.0)
        let small1mX = (sy .<= 0.125) .& (sa .> 4.0)
        var logX = all(small1mX) ? SpecialMathHelpers.log1pNegHiLo(sy) : SpecialMathHelpers.logHiLo(sx)
        if any(small1mX), !all(small1mX) {
            logX = logX.replacing(with: SpecialMathHelpers.log1pNegHiLo(sy), where: small1mX)
        }
        var log1mX: SIMD2DD
        if all(smallX) {
            log1mX = SpecialMathHelpers.log1pNegHiLo(sx)
        } else {
            let base = SpecialMathHelpers.logHiLo(omxHi)
            log1mX = any(omxLo .!= 0.0) ? SpecialMathHelpers.ddAdd(base, SIMD2DD(omxLo / omxHi)) : base
            if any(smallX) {
                log1mX = log1mX.replacing(with: SpecialMathHelpers.log1pNegHiLo(sx), where: smallX)
            }
        }
        let (p1Hi, p1Err) = twoProd(sa, logX.hi)
        let p1Lo = p1Err.addingProduct(sa, logX.lo)
        let (p2Hi, p2Err) = twoProd(sb, log1mX.hi)
        let p2Lo = p2Err.addingProduct(sb, log1mX.lo)
        let (s1Hi, s1Err) = twoSum(p1Hi, p2Hi)
        let (eHi, eErr) = twoDiff(s1Hi, logBeta.hi)
        let (argHi, argLo) = twoSum(eHi, eErr + s1Err + p1Lo + p2Lo - logBeta.lo)
        return (argHi, SpecialMathHelpers.expHiLo(SIMD2DD(hi: argHi, lo: argLo)))
    }

    @inlinable
    @inline(__always)
    static func betaCDFAndFrontSIMD2(
        x: SIMD2<Double>,
        oneMinusX: SIMD2<Double>,
        alpha: SIMD2<Double>,
        beta: SIMD2<Double>,
        logBeta: SIMD2DD,
        useUpper: SIMDMask<SIMD2<Int64>>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> (cdf: SIMD2<Double>, front: SIMD2<Double>) {
        var reflectThreshold = (alpha + 1.0) / (alpha + beta + 2.0)
        var reflect = x .>= reflectThreshold
        if _slowPath(any(min(alpha, beta) .< 1.0)) {
            let halfThr = (alpha + 0.5) / (alpha + beta + 1.0)
            reflectThreshold = reflectThreshold.replacing(
                with: halfThr, where: (.!useUpper) .& (beta .< 1.0) .& (alpha .> 1.0))
            let nextReflect = (x .>= reflectThreshold) .| (useUpper .& (alpha .< 1.0) .& (x .>= halfThr))
            reflect = nextReflect
        }
        let cfX = x.replacing(with: oneMinusX, where: reflect)
        let cfY = oneMinusX.replacing(with: x, where: reflect)
        let cfA = alpha.replacing(with: beta, where: reflect)
        let cfB = beta.replacing(with: alpha, where: reflect)
        let useAsym = betaUseAsymMask(x: x, a: alpha, b: beta, active: active)
        let largeCF = active .& (.!useAsym) .& (min(alpha, beta) .>= 8.0) .& (max(alpha, beta) .>= 256.0)
        let needStdFront = active .& (.!useAsym) .& (.!largeCF)
        let fastFront =
            needStdFront .& (.!useUpper) .& (alpha .>= 0.5) .& (beta .>= 0.5)
            .& (alpha .< 16.0) .& (beta .< 16.0) .& (x .> 0.01) .& (oneMinusX .> 0.01)
        var front = SIMD2<Double>.zero
        var argHiSave = SIMD2<Double>.zero
        if all(fastFront) {
            argHiSave = alpha * log(x) + beta * log(oneMinusX) - logBeta.hi
            front = exp(argHiSave)
        } else {
            if any(fastFront) {
                let sx = x.replacing(with: 0.5, where: .!fastFront)
                let sy = oneMinusX.replacing(with: 0.5, where: .!fastFront)
                let arg = alpha * log(sx) + beta * log(sy) - logBeta.hi
                argHiSave = argHiSave.replacing(with: arg, where: fastFront)
                front = front.replacing(with: exp(arg), where: fastFront)
            }
            let slowFront = needStdFront .& (.!fastFront)
            if any(slowFront) {
                let slow = betaSlowFrontArgSIMD2(
                    x: x, oneMinusX: oneMinusX, alpha: alpha, beta: beta, logBeta: logBeta, slowFront: slowFront)
                argHiSave = argHiSave.replacing(with: slow.argHi, where: slowFront)
                front = front.replacing(with: slow.front, where: slowFront)
            }
        }
        var largeArgDD = SIMD2DD(.zero)
        var largeBad = SIMDMask<SIMD2<Int64>>(repeating: false)
        if _slowPath(any(largeCF)) {
            (largeArgDD, largeBad) = betaLargeFrontArgDD(
                x: x, a: alpha, b: beta, active: largeCF, allowUnderflowShortcut: true)
            argHiSave = argHiSave.replacing(
                with: largeArgDD.hi.replacing(with: -1000.0, where: largeBad), where: largeCF)
        }
        let maybeUnder = active .& (.!useAsym) .& ((argHiSave .< -670.0) .| (cfA .>= 1.0e38))
        var underflow = SIMDMask<SIMD2<Int64>>(repeating: false)
        if _slowPath(any(maybeUnder)) {
            let safeCfA = cfA.replacing(with: 1.0, where: .!maybeUnder)
            let nextUnder = maybeUnder .& ((argHiSave - log(safeCfA)) .< -760.0)
            underflow = nextUnder
        }
        let useCF = active .& (.!useAsym) .& (.!underflow)
        var folded = SIMD2<Double>.zero
        var resolvedFront = front
        if _slowPath(any(useAsym)) {
            let ax = all(useAsym) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!useAsym)
            let ay =
                all(useAsym)
                ? oneMinusX : oneMinusX.replacing(with: SIMD2(oneMinusX[1], oneMinusX[0]), where: .!useAsym)
            let aa = all(useAsym) ? alpha : alpha.replacing(with: SIMD2(alpha[1], alpha[0]), where: .!useAsym)
            let ab = all(useAsym) ? beta : beta.replacing(with: SIMD2(beta[1], beta[0]), where: .!useAsym)
            let au = all(useAsym) ? useUpper : SIMDMask<SIMD2<Int64>>(repeating: useAsym[0] ? useUpper[0] : useUpper[1])
            let (asymCdf, asymFront) = betaAsymptoticLargeSIMD2(x: ax, y: ay, a: aa, b: ab, useUpper: au)
            folded = folded.replacing(with: asymCdf, where: useAsym)
            resolvedFront = resolvedFront.replacing(with: asymFront, where: useAsym)
        }
        if any(useCF) {
            var cfFront = front
            let evalLarge = useCF .& largeCF .& (.!largeBad)
            if _slowPath(any(evalLarge)) {
                let exactFront = SpecialMathHelpers.expHiLo(largeArgDD).replacing(with: 0.0, where: largeBad)
                cfFront = cfFront.replacing(with: exactFront, where: evalLarge)
                resolvedFront = resolvedFront.replacing(with: exactFront, where: evalLarge)
            }
            let cf = betaContinuedFractionSIMD2(x: cfX, oneMinusX: cfY, a: cfA, b: cfB, active: useCF)
            let raw = cfFront * cf / cfA
            folded = folded.replacing(with: raw.replacing(with: 1.0 - raw, where: reflect .!= useUpper), where: useCF)
        }
        if _slowPath(any(underflow)) {
            let uVal = SIMD2<Double>.zero.replacing(with: 1.0, where: reflect .!= useUpper)
            folded = folded.replacing(with: uVal, where: underflow)
        }
        let clamped = min(max(folded, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
        return (clamped, resolvedFront)
    }

    @inlinable
    static func betaCFSteedSIMD2(
        x: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        d0: SIMD2<Double>, steedMask: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let eps = 1.0e-15
        let fpMin = SIMD2<Double>(repeating: 1.0e-300)
        let sx = x.replacing(with: 0.1, where: .!steedMask)
        let sa = a.replacing(with: 2.0, where: .!steedMask)
        let sb = b.replacing(with: 2.0, where: .!steedMask)
        let sQab = sa + sb
        let sQap = sa + 1.0
        let sC1 = sQab * sx / sQap
        var d = 1.0 / d0.replacing(with: 1.0, where: .!steedMask)
        var w = sC1 * d * d
        var h = d
        var active = steedMask
        var (dm, p0, p1, p2) = (SIMD2<Double>.zero, sa - 1.0, sa, sQap)
        var (bm, am, qabm) = (sb, sa, sQab)
        for _ in 1...1000 {
            if !any(active) { break }
            dm += 1.0
            p0 += 2.0
            p1 += 2.0
            p2 += 2.0
            bm -= 1.0
            am += 1.0
            qabm += 1.0
            let den = p0 * p1 * p2
            let numE = (dm * bm * sx) * p2
            let numO = (-am * qabm * sx) * p0
            let pTerm = den.addingProduct(numE, d)
            let qRaw = pTerm + numO
            let invQ = 1.0 / qRaw.replacing(with: fpMin, where: abs(qRaw) .< fpMin)
            let nextD = pTerm * invQ
            let dh12 = (-numE * w) * invQ
            let nextH = h + dh12
            let nextW = ((numE * invQ) * (numO * invQ)) * w
            d = nextD
            w = nextW
            h = h.replacing(with: nextH, where: active)
            let thresh = abs(nextH) * eps
            active .&= (abs(dh12) .> thresh) .| (abs(nextW) .> thresh * abs(nextD))
        }
        return h
    }

    @inlinable
    static func betaContinuedFractionSIMD2(
        x: SIMD2<Double>,
        oneMinusX y: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let eps = 1.0e-15
        let fpMin = SIMD2<Double>(repeating: 1.0e-300)
        let qab = a + b
        let qap = a + 1.0
        let c1 = qab * x / qap
        let d0Direct = 1.0 - c1
        let d0FromY = (1.0 - b).addingProduct(qab, y) / qap
        let d0 = d0Direct.replacing(with: d0FromY, where: x .>= 0.5)
        let steedMask = initialActive .& (a .< 1.0e50) .& (b .< 1.0e50) .& (d0 .> 0.05)
        let lentzMask = initialActive .& (.!steedMask)
        var result = SIMD2<Double>.zero
        if any(steedMask) {
            result = result.replacing(
                with: betaCFSteedSIMD2(x: x, a: a, b: b, d0: d0, steedMask: steedMask),
                where: steedMask)
        }

        if any(lentzMask) {
            let sx = x.replacing(with: 0.25, where: .!lentzMask)
            let sy = y.replacing(with: 0.75, where: .!lentzMask)
            let sa = a.replacing(with: 2.0, where: .!lentzMask)
            let sb = b.replacing(with: 2.0, where: .!lentzMask)
            let (ayHi, ayLo) = twoProd(sa, sy)
            let (bxHi, bxLo) = twoProd(sb, sx)
            let lamDD = SpecialMathHelpers.ddSub(SIMD2DD(hi: ayHi, lo: ayLo), SIMD2DD(hi: bxHi, lo: bxLo))
            let lam = lamDD.hi + lamDD.lo
            let b0 = (lam + 1.0) / (sa + 1.0)
            var fVal = b0.replacing(with: fpMin, where: abs(b0) .< fpMin)
            var c = fVal
            var d = SIMD2<Double>.zero
            var active = lentzMask
            let (x2, twoMinusX, sab, lamPlus1) = (sx * sx, 2.0 - sx, sa + sb, lam + 1.0)
            var (dm, am, sabm, bm) = (SIMD2<Double>.zero, sa, sab, sb)
            var denom = sa + 1.0
            var invDen = 1.0 / denom
            for m in 1...1000 {
                if !any(active) { break }
                dm += 1.0
                let invNext = 1.0 / (denom + 2.0)
                let bmSub = bm - 1.0
                let leadFactor = m == 1 ? invDen : (dm * (am * invDen))
                let aN = leadFactor * (((sabm * invDen) * bmSub) * x2)
                let bN = dm + ((dm * bmSub) * sx) * invDen + ((am + 1.0) * invNext) * (lamPlus1 + dm * twoMinusX)
                var nextD = bN + aN * d
                nextD = 1.0 / nextD.replacing(with: fpMin, where: abs(nextD) .< fpMin)
                var nextC = bN + aN / c
                nextC = nextC.replacing(with: fpMin, where: abs(nextC) .< fpMin)
                let del = nextC * nextD
                let nextF = fVal * del
                d = d.replacing(with: nextD, where: active)
                c = c.replacing(with: nextC, where: active)
                fVal = fVal.replacing(with: nextF, where: active)
                active .&= abs(del - 1.0) .>= eps
                (am, sabm, bm, denom, invDen) = (am + 1.0, sabm + 1.0, bmSub, denom + 2.0, invNext)
            }
            result = result.replacing(with: 1.0 / fVal, where: lentzMask)
        }
        return result
    }

    // MARK: - Public API: regularizedIncompleteBetaInv

    /// Evaluates the inverse regularized incomplete beta function `I_p^-1(a, b)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBetaInv(
        _ p: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>
    ) -> SIMD2<Double> {
        let isValid =
            (p .>= 0.0) .& (p .<= 1.0) .& (a .> 0.0) .& (a .< .infinity) .& (b .> 0.0) .& (b .< .infinity)
        let isZero = isValid .& (p .== 0.0)
        let isOne = isValid .& (p .== 1.0)
        let isSymHalf = isValid .& (p .== 0.5) .& (a .== b)
        let isA1 = isValid .& (.!isZero) .& (.!isOne) .& (.!isSymHalf) .& (a .== 1.0)
        let isB1 = isValid .& (.!isZero) .& (.!isOne) .& (.!isSymHalf) .& (.!isA1) .& (b .== 1.0)
        let active0 = isValid .& (.!isZero) .& (.!isOne) .& (.!isSymHalf) .& (.!isA1) .& (.!isB1)
        var res = SIMD2<Double>.zero
        if any(isA1) {
            let su = p.replacing(with: 0.5, where: .!isA1)
            let sb = b.replacing(with: 1.0, where: .!isA1)
            res = res.replacing(with: (-expm1(log1p(-su) / sb)).replacing(with: su, where: sb .== 1.0), where: isA1)
        }
        if any(isB1) {
            let su = p.replacing(with: 0.5, where: .!isB1)
            let sa = a.replacing(with: 1.0, where: .!isB1)
            res = res.replacing(with: pow(su, 1.0 / sa), where: isB1)
        }
        if any(active0) {
            let su = all(active0) ? p : p.replacing(with: SIMD2(p[1], p[0]), where: .!active0)
            let sa = all(active0) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!active0)
            let sb = all(active0) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!active0)
            let isHuge = active0 .& (min(sa, sb) .>= 1.0e38)
            let safeSa = sa.replacing(with: 1.0, where: isHuge)
            let safeSb = sb.replacing(with: 1.0, where: isHuge)
            let isPoissonB =
                active0 .& (.!isHuge) .& (sb .>= 1.0e8)
                .& ((sb .>= 1.0e38)
                    .| ((safeSa .< 1.0e38)
                        .& (max(safeSa, SIMD2<Double>(repeating: 1.0)) * safeSa.squareRoot() .< 1.0e-7 * sb)))
            let isPoissonA =
                active0 .& (.!isHuge) .& (.!isPoissonB) .& (sa .>= 1.0e8)
                .& ((sa .>= 1.0e38)
                    .| ((safeSb .< 1.0e38)
                        .& (max(safeSb, SIMD2<Double>(repeating: 1.0)) * safeSb.squareRoot() .< 1.0e-7 * sa)))
            let isBothTiny =
                active0 .& (.!isHuge) .& (.!isPoissonB) .& (.!isPoissonA) .& (sa .< 0.05) .& (sb .< 0.05)
            if _slowPath(any(isHuge)) {
                res = res.replacing(with: betaMeanSIMD2(sa, sb), where: isHuge)
            }
            if _slowPath(any(isPoissonB)) {
                let pu = all(isPoissonB) ? su : su.replacing(with: SIMD2(su[1], su[0]), where: .!isPoissonB)
                let pa = all(isPoissonB) ? sa : sa.replacing(with: SIMD2(sa[1], sa[0]), where: .!isPoissonB)
                res = res.replacing(
                    with: -expm1(-regularizedLowerGammaInv(pu, shape: pa) / (sb + 0.5 * (sa - 1.0))),
                    where: isPoissonB)
            }
            if _slowPath(any(isPoissonA)) {
                let pu = all(isPoissonA) ? su : su.replacing(with: SIMD2(su[1], su[0]), where: .!isPoissonA)
                let pb = all(isPoissonA) ? sb : sb.replacing(with: SIMD2(sb[1], sb[0]), where: .!isPoissonA)
                res = res.replacing(
                    with: exp(-regularizedUpperGammaInv(pu, shape: pb) / (sa + 0.5 * (sb - 1.0))),
                    where: isPoissonA)
            }
            if _slowPath(any(isBothTiny)) {
                res = res.replacing(
                    with: betaInvBothTinySIMD2(u: su, a: sa, b: sb, active: isBothTiny), where: isBothTiny)
            }
            let rem = active0 .& (.!isHuge) .& (.!isPoissonB) .& (.!isPoissonA) .& (.!isBothTiny)
            if any(rem) {
                let ru0 = all(rem) ? su : su.replacing(with: SIMD2(su[1], su[0]), where: .!rem)
                let ra0 = all(rem) ? sa : sa.replacing(with: SIMD2(sa[1], sa[0]), where: .!rem)
                let rb0 = all(rem) ? sb : sb.replacing(with: SIMD2(sb[1], sb[0]), where: .!rem)
                let wantUpper = ru0 .> 0.5
                let checkMid = wantUpper .& ((ra0 .< 0.25 * rb0) .| ((ra0 .< 1.0) .& (ra0 .< rb0)))
                var reflect = wantUpper .& (.!checkMid)
                if any(checkMid) {
                    let ma = all(checkMid) ? rb0 : rb0.replacing(with: SIMD2(rb0[1], rb0[0]), where: .!checkMid)
                    let mb = all(checkMid) ? ra0 : ra0.replacing(with: SIMD2(ra0[1], ra0[0]), where: .!checkMid)
                    let qHalf = regularizedIncompleteBeta(SIMD2<Double>(repeating: 0.5), a: ma, b: mb)
                    reflect .|= checkMid .& ((1.0 - ru0) .< qHalf)
                }
                let checkLowMid =
                    (.!wantUpper) .& (ru0 .>= 1.0e-12)
                    .& ((rb0 .< 0.25 * ra0) .| ((rb0 .< 1.0) .& (rb0 .< ra0)))
                var reflectLow = SIMDMask<SIMD2<Int64>>(repeating: false)
                if any(checkLowMid) {
                    let ma = all(checkLowMid) ? ra0 : ra0.replacing(with: SIMD2(ra0[1], ra0[0]), where: .!checkLowMid)
                    let mb = all(checkLowMid) ? rb0 : rb0.replacing(with: SIMD2(rb0[1], rb0[0]), where: .!checkLowMid)
                    let pHalf = regularizedIncompleteBeta(SIMD2<Double>(repeating: 0.5), a: ma, b: mb)
                    let hit = checkLowMid .& (ru0 .> pHalf)
                    reflectLow = hit
                    reflect .|= hit
                }
                let ru = ru0.replacing(with: 1.0 - ru0, where: reflect)
                let ra = ra0.replacing(with: rb0, where: reflect)
                let rb = rb0.replacing(with: ra0, where: reflect)
                let useUpper = (wantUpper .& (.!reflect)) .| reflectLow
                let exactTarget = ru0.replacing(with: 1.0 - ru0, where: wantUpper)
                let solved = solveBetaInvSIMD2(
                    u: ru, target: exactTarget, a: ra, b: rb, useUpper: useUpper, initialActive: rem)
                res = res.replacing(with: solved.replacing(with: 1.0 - solved, where: reflect), where: rem)
            }
        }

        res = res.replacing(with: 0.5, where: isSymHalf)
        res = res.replacing(with: 0.0, where: isZero)
        res = res.replacing(with: 1.0, where: isOne)
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates `I_p^-1(a, b)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBetaInv(
        _ p: SIMD4<Double>, a: SIMD4<Double>, b: SIMD4<Double>
    ) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: regularizedIncompleteBetaInv(p.lowHalf, a: a.lowHalf, b: b.lowHalf),
            highHalf: regularizedIncompleteBetaInv(p.highHalf, a: a.highHalf, b: b.highHalf)
        )
    }

    /// Evaluates `I_p^-1(a, b)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBetaInv(
        _ p: SIMD8<Double>, a: SIMD8<Double>, b: SIMD8<Double>
    ) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: regularizedIncompleteBetaInv(p.lowHalf, a: a.lowHalf, b: b.lowHalf),
            highHalf: regularizedIncompleteBetaInv(p.highHalf, a: a.highHalf, b: b.highHalf)
        )
    }

    // MARK: - Inverse Core Helpers

    @inlinable
    @inline(__always)
    static func ddLog1pSmallSIMD2(_ rDD: SIMD2DD) -> SIMD2DD {
        let r2DD = SpecialMathHelpers.ddMul(rDD, rDD)
        let r3DD = SpecialMathHelpers.ddMul(r2DD, rDD)
        let r = rDD.hi
        let r2 = r * r
        let r4 = r2 * r2
        let tHi: SIMD2<Double> = (1.0 / 6.0) - r * ((1.0 / 7.0) - r * 0.125)
        let tLo: SIMD2<Double> = -0.25 + r * (0.2 - r * tHi)
        let tail = r4 * tLo
        let halfR2 = SIMD2DD(hi: -0.5 * r2DD.hi, lo: -0.5 * r2DD.lo)
        let thirdR3 = SpecialMathHelpers.ddMul(
            r3DD,
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 1.0 / 3.0),
                lo: SIMD2<Double>(repeating: 1.8503717077085941e-17)
            )
        )
        return SpecialMathHelpers.ddAdd(
            SpecialMathHelpers.ddAdd(rDD, halfR2),
            SpecialMathHelpers.ddAdd(thirdR3, SIMD2DD(tail)))
    }

    @inlinable
    @inline(__always)
    static func ddLogSubnormalSafeSIMD2(_ x: SIMD2<Double>) -> SIMD2DD {
        let isSub = x .< Double.leastNormalMagnitude
        let nearOne = abs(x - 1.0) .< 1.0e-4
        let normX = x.replacing(with: x * 0x1.0p512, where: isSub)
        let ln2Exact = SIMD2DD(
            hi: SIMD2<Double>(repeating: 0x1.62e42fefa39efp-1),
            lo: SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-56)
        )
        let rawLn = SpecialMathHelpers.ddLogExact(SIMD2DD(normX))
        var out = rawLn.replacing(
            with: SpecialMathHelpers.ddSub(rawLn, SIMD2DD(hi: 512.0 * ln2Exact.hi, lo: 512.0 * ln2Exact.lo)),
            where: isSub)
        if _slowPath(any(nearOne)) {
            let delta = (x - 1.0).replacing(with: 0.0, where: .!nearOne)
            out = out.replacing(with: ddLog1pSmallSIMD2(SIMD2DD(delta)), where: nearOne)
        }
        return out
    }

    @inlinable
    @inline(__always)
    static func ddLog1pRatioSIMD2(_ num: SIMD2<Double>, over den: SIMD2<Double>) -> SIMD2DD {
        let big = num .> den
        var sNum = num.replacing(with: den, where: big)
        var sDen = den.replacing(with: num, where: big)
        let sub = sDen .< 1.0e-150
        if _slowPath(any(sub)) {
            sNum = sNum.replacing(with: sNum * 0x1.0p500, where: sub)
            sDen = sDen.replacing(with: sDen * 0x1.0p500, where: sub)
        }
        let smallRatio = sNum .< 1.0e-4 * sDen
        let (sumHi, sumLo) = twoSum(sDen, sNum)
        let safeSumDD = SIMD2DD(hi: sumHi, lo: sumLo).replacing(
            with: SIMD2DD(SIMD2<Double>(repeating: 1.0)), where: smallRatio)
        let safeDen = sDen.replacing(with: 1.0, where: smallRatio)
        var direct = SpecialMathHelpers.ddLogExact(SpecialMathHelpers.ddDiv(safeSumDD, SIMD2DD(safeDen)))
        if _slowPath(any(smallRatio)) {
            let sn = sNum.replacing(with: 0.0, where: .!smallRatio)
            let sd = sDen.replacing(with: 1.0, where: .!smallRatio)
            let rDD = SpecialMathHelpers.ddDiv(SIMD2DD(sn), SIMD2DD(sd))
            direct = direct.replacing(with: ddLog1pSmallSIMD2(rDD), where: smallRatio)
        }
        if _fastPath(!any(big)) { return direct }
        let shifted = SpecialMathHelpers.ddAdd(
            SpecialMathHelpers.ddSub(ddLogSubnormalSafeSIMD2(num), ddLogSubnormalSafeSIMD2(den)),
            direct)
        return direct.replacing(with: shifted, where: big)
    }

    @usableFromInline
    @inline(never)
    static func betaBothTinySeriesSIMD2(
        x: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        var term = SIMD2<Double>(repeating: 1.0)
        var sum = SIMD2<Double>.zero
        var serActive = initialActive
        for k in 1...60 {
            if !any(serActive) { break }
            let dk = Double(k)
            term *= ((dk - b) / dk) * x
            let add = term / (a + dk)
            sum += add.replacing(with: 0.0, where: .!serActive)
            serActive .&= abs(add) .> abs(sum) * 1.0e-16
        }
        return sum
    }

    @usableFromInline
    @inline(never)
    static func solveBetaBothTinySideSIMD2(
        rhsDD: SIMD2DD, a: SIMD2<Double>, b: SIMD2<Double>,
        isHiSide: Bool, active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        var res = SIMD2<Double>.zero
        var rem = initialActive
        if isHiSide {
            let tooSmall = initialActive .& (rhsDD.hi .< -40.0)
            res = res.replacing(with: 1.0, where: tooSmall)
            rem .&= .!tooSmall
        } else {
            let under = initialActive .& (rhsDD.hi .< -746.0)
            let closedForm = initialActive .& (.!under) .& (rhsDD.hi .< -40.0)
            if any(closedForm) {
                let safeRhs = rhsDD.replacing(with: SIMD2DD(.zero), where: .!closedForm)
                res = res.replacing(with: SpecialMathHelpers.expHiLo(safeRhs), where: closedForm)
            }
            rem .&= (.!under) .& (.!closedForm)
        }
        if !any(rem) { return res }
        var logVal = min(rhsDD.hi, SIMD2<Double>(repeating: -0.6931471805599453))
            .replacing(with: -1.0, where: .!rem)
        var active = rem
        for _ in 0..<16 {
            if !any(active) { break }
            let prevL = logVal
            let x = exp(logVal)
            let sVal = betaBothTinySeriesSIMD2(x: x, a: a, b: b, active: active)
            let t = a * sVal
            let corr = (log1p(t) / a).replacing(with: sVal * (1.0 - 0.5 * t), where: abs(t) .< 1.0e-12)
            let f = (logVal - rhsDD.hi) + (corr - rhsDD.lo)
            let fp = exp((b - 1.0) * log1p(-x)) / (1.0 + t)
            let step = min(max(-f / fp, SIMD2<Double>(repeating: -4.0)), SIMD2<Double>(repeating: 4.0))
            let next = min(logVal + step, SIMD2<Double>(repeating: -0.65))
            logVal = logVal.replacing(with: next, where: active)
            active .&= (abs(step) .> 2.0e-15 * max(abs(prevL), SIMD2<Double>(repeating: 1.0)))
                .& (next .!= prevL)
        }
        let val = exp(logVal)
        return res.replacing(with: isHiSide ? (1.0 - val) : val, where: rem)
    }

    @inlinable
    @inline(__always)
    static func betaBothTinyGammaPolySIMD2(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        let s = a + b
        var r = SIMD2<Double>(repeating: 2.0)
        var ap = a
        var bp = b
        var total = 0.8224670334241132 * r
        func step(_ coeff: Double) {
            r = s * r + (ap + bp)
            ap *= a
            bp *= b
            total += coeff * r
        }
        step(-0.40068563438653143)
        step(0.2705808084277845)
        step(-0.207385551028674)
        step(0.16955717699740816)
        step(-0.14404989676884614)
        step(0.125509669524743)
        step(-0.11133426586956469)
        step(0.10009945751278178)
        step(-0.09095401714582904)
        step(0.08335384054610896)
        step(-0.0769325164113522)
        step(0.0714329462953613)
        step(-0.06666870588242046)
        step(0.062500955141213)
        step(-0.05882397865868458)
        step(0.055555767627403566)
        return total
    }

    @usableFromInline
    @inline(never)
    static func betaInvBothTinySIMD2(
        u: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let safeU = u.replacing(with: 0.5, where: .!active)
        let safeA = a.replacing(with: 1.0e-12, where: .!active)
        let safeB = b.replacing(with: 1.0e-12, where: .!active)
        let gammaPoly = betaBothTinyGammaPolySIMD2(safeA, safeB)
        let lnPDD = ddLogSubnormalSafeSIMD2(safeU)
        let numLoDD = SpecialMathHelpers.ddAdd(lnPDD, ddLog1pRatioSIMD2(safeA, over: safeB))
        let loUnder = numLoDD.hi .< -746.0 * safeA
        let denLo = safeA.replacing(with: 1.0, where: loUnder)
        let rhsLoDD = SpecialMathHelpers.ddSub(
            SpecialMathHelpers.ddDiv(numLoDD.replacing(with: SIMD2DD(.zero), where: loUnder), SIMD2DD(denLo)),
            SIMD2DD(safeB * gammaPoly)
        ).replacing(with: SIMD2DD(SIMD2<Double>(repeating: -1000.0)), where: loUnder)
        let half = SIMD2<Double>(repeating: 0.5)
        let sHalf = betaBothTinySeriesSIMD2(x: half, a: safeA, b: safeB, active: active)
        let tHalf = safeA * sHalf
        let corrHalf = (log1p(tHalf) / safeA).replacing(
            with: sHalf * (1.0 - 0.5 * tHalf), where: abs(tHalf) .< 1.0e-12)
        let lhsHalf = -0.6931471805599453 + corrHalf
        let loSide = active .& (rhsLoDD.hi .<= lhsHalf)
        let hiSide = active .& (.!loSide)
        var res = SIMD2<Double>.zero
        if any(loSide) {
            res = res.replacing(
                with: solveBetaBothTinySideSIMD2(rhsDD: rhsLoDD, a: safeA, b: safeB, isHiSide: false, active: loSide),
                where: loSide)
        }
        if any(hiSide) {
            let gtHalf = safeU .> 0.5
            let tinyU = safeU .< 1.0e-35
            let (omHi, omLo) = twoDiff(SIMD2<Double>(repeating: 1.0), safeU)
            let safeOm = SIMD2DD(hi: omHi, lo: omLo).replacing(with: SIMD2DD(half), where: tinyU)
            let ln1mPDD = SpecialMathHelpers.ddLogExact(safeOm)
                .replacing(with: SpecialMathHelpers.ddLogExact(SIMD2DD(1.0 - safeU)), where: gtHalf)
                .replacing(with: SIMD2DD(-safeU), where: tinyU)
            let numHiDD = SpecialMathHelpers.ddAdd(ln1mPDD, ddLog1pRatioSIMD2(safeB, over: safeA))
            let hiUnder = numHiDD.hi .< -40.0 * safeB
            let denHi = safeB.replacing(with: 1.0, where: hiUnder)
            let rhsHiDD = SpecialMathHelpers.ddSub(
                SpecialMathHelpers.ddDiv(numHiDD.replacing(with: SIMD2DD(.zero), where: hiUnder), SIMD2DD(denHi)),
                SIMD2DD(safeA * gammaPoly)
            ).replacing(with: SIMD2DD(SIMD2<Double>(repeating: -1000.0)), where: hiUnder)
            res = res.replacing(
                with: solveBetaBothTinySideSIMD2(rhsDD: rhsHiDD, a: safeB, b: safeA, isHiSide: true, active: hiSide),
                where: hiSide)
        }
        return res
    }

    @inlinable
    @inline(__always)
    static func betaTinyFrontSIMD2(
        x: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let onlyTinyA = active .& (a .<= b)
        let onlyTinyB = active .& (a .> b)
        var front = SIMD2<Double>.zero
        if any(onlyTinyA) {
            let sa = all(onlyTinyA) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!onlyTinyA)
            let sb = all(onlyTinyA) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!onlyTinyA)
            let sx = all(onlyTinyA) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!onlyTinyA)
            let arg = sa * log(sx) + sb * log1p(-sx) - betaLnABTinySIMD2(sa, sb)
            front = front.replacing(with: sa * exp(arg), where: onlyTinyA)
        }
        if any(onlyTinyB) {
            let sa = all(onlyTinyB) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!onlyTinyB)
            let sb = all(onlyTinyB) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!onlyTinyB)
            let sx = all(onlyTinyB) ? x : x.replacing(with: SIMD2(x[1], x[0]), where: .!onlyTinyB)
            let arg = sa * log(sx) + sb * log1p(-sx) - betaLnABTinySIMD2(sb, sa)
            front = front.replacing(with: sb * exp(arg), where: onlyTinyB)
        }
        return front
    }

    @inlinable
    @inline(__always)
    static func betaInvInitStateSIMD2(
        u: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        logBeta: SIMD2DD,
        useUpper: SIMDMask<SIMD2<Int64>>,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> (x: SIMD2<Double>, active: SIMDMask<SIMD2<Int64>>) {
        let minSub = SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
        let (guess, underflowed) = betaInitialGuessSIMD2(u: u, a: a, b: b, logBeta: logBeta.hi)
        var x = guess
        var active = initialActive .& (.!underflowed)
        if _slowPath(any(underflowed)) {
            let ua = all(underflowed) ? a : a.replacing(with: SIMD2(a[1], a[0]), where: .!underflowed)
            let ub = all(underflowed) ? b : b.replacing(with: SIMD2(b[1], b[0]), where: .!underflowed)
            let probe = regularizedIncompleteBeta(minSub, a: ua, b: ub)
            let reallyZero = underflowed .& (probe .>= u)
            x = x.replacing(with: 0.0, where: reallyZero)
            active .|= underflowed .& (.!reallyZero)
            x = x.replacing(with: minSub, where: underflowed .& (.!reallyZero))
        }
        let onlyTinyB = active .& (.!useUpper) .& (b .< 1.0e-3) .& (a .>= 1.0e-3)
        if _slowPath(any(onlyTinyB)) {
            let pMax = betaTinyBSIMD2(
                x: SIMD2<Double>(repeating: 1.0.nextDown),
                oneMinusX: SIMD2<Double>(repeating: 1.0 - 1.0.nextDown),
                a: a, b: b, active: onlyTinyB)
            let reallyOne = onlyTinyB .& (pMax .<= u)
            x = x.replacing(with: 1.0, where: reallyOne)
            active .&= .!reallyOne
        }
        let smallAExact = active .& (u .< 1.0) .& (a .< 0.25) .& (x .< 4.0e-18) .& (b * x .< 4.0e-18)
        if _slowPath(any(smallAExact)) {
            let exact = betaSmallAExactSIMD2(u: u, a: a, b: b, logBeta: logBeta, active: smallAExact)
            x = x.replacing(with: exact.value, where: exact.mask)
            active .&= .!exact.mask
        }
        let logSpaceLower = active .& (.!useUpper) .& (u .< 1.0e-290)
        if _slowPath(any(logSpaceLower)) {
            let solvedLog = solveBetaLowerLogSpaceSIMD2(
                u: u, a: a, b: b, xInit: x, logBeta: logBeta, active: logSpaceLower)
            x = x.replacing(with: solvedLog, where: logSpaceLower)
            active .&= .!logSpaceLower
        }
        return (x, active)
    }

    @inlinable
    static func solveBetaInvSIMD2(
        u: SIMD2<Double>,
        target: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        useUpper: SIMDMask<SIMD2<Int64>>,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let skipLogBeta =
            (min(a, b) .>= 100.0) .& (max(a, b) .>= 256.0)
            .& (max(a, b) .< 1.0e14 * min(a, b)) .& (u .> 1.0e-12)
        let logBeta: SIMD2DD
        if all(skipLogBeta) {
            logBeta = SIMD2DD(.zero)
        } else if any(skipLogBeta) {
            let la = a.replacing(with: SIMD2(a[1], a[0]), where: skipLogBeta)
            let lb = b.replacing(with: SIMD2(b[1], b[0]), where: skipLogBeta)
            logBeta = SpecialMathHelpers.lbetaHiLo(la, lb)
        } else {
            logBeta = SpecialMathHelpers.lbetaHiLo(a, b)
        }
        let minSub = SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
        let tinyShape = initialActive .& (min(a, b) .< 0.05)
        var (x, active) = betaInvInitStateSIMD2(
            u: u, a: a, b: b, logBeta: logBeta, useUpper: useUpper, initialActive: initialActive)
        x = x.replacing(with: min(max(x, minSub), SIMD2<Double>(repeating: 0.5 - 1.0e-12)), where: useUpper)
        var lo = SIMD2<Double>.zero
        var hi = SIMD2<Double>(repeating: 1.0).replacing(with: 0.5, where: useUpper)
        var prevSpan = hi - lo
        let abScale = min(min(a, b), SIMD2<Double>(repeating: 1.0))
        let fTol = 2.0e-15 * abScale * target

        for iter in 0..<64 {
            if !any(active) { break }
            let stdActive = active .& (.!tinyShape)
            var cdf = SIMD2<Double>.zero
            var front = SIMD2<Double>.zero
            if any(stdActive) {
                (cdf, front) = betaCDFAndFrontSIMD2(
                    x: x, oneMinusX: 1.0 - x, alpha: a, beta: b,
                    logBeta: logBeta, useUpper: useUpper, active: stdActive)
            }
            let tinyActive = active .& tinyShape
            if _slowPath(any(tinyActive)) {
                let tinyLower = tinyActive .& (.!useUpper)
                let tinyUpper = tinyActive .& useUpper
                if any(tinyLower) {
                    let val = betaTinyShapeSIMD2(x: x, oneMinusX: 1.0 - x, a: a, b: b, active: tinyLower)
                    cdf = cdf.replacing(with: val, where: tinyLower)
                }
                if any(tinyUpper) {
                    let val = betaTinyShapeSIMD2(x: 1.0 - x, oneMinusX: x, a: b, b: a, active: tinyUpper)
                    cdf = cdf.replacing(with: val, where: tinyUpper)
                }
                front = front.replacing(
                    with: betaTinyFrontSIMD2(x: x, a: a, b: b, active: tinyActive),
                    where: tinyActive)
            }
            let f = (cdf - target).replacing(with: target - cdf, where: useUpper)
            active .&= abs(f) .> fTol
            if !any(active) { break }

            lo = lo.replacing(with: x, where: active .& (f .< 0.0))
            hi = hi.replacing(with: x, where: active .& (f .>= 0.0))
            let span = hi - lo
            active .&= span .> 2.0e-15 * max(minSub, x)
            if !any(active) { break }

            let omx = 1.0 - x
            let subX = (x .< 1.0e-150) .| (omx .< 1.0e-150)
            let invX = 1.0 / x.replacing(with: 1.0, where: subX)
            let inv1mX = 1.0 / omx.replacing(with: 1.0, where: subX)
            var pdf = front * (invX * inv1mX)
            var dLogPdf = (a - 1.0) * invX - (b - 1.0) * inv1mX
            var d2LogPdf = abs(a - 1.0) * (invX * invX) + abs(b - 1.0) * (inv1mX * inv1mX)
            if _slowPath(any(subX)) {
                pdf = pdf.replacing(with: front / (x * omx), where: subX)
                dLogPdf = dLogPdf.replacing(with: (a - 1.0) / x - (b - 1.0) / omx, where: subX)
                d2LogPdf = d2LogPdf.replacing(with: .infinity, where: subX)
            }
            let (next, halleyDone) = halleyBracketSIMD2(
                x: x, lo: lo, hi: hi, f: f, pdf: pdf,
                logPdfDeriv: (d1: dLogPdf, d2: d2LogPdf),
                prevSpan: prevSpan, iter: iter
            )
            prevSpan = span
            let stepDone =
                halleyDone
                .| ((abs(next - x) .<= 2.0e-15 * max(minSub, x)) .& (abs(f) .<= 4.0e-15 * max(minSub, x) * pdf))
            x = x.replacing(with: next, where: active)
            active .&= .!stepDone
        }
        return x
    }

    @usableFromInline
    @inline(never)
    static func betaSmallAExactSIMD2(
        u: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        logBeta: SIMD2DD,
        active smallAExact: SIMDMask<SIMD2<Int64>>
    ) -> (value: SIMD2<Double>, mask: SIMDMask<SIMD2<Int64>>) {
        let safeA = a.replacing(with: 0.1, where: .!smallAExact)
        let safeB = b.replacing(with: 2.0, where: .!smallAExact)
        let safeU = u.replacing(with: 0.25, where: .!smallAExact)
        let lnUDD = ddLogSubnormalSafeSIMD2(safeU)
        let isTinyA = safeA .< 1.0e-3
        let isTinyB = (.!isTinyA) .& (safeB .< 1.0e-3)
        let stdA = safeA.replacing(with: 0.1, where: isTinyA .| isTinyB)
        var lnXDD = SpecialMathHelpers.ddDiv(
            SpecialMathHelpers.ddAdd(lnUDD, SpecialMathHelpers.ddAdd(SpecialMathHelpers.logHiLo(stdA), logBeta)),
            SIMD2DD(stdA)
        )
        if any(smallAExact .& isTinyA) {
            let numDD = SpecialMathHelpers.ddAdd(lnUDD, ddLog1pRatioSIMD2(safeA, over: safeB))
            let under = numDD.hi .< -746.0 * safeA
            let denA = safeA.replacing(with: 1.0, where: under)
            let leadDD = SpecialMathHelpers.ddDiv(
                numDD.replacing(with: SIMD2DD(.zero), where: under), SIMD2DD(denA))
            let ultraTiny = safeA .< 1.0e-17
            let safeForTiny = safeA.replacing(with: 1.0e-12, where: ultraTiny)
            let remOverA = (betaLnABTinySIMD2(safeForTiny, safeB + 1.0) / safeForTiny).replacing(
                with: -(digammaSIMD2(safeB + 1.0) + 0.5772156649015329),
                where: ultraTiny)
            let lnXSmall = SpecialMathHelpers.ddAdd(leadDD, SIMD2DD(remOverA))
                .replacing(with: SIMD2DD(SIMD2<Double>(repeating: -1000.0)), where: under)
            lnXDD = lnXDD.replacing(with: lnXSmall, where: isTinyA)
        }
        if any(smallAExact .& isTinyB) {
            let tinyB = safeB.replacing(with: 1.0e-12, where: .!isTinyB)
            let numB = SpecialMathHelpers.ddAdd(
                lnUDD,
                SpecialMathHelpers.ddAdd(
                    ddLog1pRatioSIMD2(safeA, over: tinyB),
                    SIMD2DD(betaLnABTinySIMD2(tinyB, safeA + 1.0))
                )
            )
            let lnXSmallB = SpecialMathHelpers.ddDiv(numB, SIMD2DD(safeA))
            lnXDD = lnXDD.replacing(with: lnXSmallB, where: isTinyB)
        }
        let takeExact = smallAExact .& (lnXDD.hi .< -40.0)
        let xExact = SpecialMathHelpers.expHiLo(lnXDD)
        return (xExact, takeExact .& (safeB * xExact .< 4.0e-18))
    }

    @inlinable
    @inline(__always)
    static func betaAsymLogStepSIMD2(
        x: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        lnTargetDD: SIMD2DD,
        active: SIMDMask<SIMD2<Int64>>
    ) -> (f: SIMD2<Double>, step: SIMD2<Double>) {
        let ax = x.replacing(with: 0.5, where: .!active)
        let aa = a.replacing(with: 100.0, where: .!active)
        let ab = b.replacing(with: 100.0, where: .!active)
        let core = betaAsymptoticLargeCoreSIMD2(
            x: ax, a: aa, b: ab,
            useUpper: SIMDMask<SIMD2<Int64>>(repeating: false),
            clampOver: false)
        let halfLnPi = SIMD2<Double>(repeating: 0.57236494292470008707)
        let safeSum = max(core.sum, SIMD2<Double>(repeating: 1.0e-300))
        let lnRest = SpecialMathHelpers.ddSub(
            SpecialMathHelpers.logHiLo(safeSum),
            SIMD2DD(core.stirDiff + halfLnPi))
        let lnI = SpecialMathHelpers.ddSub(lnRest, core.z2DD).replacing(
            with: SIMD2DD(SIMD2<Double>(repeating: -0.6931471805599453)),
            where: core.invert)
        let fDD = SpecialMathHelpers.ddSub(lnI, lnTargetDD)
        let f = fDD.hi + fDD.lo
        let step = -f * ax * (1.0 - ax) * safeSum / (0.5 * core.h.squareRoot())
        return (f, step)
    }

    @usableFromInline
    @inline(never)
    static func betaTinyBSeriesSIMD2(
        y: SIMD2<Double>, a: SIMD2<Double>, active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        var term = SIMD2<Double>(repeating: 1.0)
        var sum = SIMD2<Double>.zero
        var serActive = initialActive
        for k in 1...80 {
            if !any(serActive) { break }
            let dk = Double(k)
            term *= ((dk - a) / dk) * y
            let add = term / dk
            sum += add.replacing(with: 0.0, where: .!serActive)
            serActive .&= abs(add) .> abs(sum) * 1.0e-16
        }
        return sum
    }

    @usableFromInline
    @inline(never)
    static func solveBetaTinyBReflectedSIMD2(
        u: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> (x: SIMD2<Double>, mask: SIMDMask<SIMD2<Int64>>) {
        let su = u.replacing(with: 1.0e-300, where: .!initialActive)
        let sa = a.replacing(with: 2.0, where: .!initialActive)
        let sb = b.replacing(with: 1.0e-300, where: .!initialActive)
        let scale = SIMD2<Double>(repeating: 0x1.0p500)
        let r = (su * scale) / (sb * scale)
        let ySplit = (sb + 1.0) / (sa + sb + 2.0)
        let tSplit = -log(ySplit)
        let invAHi = 1.0 / sa
        let invALo = SIMD2<Double>(repeating: 1.0).addingProduct(-sa, invAHi) * invAHi
        let psiRem = digammaSIMD2(sa + 1.0) + 0.5772156649015329
        let (dHi, dLo) = twoDiff(r, invAHi)
        let targetShift = (dHi + psiRem) + (dLo - invALo)
        let splitShift = tSplit - betaTinyBSeriesSIMD2(y: ySplit, a: sa, active: initialActive)
        let take = initialActive .& (targetShift .>= splitShift)
        if !any(take) { return (.zero, take) }
        var t = max(targetShift, tSplit).replacing(with: 1.0, where: .!take)
        var active = take .& (t .< 42.0)
        for _ in 0..<16 {
            if !any(active) { break }
            let prevT = t
            let y = exp(-t)
            let sVal = betaTinyBSeriesSIMD2(y: y, a: sa, active: active)
            let g = t - sVal - targetShift
            let gp = max(exp((sa - 1.0) * log1p(-y)), SIMD2<Double>(repeating: 1.0e-300))
            let step = min(max(-g / gp, SIMD2<Double>(repeating: -4.0)), SIMD2<Double>(repeating: 4.0))
            let next = max(t + step, tSplit)
            t = t.replacing(with: next, where: active)
            active .&= (abs(step) .> 2.0e-15 * max(prevT, SIMD2<Double>(repeating: 1.0)))
                .& (abs(g) .> 2.0e-15 * max(r, SIMD2<Double>(repeating: 1.0)))
                .& (next .!= prevT)
        }
        return (1.0 - exp(-t), take)
    }

    @inlinable
    @inline(__always)
    static func betaLogABForLowerLogSpaceSIMD2(
        sa: SIMD2<Double>,
        sb: SIMD2<Double>,
        lnA: SIMD2DD,
        logBeta: SIMD2DD,
        isTinyB: SIMDMask<SIMD2<Int64>>,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2DD {
        var lnABDD = SpecialMathHelpers.ddAdd(lnA, logBeta)
        if any(initialActive .& isTinyB) {
            let m = initialActive .& isTinyB
            let ta = sa.replacing(with: 2.0, where: .!m)
            let tb = sb.replacing(with: 1.0e-12, where: .!m)
            let lnBA = SIMD2DD(betaLnABTinySIMD2(tb, ta))
            let corr = SpecialMathHelpers.ddSub(lnA, SpecialMathHelpers.logHiLo(tb))
            lnABDD = lnABDD.replacing(with: SpecialMathHelpers.ddAdd(lnBA, corr), where: m)
        }
        return lnABDD
    }

    @usableFromInline
    @inline(never)
    static func solveBetaLowerLogSpaceSIMD2(
        u: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        xInit: SIMD2<Double>,
        logBeta: SIMD2DD,
        active initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let lnTargetDD = ddLogSubnormalSafeSIMD2(u.replacing(with: 1.0e-300, where: .!initialActive))
        let sa = a.replacing(with: 2.0, where: .!initialActive)
        let sb = b.replacing(with: 2.0, where: .!initialActive)
        let lnA = SpecialMathHelpers.logHiLo(sa)
        let isTinyB = sb .< 1.0e-3
        let isLargeBoth = (.!isTinyB) .& (min(sa, sb) .>= 8.0) .& (max(sa, sb) .>= 256.0)
        let lnABDD = betaLogABForLowerLogSpaceSIMD2(
            sa: sa, sb: sb, lnA: lnA, logBeta: logBeta,
            isTinyB: isTinyB, initialActive: initialActive)
        let minSub = SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
        let maxX = SIMD2<Double>(repeating: 1.0.nextDown).replacing(
            with: (sa + 1.0) / (sa + sb + 2.0), where: isTinyB)
        let mean = betaMeanSIMD2(sa, sb)
        var x = min(max(xInit, minSub), min(mean, maxX)).replacing(with: 0.25, where: .!initialActive)
        var active = initialActive
        var resTinyB = SIMD2<Double>.zero
        var tinyBMask = SIMDMask<SIMD2<Int64>>(repeating: false)
        let tinyBSub = initialActive .& isTinyB .& (sb .< 1.0e-18)
        if _slowPath(any(tinyBSub)) {
            (resTinyB, tinyBMask) = solveBetaTinyBReflectedSIMD2(u: u, a: sa, b: sb, active: tinyBSub)
            active .&= .!tinyBMask
        }

        for _ in 0..<16 {
            if !any(active) { break }
            let sx = x.replacing(with: 0.25, where: .!active)
            let sy = 1.0 - sx
            let useAsym =
                active .& (min(sa, sb) .>= BetaConstants.largeShapeBound.splat)
                .& (abs(sx - mean) .<= 0.25 * min(mean, 1.0 - mean))
            let cfAct = active .& (.!useAsym)
            var f = SIMD2<Double>.zero
            var rawStep = SIMD2<Double>.zero
            if any(cfAct) {
                let lnXDD = SpecialMathHelpers.logHiLo(sx).replacing(
                    with: SpecialMathHelpers.log1pNegHiLo(sy.replacing(with: 0.1, where: sx .< 0.75)),
                    where: sx .>= 0.75)
                let ln1mXDD = SpecialMathHelpers.logHiLo(sy).replacing(
                    with: SpecialMathHelpers.log1pNegHiLo(sx.replacing(with: 0.1, where: sy .< 0.75)),
                    where: sy .>= 0.75)
                var lnFrontOverADD = SpecialMathHelpers.ddSub(
                    SpecialMathHelpers.ddAdd(
                        SpecialMathHelpers.ddMul(SIMD2DD(sa), lnXDD),
                        SpecialMathHelpers.ddMul(SIMD2DD(sb), ln1mXDD)
                    ),
                    lnABDD
                )
                let largeAct = cfAct .& isLargeBoth
                if _slowPath(any(largeAct)) {
                    let (argDD, badRatio) = betaLargeFrontArgDD(x: sx, a: sa, b: sb, active: largeAct)
                    let useLarge = largeAct .& (.!badRatio)
                    lnFrontOverADD = lnFrontOverADD.replacing(
                        with: SpecialMathHelpers.ddSub(argDD, lnA), where: useLarge)
                }
                let cf = betaContinuedFractionSIMD2(x: sx, oneMinusX: sy, a: sa, b: sb, active: cfAct)
                let lnIDD = SpecialMathHelpers.ddAdd(
                    lnFrontOverADD, SpecialMathHelpers.logHiLo(max(cf, SIMD2<Double>(repeating: 1.0e-300))))
                let fDD = SpecialMathHelpers.ddSub(lnIDD, lnTargetDD)
                let fCf = fDD.hi + fDD.lo
                f = f.replacing(with: fCf, where: cfAct)
                rawStep = rawStep.replacing(with: -fCf * sx * sy * cf / sa, where: cfAct)
            }
            if _slowPath(any(useAsym)) {
                let asym = betaAsymLogStepSIMD2(x: sx, a: sa, b: sb, lnTargetDD: lnTargetDD, active: useAsym)
                f = f.replacing(with: asym.f, where: useAsym)
                rawStep = rawStep.replacing(with: asym.step, where: useAsym)
            }
            let maxUp = (0.5 * min(sx, sy)).replacing(
                with: 0.5 * max(mean - sx, SIMD2<Double>.zero), where: useAsym)
            let maxDown = 0.5 * sx
            let step = min(max(rawStep, -maxDown), maxUp)
            let next = min(max(sx + step, minSub), maxX)
            x = x.replacing(with: next, where: active)
            active .&= (abs(step) .> 2.0e-15 * sx) .& (abs(f) .> 2.0e-15) .& (next .!= sx)
        }
        return x.replacing(with: resTinyB, where: tinyBMask)
    }

    @inlinable
    @inline(__always)
    static func betaInitialGuessSIMD2(
        u: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        logBeta: SIMD2<Double>
    ) -> (guess: SIMD2<Double>, underflowed: SIMDMask<SIMD2<Int64>>) {
        let mean = betaMeanSIMD2(a, b)
        let tinyA = a .< 1.0e-3
        var lnGammaTerm = log(a) + logBeta
        if _slowPath(any(tinyA)) {
            let sa = a.replacing(with: 1.0e-12, where: .!tinyA)
            let sb = b.replacing(with: 2.0, where: .!tinyA)
            lnGammaTerm = lnGammaTerm.replacing(with: betaLnABTinySIMD2(sa, sb), where: tinyA)
        }
        let lnXTail = (log(u) + lnGammaTerm) / a
        let xTail = exp(lnXTail)
        let underflowed = ((lnXTail .< -744.0) .| (xTail .== 0.0)) .& ((a .< 2.0) .| (u .<= 0.01))
        let tailValid = (xTail .< .infinity) .& (xTail .> 0.0)
        let useTail =
            tailValid .& (xTail .< mean)
            .& ((a .< 2.0) .| (b .<= 0.5) .| ((min(a, b) .< 12.0) .& (u .<= 0.01))
                .| ((u .<= 1.0e-12) .& (b * xTail .< 0.25)))
        let clampedTail = min(
            max(xTail, SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)),
            SIMD2<Double>(repeating: 1.0 - 1.0e-15))

        var guess = mean.replacing(with: xTail, where: tailValid .& (xTail .< 1.0))
        let wantNormal = (a .> 0.5) .& (b .> 0.5)
        if any(wantNormal) {
            let su = u.replacing(with: 0.5, where: .!wantNormal)
            let z = 1.4142135623730950488 * erfcinv(2.0 * su)
            let r = (z * z - 3.0) / 6.0
            let safeA = max(a, SIMD2<Double>(repeating: 0.6))
            let safeB = max(b, SIMD2<Double>(repeating: 0.6))
            let s = 1.0 / (2.0 * safeA - 1.0)
            let t = 1.0 / (2.0 * safeB - 1.0)
            let h = 2.0 / (s + t)
            let w = z * (h + r).squareRoot() / h - (t - s) * (r + 5.0 / 6.0 - 2.0 / (3.0 * h))
            let approx = a / (a + b * exp(2.0 * w))
            let useNormal = wantNormal .& (approx .> 0.0) .& (approx .< 1.0)
            guess = guess.replacing(with: approx, where: useNormal)
        }
        let onlyTinyB = (b .< 1.0e-3) .& (a .>= 1.0e-3) .& (.!useTail)
        if _slowPath(any(onlyTinyB)) {
            let sub = max(u, b) .< 1.0e-150
            let su = u.replacing(with: u * 0x1.0p500, where: sub)
            let sb = b.replacing(with: b * 0x1.0p500, where: sub)
            let sa = a.replacing(with: 2.0, where: .!onlyTinyB)
            let negLogY = su / sb.replacing(with: 1.0, where: .!onlyTinyB) + digammaSIMD2(sa) + 0.5772156649015329
            let yEst = exp(-max(negLogY, SIMD2<Double>(repeating: 1.0e-6)))
            guess = guess.replacing(with: 1.0 - yEst, where: onlyTinyB .& (yEst .> 0.0) .& (yEst .< 1.0))
        }
        let clampedGuess = min(
            max(
                guess.replacing(with: clampedTail, where: useTail),
                SIMD2<Double>(repeating: Double.leastNonzeroMagnitude)
            ),
            SIMD2<Double>(repeating: 1.0.nextDown)
        )
        return (clampedGuess, underflowed)
    }
}
