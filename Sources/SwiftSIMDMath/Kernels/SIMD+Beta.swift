// MARK: - Shared Double-Double Helpers & Log-Beta Kernel (lbeta)

@usableFromInline
struct SIMD2DD {
    @usableFromInline let hi: SIMD2<Double>
    @usableFromInline let lo: SIMD2<Double>

    @inlinable @inline(__always) init(hi: SIMD2<Double>, lo: SIMD2<Double>) { (self.hi, self.lo) = (hi, lo) }
    @inlinable @inline(__always) init(_ value: SIMD2<Double>) { (self.hi, self.lo) = (value, .zero) }
    @inlinable @inline(__always)
    func replacing(with other: Self, where mask: SIMDMask<SIMD2<Int64>>) -> Self {
        Self(hi: hi.replacing(with: other.hi, where: mask), lo: lo.replacing(with: other.lo, where: mask))
    }
}

@usableFromInline
enum SpecialMathHelpers {
    @inlinable
    @inline(__always)
    static func ddAdd(_ a: SIMD2DD, _ b: SIMD2DD) -> SIMD2DD {
        let (s, e) = SIMDMath.twoSum(a.hi, b.hi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(s, e + a.lo + b.lo)
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    @inlinable @inline(__always)
    static func ddSub(_ a: SIMD2DD, _ b: SIMD2DD) -> SIMD2DD { ddAdd(a, SIMD2DD(hi: -b.hi, lo: -b.lo)) }

    @inlinable
    @inline(__always)
    static func ddMul(_ a: SIMD2DD, _ b: SIMD2DD) -> SIMD2DD {
        let (p, e) = SIMDMath.twoProd(a.hi, b.hi)
        let tail = e.addingProduct(a.hi, b.lo).addingProduct(a.lo, b.hi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(p, tail)
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    @inlinable
    @inline(__always)
    static func ddDiv(_ a: SIMD2DD, _ b: SIMD2DD) -> SIMD2DD {
        let invB = 1.0 / b.hi
        let q1 = a.hi * invB
        let r = ddSub(a, ddMul(SIMD2DD(q1), b))
        let q2 = (r.hi + r.lo) * invB
        let (rHi, rLo) = SIMDMath.fastTwoSum(q1, q2)
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    /// Subnormal-safe ~80-bit double-double `ln(x)` for positive finite `x`.
    @inlinable
    @inline(__always)
    static func logHiLo(_ x: SIMD2<Double>) -> SIMD2DD {
        let isSub = x .< SIMD2<Double>(repeating: Double.leastNormalMagnitude)
        if _fastPath(!any(isSub)) {
            return logHiLoNormal(x, table: SIMDMath.logTablePointer.pointer)
        }
        let normX = x.replacing(with: x * SIMD2<Double>(repeating: IEEE754.subnormalScale), where: isSub)
        let expAdj = SIMD2<Int64>.zero.replacing(
            with: SIMD2<Int64>(repeating: Int64(IEEE754.subnormalExpAdjust)),
            where: isSub
        )
        let reduced = SIMDMath.mantissaLogGalReduced(
            u: unsafeBitCast(normX, to: SIMD2<UInt64>.self),
            expAdjust: expAdj,
            table: SIMDMath.logTablePointer.pointer
        )
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2SplitHi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2SplitLo)
        let (s0, e0) = SIMDMath.twoSum(reduced.k * ln2Hi, reduced.hi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(s0, e0 + reduced.lo.addingProduct(reduced.k, ln2Lo))
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    /// Evaluates `exp(hi + lo)` cleanly with ~100-bit exponent precision.
    @inlinable
    @inline(__always)
    static func expHiLo(_ arg: SIMD2DD) -> SIMD2<Double> {
        let e = SIMDMath.exp(arg.hi)
        let safeLo = arg.lo.replacing(with: 0.0, where: .!(e .> 0.0) .| .!(e .< .infinity))
        return e.addingProduct(e, safeLo)
    }

    /// Double-double `lgamma(x)` for positive `x < 8.0`.
    @inlinable
    @inline(__always)
    static func lgammaSmallHiLo(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>
    ) -> SIMD2DD {
        let (valHi, valLo, isLt15) = SIMDMath.lgammaSmallCore(x, lgammaTable: lgammaTable)
        let (valS, valE) = SIMDMath.fastTwoSum(valHi, valLo)
        var smallRes = SIMD2DD(hi: valS, lo: valE)
        if any(isLt15) {
            let safeX = x.replacing(with: 1.0, where: .!isLt15)
            let isR0 = x .< SIMD2<Double>(repeating: 0.5)
            let lnArg: SIMD2DD
            if _fastPath(!any(isR0)) {
                lnArg = logHiLoNormal(safeX, table: SIMDMath.logTablePointer.pointer)
            } else {
                var argHi = safeX
                var argLo = SIMD2<Double>.zero
                let (pHi, pLo) = SIMDMath.twoSum(safeX, SIMD2<Double>(repeating: 1.0))
                let (mHi, mErr) = SIMDMath.twoProd(safeX, pHi)
                let mLo = mErr.addingProduct(safeX, pLo)
                argHi = argHi.replacing(with: mHi, where: isR0)
                argLo = argLo.replacing(with: mLo, where: isR0)
                lnArg = ddAdd(logHiLo(argHi), SIMD2DD(argLo / argHi))
            }
            smallRes = smallRes.replacing(with: ddSub(smallRes, lnArg), where: isLt15)
        }
        return smallRes
    }

    /// Double-double Stirling `lgamma(x)` for positive finite `x >= 8.0`.
    @inlinable
    @inline(__always)
    static func lgammaStirlingHiLo(_ x: SIMD2<Double>) -> SIMD2DD {
        let invX = 1.0 / x
        let rem = SIMDMath.stirlingPoly(invX * invX) * invX
        let (lnHi, lnLo) = SIMDMath.mantissaLogGalHiLo(x, table: SIMDMath.logTablePointer.pointer)
        let h = x - 0.5
        let (pHi, pErr) = SIMDMath.twoProd(h, lnHi)
        let pLo = pErr.addingProduct(h, lnLo)
        let (sHi, sErr) = SIMDMath.twoDiff(pHi, x)
        let (hHi, hErr) = SIMDMath.fastTwoSum(SIMD2<Double>(repeating: MathConstants.halfLn2PiHi), rem)
        let (cHi, cErr) = SIMDMath.twoSum(sHi, hHi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(
            cHi, cErr + sErr + hErr + pLo + MathConstants.halfLn2PiLo
        )
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    /// Double-double `lgamma(x)` for positive finite `x`.
    @inlinable
    @inline(__always)
    static func lgammaHiLo(
        _ x: SIMD2<Double>,
        lgammaTable: UnsafePointer<LgammaTableEntry>
    ) -> SIMD2DD {
        let isSmall = x .< GammaConstants.stirlingThreshold.splat
        if all(isSmall) {
            return lgammaSmallHiLo(x, lgammaTable: lgammaTable)
        }
        if !any(isSmall) {
            return lgammaStirlingHiLo(x)
        }
        let smallRes = lgammaSmallHiLo(
            x.replacing(with: 1.0, where: .!isSmall),
            lgammaTable: lgammaTable
        )
        let largeRes = lgammaStirlingHiLo(x.replacing(with: 10.0, where: isSmall))
        return largeRes.replacing(with: smallRes, where: isSmall)
    }

    /// Asymptotic Stirling remainder series (`< 1e-18` for `a >= 8.0`).
    @inlinable
    @inline(__always)
    static func stirlingSeries(_ a: SIMD2<Double>) -> SIMD2<Double> {
        stirlingSeriesFromInv(1.0 / a)
    }

    /// Evaluates the asymptotic 7-term minimax Stirling remainder series from a precomputed `inv = 1 / a`.
    @inlinable
    @inline(__always)
    static func stirlingSeriesFromInv(_ inv: SIMD2<Double>) -> SIMD2<Double> {
        SIMDMath.stirlingPoly(inv * inv) * inv
    }

    /// Odd-power series `1/3 + v^2/5 + v^4/7 + ... + v^14/17` for `log((1+v)/(1-v)) - 2v = 2*v^3*poly(v^2)`.
    @inlinable
    @inline(__always)
    static func logOddTailPoly(_ v2: SIMD2<Double>) -> SIMD2<Double> {
        let v4 = v2 * v2
        let v8 = v4 * v4
        let q01 = SIMD2<Double>(repeating: 1.0 / 3.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 5.0))
        let q23 = SIMD2<Double>(repeating: 1.0 / 7.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 9.0))
        let q45 = SIMD2<Double>(repeating: 1.0 / 11.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 13.0))
        let q67 = SIMD2<Double>(repeating: 1.0 / 15.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 17.0))
        let q03 = q01.addingProduct(q23, v4)
        let q47 = q45.addingProduct(q67, v4)
        return q03.addingProduct(q47, v8)
    }

    /// Double-double `ln(1 - t)` for `t in (0, 0.25]` using `v = -t / (2 - t)`.
    @inlinable
    @inline(__always)
    static func log1pNegHiLo(_ t: SIMD2<Double>) -> SIMD2DD {
        let (dHi, dLo) = SIMDMath.twoDiff(SIMD2<Double>(repeating: 2.0), t)
        let v = ddDiv(SIMD2DD(-t), SIMD2DD(hi: dHi, lo: dLo))
        let v2 = v.hi * v.hi
        let tail = 2.0 * v.hi * v2 * logOddTailPoly(v2)
        return ddAdd(SIMD2DD(hi: 2.0 * v.hi, lo: 2.0 * v.lo), SIMD2DD(tail))
    }
}

extension SpecialMathHelpers {
    /// Fast ~80-bit double-double `ln(x)` for positive finite normal `x` (skips subnormal check).
    @inlinable
    @inline(__always)
    static func logHiLoNormal(_ x: SIMD2<Double>, table: UnsafePointer<LogTableEntry>) -> SIMD2DD {
        let reduced = SIMDMath.mantissaLogGalReduced(
            u: unsafeBitCast(x, to: SIMD2<UInt64>.self),
            expAdjust: .zero,
            table: table
        )
        let ln2Hi = SIMD2<Double>(repeating: MathConstants.ln2SplitHi)
        let ln2Lo = SIMD2<Double>(repeating: MathConstants.ln2SplitLo)
        let (s0, e0) = SIMDMath.twoSum(reduced.k * ln2Hi, reduced.hi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(s0, e0 + reduced.lo.addingProduct(reduced.k, ln2Lo))
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    @inlinable @inline(__always)
    static func sterbenzDiv(_ num: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>, _ bLo: SIMD2<Double>)
        -> SIMD2DD
    {
        let (denHi, denErr) = SIMDMath.twoSum(a, b)
        let invDen = 1.0 / denHi
        let vHi = num * invDen
        let (vpHi, vpErr) = SIMDMath.twoProd(vHi, denHi)
        return SIMD2DD(hi: vHi, lo: ((num - vpHi) - vpErr.addingProduct(vHi, denErr + bLo)) * invDen)
    }

    @inlinable @inline(__always)
    static func logHiLoLarge(_ x: SIMD2<Double>, table: UnsafePointer<LogTableEntry>) -> SIMD2DD {
        let red = SIMDMath.mantissaLogGalReduced(
            u: unsafeBitCast(x, to: SIMD2<UInt64>.self), expAdjust: .zero, table: table)
        let (s0, e0) = SIMDMath.fastTwoSum(red.k * MathConstants.ln2SplitHi, red.hi)
        let (rHi, rLo) = SIMDMath.fastTwoSum(s0, e0 + red.lo.addingProduct(red.k, MathConstants.ln2SplitLo))
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    @inlinable
    @inline(__always)
    static func ddSqrt(_ a: SIMD2DD) -> SIMD2DD {
        let s = a.hi.squareRoot()
        let (p, e) = SIMDMath.twoProd(s, s)
        let r = ddSub(a, SIMD2DD(hi: p, lo: e))
        let (rHi, rLo) = SIMDMath.fastTwoSum(s, (r.hi + r.lo) / (2.0 * s))
        return SIMD2DD(hi: rHi, lo: rLo)
    }

    /// ~100-bit double-double `ln(hi + lo)` for positive finite `x` (used only in `lbeta` cancellation cold path).
    @inlinable
    static func ddLogExact(_ x: SIMD2DD) -> SIMD2DD {
        let bits = unsafeBitCast(x.hi, to: SIMD2<UInt64>.self)
        let rawExp = unsafeBitCast((bits &>> 52) & 0x7FF, to: SIMD2<Int64>.self) &- 1022
        let mantHi = unsafeBitCast((bits & 0x000F_FFFF_FFFF_FFFF) | 0x3FE0_0000_0000_0000, to: SIMD2<Double>.self)
        let scaleBits = unsafeBitCast(1023 &- rawExp, to: SIMD2<UInt64>.self) &<< 52
        let mantLo = x.lo * unsafeBitCast(scaleBits, to: SIMD2<Double>.self)
        let bump = mantHi .< SIMD2<Double>(repeating: 0.7071067811865476)
        let mHi = mantHi.replacing(with: mantHi * 2.0, where: bump)
        let mLo = mantLo.replacing(with: mantLo * 2.0, where: bump)
        let k = SIMD2<Double>(rawExp.replacing(with: rawExp &- 1, where: bump))
        let r = ddSqrt(SIMD2DD(hi: mHi, lo: mLo))
        let one = SIMD2DD(SIMD2<Double>(repeating: 1.0))
        let v = ddDiv(ddSub(r, one), ddAdd(r, one))
        let v2 = ddMul(v, v)
        let v2d = v2.hi
        var tail = SIMD2<Double>(repeating: 1.0 / 29.0)
        for d in [27.0, 25.0, 23.0, 21.0, 19.0, 17.0] {
            tail = SIMD2<Double>(repeating: 1.0 / d).addingProduct(v2d, tail)
        }
        var acc = SIMD2DD(tail)
        for d in [15.0, 13.0, 11.0, 9.0, 7.0, 5.0, 3.0] {
            let c = ddDiv(one, SIMD2DD(SIMD2<Double>(repeating: d)))
            acc = ddAdd(c, ddMul(v2, acc))
        }
        acc = ddAdd(one, ddMul(v2, acc))
        let fourV = SIMD2DD(hi: v.hi * 4.0, lo: v.lo * 4.0)
        let ln2Exact = SIMD2DD(
            hi: SIMD2<Double>(repeating: 0x1.62e42fefa39efp-1),
            lo: SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-56)
        )
        return ddAdd(ddMul(fourV, acc), ddMul(SIMD2DD(k), ln2Exact))
    }

    @inlinable
    static func ddStirlingRemainder(_ x: SIMD2DD) -> SIMD2DD {
        let one = SIMD2DD(SIMD2<Double>(repeating: 1.0))
        let inv = ddDiv(one, x)
        let w = ddMul(inv, inv)
        let wd = w.hi
        var remD = SIMD2<Double>(repeating: 854_513.0 / 63_756.0)
        remD = SIMD2<Double>(repeating: -174_611.0 / 125_400.0).addingProduct(wd, remD)
        remD = SIMD2<Double>(repeating: 43_867.0 / 244_188.0).addingProduct(wd, remD)
        remD = SIMD2<Double>(repeating: -3617.0 / 122_400.0).addingProduct(wd, remD)
        remD = SIMD2<Double>(repeating: 1.0 / 156.0).addingProduct(wd, remD)
        var acc = SIMD2DD(remD)
        let coeffs: [(Double, Double)] = [
            (-691.0, 360_360.0), (1.0, 1188.0), (-1.0, 1680.0),
            (1.0, 1260.0), (-1.0, 360.0), (1.0, 12.0)
        ]
        for (num, den) in coeffs {
            let c = ddDiv(SIMD2DD(SIMD2<Double>(repeating: num)), SIMD2DD(SIMD2<Double>(repeating: den)))
            acc = ddAdd(c, ddMul(w, acc))
        }
        return ddMul(inv, acc)
    }

    @inlinable
    static func ddLgammaShifted24(_ x: SIMD2DD) -> SIMD2DD {
        var prod = SIMD2DD(SIMD2<Double>(repeating: 1.0))
        for k in 0..<24 {
            prod = ddMul(prod, ddAdd(x, SIMD2DD(SIMD2<Double>(repeating: Double(k)))))
        }
        let x24 = ddAdd(x, SIMD2DD(SIMD2<Double>(repeating: 24.0)))
        let lnX = ddLogExact(x24)
        let h = ddSub(x24, SIMD2DD(SIMD2<Double>(repeating: 0.5)))
        let halfLn2Pi = SIMD2DD(
            hi: SIMD2<Double>(repeating: MathConstants.halfLn2PiHi),
            lo: SIMD2<Double>(repeating: MathConstants.halfLn2PiLo)
        )
        let lg24 = ddAdd(ddAdd(ddSub(ddMul(h, lnX), x24), halfLn2Pi), ddStirlingRemainder(x24))
        return ddSub(lg24, ddLogExact(prod))
    }

    @usableFromInline
    @inline(never)
    static func lbetaOneLargeCancellationHiLo(_ slo: SIMD2<Double>, _ shi: SIMD2<Double>) -> SIMD2DD {
        let (sumHi, sumLo) = SIMDMath.twoSum(shi, slo)
        let sumDD = SIMD2DD(hi: sumHi, lo: sumLo)
        let v = ddDiv(SIMD2DD(slo), ddAdd(SIMD2DD(shi), sumDD))
        let v2 = ddMul(v, v)
        let v2d = v2.hi
        var tailD = SIMD2<Double>(repeating: 1.0 / 25.0)
        for d in [23.0, 21.0, 19.0, 17.0] {
            tailD = SIMD2<Double>(repeating: 1.0 / d).addingProduct(v2d, tailD)
        }
        let one = SIMD2DD(SIMD2<Double>(repeating: 1.0))
        var oddTail = SIMD2DD(tailD)
        for d in [15.0, 13.0, 11.0, 9.0, 7.0, 5.0, 3.0] {
            let c = ddDiv(one, SIMD2DD(SIMD2<Double>(repeating: d)))
            oddTail = ddAdd(c, ddMul(v2, oddTail))
        }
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
            let lgA = lgammaSmallHiLo(a, lgammaTable: lgammaTable)
            let lgB = lgammaSmallHiLo(b, lgammaTable: lgammaTable)
            let (sumHi, sumLo) = SIMDMath.twoSum(a, b)
            var lgSum = lgammaHiLo(sumHi, lgammaTable: lgammaTable)
            if _slowPath(any(sumLo .!= 0.0)) {
                lgSum = lbetaPsiCorrection(sumHi, sumLo, lgSum: lgSum)
            }
            let (abHi, abErr) = SIMDMath.twoSum(lgA.hi, lgB.hi)
            let (sHi, sErr) = SIMDMath.twoDiff(abHi, lgSum.hi)
            let (rHi, rLo) = SIMDMath.fastTwoSum(sHi, sErr + abErr + lgA.lo + lgB.lo - lgSum.lo)
            var res = SIMD2DD(hi: rHi, lo: rLo)
            let isOneOne = (a .== 1.0) .& (b .== 1.0)
            let nearZero = (SIMDMath.abs(res.hi) .< 0.025) .& (.!isOneOne)
            if any(nearZero) {
                let sa = a.replacing(with: 2.0, where: .!nearZero)
                let sb = b.replacing(with: 2.0, where: .!nearZero)
                res = res.replacing(with: lbetaSmallCancellationHiLo(sa, sb), where: nearZero)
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
        var res = ddSub(
            ddAdd(lgammaHiLo(slo, lgammaTable: lgammaTable), lgammaHiLo(shi, lgammaTable: lgammaTable)), lgSum)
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
        let (sumHi, sumLo) = SIMDMath.twoSum(shi, slo)
        let invSum = 1.0 / sumHi
        let v = sterbenzDiv(slo, shi, sumHi, sumLo)
        let v2 = v.hi * v.hi
        let tail1p = 2.0 * v.hi * v2 * logOddTailPoly(v2)
        let stirDiff = stirlingSeriesFromInv(invSum) - stirlingSeries(shi)
        let lnSum0 = logHiLoLarge(sumHi, table: logTable)
        let (pLnHi, pLnErr) = SIMDMath.twoProd(slo, lnSum0.hi)
        let pLnLo = pLnErr.addingProduct(slo, lnSum0.lo.addingProduct(sumLo, invSum))
        let (pVHi, pVErr) = SIMDMath.twoProd(slo, v.hi)
        let pVLo = pVErr.addingProduct(slo, v.lo)
        let lgSlo = lgammaSmallHiLo(slo, lgammaTable: lgammaTable)
        let (s0Hi, s0Err) = SIMDMath.twoDiff(lgSlo.hi, pLnHi)
        let (s1Hi, s1Err) = SIMDMath.twoSum(s0Hi, pVHi)
        let (s2Hi, s2Err) = SIMDMath.twoSum(s1Hi, v.hi)
        let (s3Hi, s3Err) = SIMDMath.twoSum(s2Hi, (0.5 - shi) * tail1p)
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
    static func lbetaBothLargeHiLo(
        _ sa: SIMD2<Double>, _ sb: SIMD2<Double>, logTable: UnsafePointer<LogTableEntry>
    ) -> SIMD2DD {
        let (sumHi, sumLo) = SIMDMath.twoSum(sa, sb)
        let invSum = 1.0 / sumHi
        let lnSa = logHiLoLarge(sa, table: logTable)
        let lnSum0 = logHiLoLarge(sumHi, table: logTable)
        let (lnSumHi, lnSumLo) = (lnSum0.hi, lnSum0.lo.addingProduct(sumLo, invSum))
        let smallMu = (4.0 * sa) .<= sumHi
        let (ln1mHi, ln1mLo, halfDiff): (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)
        if all(smallMu) {
            let v = sterbenzDiv(-sa, sumHi, sb, sumLo)
            let v2 = v.hi * v.hi
            let (tHi, tErr) = SIMDMath.fastTwoSum(2.0 * v.hi, 2.0 * v.hi * v2 * logOddTailPoly(v2))
            let (sHi, sLo) = SIMDMath.fastTwoSum(tHi, tErr + 2.0 * v.lo)
            (ln1mHi, ln1mLo, halfDiff) = (sHi, sLo, -lnSa.hi - sHi)
        } else {
            let lnSb = logHiLoLarge(sb, table: logTable)
            let (dBHi, dBErr) = SIMDMath.twoDiff(lnSb.hi, lnSumHi)
            if !any(smallMu) {
                (ln1mHi, ln1mLo, halfDiff) = (dBHi, dBErr + (lnSb.lo - lnSumLo), (lnSumHi - lnSa.hi) - lnSb.hi)
            } else {
                let (dHi, dLo) = SIMDMath.fastTwoSum(dBHi, dBErr + (lnSb.lo - lnSumLo))
                let vSa = -sa.replacing(with: 1.0, where: .!smallMu)
                let vSb = sb.replacing(with: 1024.0, where: .!smallMu)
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
        let (pAHi, pAErr) = SIMDMath.twoProd(sa, dAHi)
        let pALo = pAErr.addingProduct(sa, dALo)
        let (pBHi, pBErr) = SIMDMath.twoProd(sb, ln1mHi)
        let pBLo = pBErr.addingProduct(sb, ln1mLo)
        let (abHi, abErr) = SIMDMath.twoSum(pAHi, pBHi)
        let stirDiff = stirlingSeries(sa) + stirlingSeries(sb) - stirlingSeriesFromInv(invSum)
        let halfLog = MathConstants.halfLn2PiHi + 0.5 * halfDiff
        let (sHi, sErr) = SIMDMath.twoSum(abHi, halfLog)
        let (rHi, rLo) = SIMDMath.fastTwoSum(
            sHi, sErr + abErr + pALo + pBLo + stirDiff + MathConstants.halfLn2PiLo
        )
        return SIMD2DD(hi: rHi, lo: rLo)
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
            let sx: SIMD2<Double>
            let sa: SIMD2<Double>
            let sb: SIMD2<Double>
            if all(remInterior) {
                sx = x
                sa = a
                sb = b
            } else {
                sx = x.replacing(with: SIMD2(x[1], x[0]), where: .!remInterior)
                sa = a.replacing(with: SIMD2(a[1], a[0]), where: .!remInterior)
                sb = b.replacing(with: SIMD2(b[1], b[0]), where: .!remInterior)
            }
            let s1mX = 1.0 - sx
            let logBeta = SpecialMathHelpers.lbetaHiLo(sa, sb)
            let (cdf, _) = betaCDFAndFrontSIMD2(
                x: sx, oneMinusX: s1mX, alpha: sa, beta: sb, logBeta: logBeta,
                useUpper: SIMDMask<SIMD2<Int64>>(repeating: false), active: remInterior
            )
            res = res.replacing(with: cdf, where: remInterior)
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

    /// Evaluates the inverse regularized incomplete beta function `I_p^-1(a, b)` on `SIMD2<Double>`.
    @inlinable
    @inline(__always)
    public static func regularizedIncompleteBetaInv(
        _ p: SIMD2<Double>, a: SIMD2<Double>, b: SIMD2<Double>
    ) -> SIMD2<Double> {
        let isValid =
            (p .>= 0.0) .& (p .<= 1.0)
            .& (a .> 0.0) .& (a .< .infinity)
            .& (b .> 0.0) .& (b .< .infinity)
        let isZero = isValid .& (p .== 0.0)
        let isOne = isValid .& (p .== 1.0)
        let isA1 = isValid .& (.!isZero) .& (.!isOne) .& (a .== 1.0)
        let isB1 = isValid .& (.!isZero) .& (.!isOne) .& (.!isA1) .& (b .== 1.0)
        let active0 = isValid .& (.!isZero) .& (.!isOne) .& (.!isA1) .& (.!isB1)

        var res = SIMD2<Double>.zero
        if any(isA1) {
            let su = p.replacing(with: 0.5, where: .!isA1)
            let sb = b.replacing(with: 1.0, where: .!isA1)
            let val = (-expm1(log1p(-su) / sb)).replacing(with: su, where: sb .== 1.0)
            res = res.replacing(with: val, where: isA1)
        }
        if any(isB1) {
            let su = p.replacing(with: 0.5, where: .!isB1)
            let sa = a.replacing(with: 1.0, where: .!isB1)
            res = res.replacing(with: pow(su, 1.0 / sa), where: isB1)
        }
        if any(active0) {
            let su: SIMD2<Double>
            let sa: SIMD2<Double>
            let sb: SIMD2<Double>
            if all(active0) {
                su = p
                sa = a
                sb = b
            } else {
                su = p.replacing(with: SIMD2(p[1], p[0]), where: .!active0)
                sa = a.replacing(with: SIMD2(a[1], a[0]), where: .!active0)
                sb = b.replacing(with: SIMD2(b[1], b[0]), where: .!active0)
            }
            let wantUpper = su .> 0.5
            let checkMid = active0 .& wantUpper .& ((sa .< 0.25 * sb) .| ((sa .< 1.0) .& (sa .< sb)))
            var reflect = wantUpper .& (.!checkMid)
            if any(checkMid) {
                let pHalf = regularizedIncompleteBeta(SIMD2<Double>(repeating: 0.5), a: sa, b: sb)
                reflect .|= checkMid .& (su .> pHalf)
            }
            let ru = su.replacing(with: 1.0 - su, where: reflect)
            let ra = sa.replacing(with: sb, where: reflect)
            let rb = sb.replacing(with: sa, where: reflect)
            let useUpper = wantUpper .& (.!reflect)
            let solved = solveBetaInvSIMD2(u: ru, a: ra, b: rb, useUpper: useUpper, initialActive: active0)
            res = res.replacing(with: solved.replacing(with: 1.0 - solved, where: reflect), where: active0)
        }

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

    // MARK: - Core Beta Helpers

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
        let fastFront =
            (.!useUpper) .& (alpha .>= 0.5) .& (beta .>= 0.5)
            .& (alpha .< 16.0) .& (beta .< 16.0) .& (x .> 0.01) .& (oneMinusX .> 0.01)
        let front: SIMD2<Double>
        if all(fastFront) {
            front = exp(alpha * log(x) + beta * log(oneMinusX) - logBeta.hi)
        } else {
            var ddFront = SIMD2<Double>.zero
            if any(fastFront) {
                let sx = x.replacing(with: 0.5, where: .!fastFront)
                let sy = oneMinusX.replacing(with: 0.5, where: .!fastFront)
                let val = exp(alpha * log(sx) + beta * log(sy) - logBeta.hi)
                ddFront = ddFront.replacing(with: val, where: fastFront)
            }
            let slowFront = .!fastFront
            if any(slowFront) {
                let sx = x.replacing(with: 0.5, where: .!slowFront)
                let sy = oneMinusX.replacing(with: 0.5, where: .!slowFront)
                let (omxHi, omxLo) = twoDiff(SIMD2<Double>(repeating: 1.0), sx)
                let smallX = (sx .<= 0.125) .& (beta .> 4.0)
                let small1mX = (sy .<= 0.125) .& (alpha .> 4.0)
                var logX =
                    all(small1mX)
                    ? SpecialMathHelpers.log1pNegHiLo(sy)
                    : SpecialMathHelpers.logHiLo(sx)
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
                let (p1Hi, p1Err) = twoProd(alpha, logX.hi)
                let p1Lo = p1Err.addingProduct(alpha, logX.lo)
                let (p2Hi, p2Err) = twoProd(beta, log1mX.hi)
                let p2Lo = p2Err.addingProduct(beta, log1mX.lo)
                let (s1Hi, s1Err) = twoSum(p1Hi, p2Hi)
                let (eHi, eErr) = twoDiff(s1Hi, logBeta.hi)
                let (argHi, argLo) = twoSum(eHi, eErr + s1Err + p1Lo + p2Lo - logBeta.lo)
                ddFront = ddFront.replacing(
                    with: SpecialMathHelpers.expHiLo(SIMD2DD(hi: argHi, lo: argLo)),
                    where: slowFront
                )
            }
            front = ddFront
        }
        let reflectThreshold = ((alpha + 1.0) / (alpha + beta + 2.0)).replacing(
            with: (alpha + 0.5) / (alpha + beta + 1.0),
            where: (.!useUpper) .& (beta .< 1.0) .& (alpha .> 1.0)
        )
        let reflect =
            (x .>= reflectThreshold)
            .| (useUpper .& (alpha .< 1.0) .& (x .>= (alpha + 0.5) / (alpha + beta + 1.0)))
        let cfX = x.replacing(with: oneMinusX, where: reflect)
        let cfY = oneMinusX.replacing(with: x, where: reflect)
        let cfA = alpha.replacing(with: beta, where: reflect)
        let cfB = beta.replacing(with: alpha, where: reflect)
        let cf = betaContinuedFractionSIMD2(x: cfX, oneMinusX: cfY, a: cfA, b: cfB, active: active)
        let raw = front * cf / cfA
        let folded = raw.replacing(with: 1.0 - raw, where: reflect .!= useUpper)
        let clamped = min(max(folded, SIMD2<Double>.zero), SIMD2<Double>(repeating: 1.0))
        return (clamped, front)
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
        let qam = a - 1.0
        let c1 = qab * x / qap
        let d0Direct = 1.0 - c1
        let d0FromY = (1.0 - b).addingProduct(qab, y) / qap
        let d0 = d0Direct.replacing(with: d0FromY, where: x .>= 0.5)
        let steedMask = initialActive .& (a .< 1.0e50) .& (b .< 1.0e50) .& (d0 .> 1.0e-4)
        let lentzMask = initialActive .& (.!steedMask)
        var result = SIMD2<Double>.zero

        if any(steedMask) {
            let sx = x.replacing(with: 0.1, where: .!steedMask)
            let sa = a.replacing(with: 2.0, where: .!steedMask)
            let sb = b.replacing(with: 2.0, where: .!steedMask)
            let sQab = sa + sb
            let sQap = sa + 1.0
            let sQam = sa - 1.0
            let sC1 = sQab * sx / sQap
            let sD0 = d0.replacing(with: 1.0, where: .!steedMask)
            var d = 1.0 / sD0
            var w = sC1 * d * d
            var h = d
            var active = steedMask
            var dm = SIMD2<Double>.zero
            var p0 = sQam
            var p1 = sa
            var p2 = sQap
            var bm = sb
            var am = sa
            var qabm = sQab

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
                let qSafe = qRaw.replacing(with: fpMin, where: abs(qRaw) .< fpMin)
                let invQ = 1.0 / qSafe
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
            result = result.replacing(with: h, where: steedMask)
        }

        if any(lentzMask) {
            var c = SIMD2<Double>(repeating: 1.0)
            var d = 1.0 / d0.replacing(with: fpMin, where: abs(d0) .< fpMin)
            var h = d
            var active = lentzMask
            var dm = SIMD2<Double>.zero

            for _ in 1...1000 {
                if !any(active) { break }
                dm += 1.0
                let m2 = 2.0 * dm
                let aaEven = dm * (b - dm) * x / ((qam + m2) * (a + m2))
                var nextD = 1.0 + aaEven * d
                nextD = 1.0 / nextD.replacing(with: fpMin, where: abs(nextD) .< fpMin)
                var nextC = 1.0 + aaEven / c
                nextC = nextC.replacing(with: fpMin, where: abs(nextC) .< fpMin)
                var nextH = h * nextD * nextC

                let aaOdd = -(a + dm) * (qab + dm) * x / ((a + m2) * (qap + m2))
                nextD = 1.0 + aaOdd * nextD
                nextD = 1.0 / nextD.replacing(with: fpMin, where: abs(nextD) .< fpMin)
                nextC = 1.0 + aaOdd / nextC
                nextC = nextC.replacing(with: fpMin, where: abs(nextC) .< fpMin)
                let del = nextD * nextC
                nextH *= del

                d = d.replacing(with: nextD, where: active)
                c = c.replacing(with: nextC, where: active)
                h = h.replacing(with: nextH, where: active)
                active .&= abs(del - 1.0) .>= eps
            }
            result = result.replacing(with: h, where: lentzMask)
        }
        return result
    }

    @inlinable
    static func solveBetaInvSIMD2(
        u: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        useUpper: SIMDMask<SIMD2<Int64>>,
        initialActive: SIMDMask<SIMD2<Int64>>
    ) -> SIMD2<Double> {
        let logBeta = SpecialMathHelpers.lbetaHiLo(a, b)
        let target = u.replacing(with: 1.0 - u, where: useUpper)
        let minPos = SIMD2<Double>(repeating: Double.leastNormalMagnitude)
        var x = betaInitialGuessSIMD2(u: u, a: a, b: b, logBeta: logBeta.hi)
        x = x.replacing(with: min(max(x, minPos), SIMD2<Double>(repeating: 0.5 - 1.0e-12)), where: useUpper)
        var active = initialActive
        var lo = SIMD2<Double>.zero
        var hi = SIMD2<Double>(repeating: 1.0).replacing(with: 0.5, where: useUpper)
        var prevSpan = hi - lo
        let abScale = min(min(a, b), SIMD2<Double>(repeating: 1.0))
        let fTol = 2.0e-15 * abScale * max(target, SIMD2<Double>(repeating: 1.0e-300))

        for iter in 0..<64 {
            if !any(active) { break }
            let (cdf, front) = betaCDFAndFrontSIMD2(
                x: x, oneMinusX: 1.0 - x, alpha: a, beta: b,
                logBeta: logBeta, useUpper: useUpper, active: active)
            let f = (cdf - target).replacing(with: target - cdf, where: useUpper)
            active .&= abs(f) .> fTol
            if !any(active) { break }

            lo = lo.replacing(with: x, where: active .& (f .< 0.0))
            hi = hi.replacing(with: x, where: active .& (f .>= 0.0))
            let span = hi - lo
            active .&= span .> 2.0e-15 * max(minPos, x)
            if !any(active) { break }

            let pdf = front / (x * (1.0 - x))
            let dLogPdf = (a - 1.0) / x - (b - 1.0) / (1.0 - x)
            let (next, halleyDone) = halleyBracketSIMD2(
                x: x, lo: lo, hi: hi, f: f, pdf: pdf, dLogPdf: dLogPdf,
                prevSpan: prevSpan, iter: iter
            )
            prevSpan = span
            let stepDone = halleyDone .| (abs(next - x) .<= 2.0e-15 * max(minPos, x))
            x = x.replacing(with: next, where: active)
            active .&= .!stepDone
        }
        return x
    }

    @inlinable
    @inline(__always)
    static func betaInitialGuessSIMD2(
        u: SIMD2<Double>,
        a: SIMD2<Double>,
        b: SIMD2<Double>,
        logBeta: SIMD2<Double>
    ) -> SIMD2<Double> {
        let mean = a / (a + b)
        let xTail = exp((log(u * a) + logBeta) / a)
        let tailValid = (xTail .< .infinity) .& (xTail .> 0.0)
        let useTail = tailValid .& (xTail .< mean) .& ((a .< 2.0) .| (b .<= 0.5) .| (u .<= 0.01))
        let clampedTail = min(
            max(xTail, SIMD2<Double>(repeating: Double.leastNormalMagnitude)),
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
        return guess.replacing(with: clampedTail, where: useTail)
    }
}
