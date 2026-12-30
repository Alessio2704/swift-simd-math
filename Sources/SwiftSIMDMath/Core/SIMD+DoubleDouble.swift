// MARK: - Shared Double-Double Arithmetic & Special-Function Primitives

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
        let subB = SIMDMath.abs(b.hi) .< Double.leastNormalMagnitude
        let invB = 1.0 / b.hi.replacing(with: 1.0, where: subB)
        let q1 = a.hi * invB
        let r = ddSub(a, ddMul(SIMD2DD(q1), b))
        let q2 = (r.hi + r.lo) * invB
        let (rHi, rLo) = SIMDMath.fastTwoSum(q1, q2)
        var out = SIMD2DD(hi: rHi, lo: rLo)
        if _slowPath(any(subB)) {
            let sq1 = a.hi / b.hi
            let sr = ddSub(a, ddMul(SIMD2DD(sq1), b))
            let sq2 = (sr.hi + sr.lo) / b.hi
            let (sHi, sLo) = SIMDMath.fastTwoSum(sq1, sq2)
            out = out.replacing(with: SIMD2DD(hi: sHi, lo: sLo), where: subB)
        }
        return out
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

    /// Evaluates `v^2 * (1/5 + v^2/7 + ... + v^22/27)` via Estrin pairing.
    @inlinable
    @inline(__always)
    static func logOddTailRest27(_ v2: SIMD2<Double>) -> SIMD2<Double> {
        let v4 = v2 * v2
        let v8 = v4 * v4
        let t0 = SIMD2<Double>(repeating: 1.0 / 5.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 7.0))
        let t1 = SIMD2<Double>(repeating: 1.0 / 9.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 11.0))
        let t2 = SIMD2<Double>(repeating: 1.0 / 13.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 15.0))
        let t3 = SIMD2<Double>(repeating: 1.0 / 17.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 19.0))
        let t4 = SIMD2<Double>(repeating: 1.0 / 21.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 23.0))
        let t5 = SIMD2<Double>(repeating: 1.0 / 25.0).addingProduct(v2, SIMD2<Double>(repeating: 1.0 / 27.0))
        let lo = t0.addingProduct(v4, t1)
        let mid = t2.addingProduct(v4, t3)
        let hi = t4.addingProduct(v4, t5)
        return v2 * lo.addingProduct(v8, mid.addingProduct(v8, hi))
    }

    /// Double-double `ln(1 - t)` for `t in (0, 0.25]` using `v = -t / (2 - t)`.
    @inlinable
    @inline(__always)
    static func log1pNegHiLo(_ t: SIMD2<Double>) -> SIMD2DD {
        let (dHi, dLo) = SIMDMath.twoDiff(SIMD2<Double>(repeating: 2.0), t)
        let v = ddDiv(SIMD2DD(-t), SIMD2DD(hi: dHi, lo: dLo))
        let v2 = v.hi * v.hi
        let tail = 2.0 * v.hi * v2 * logOddTailPoly(v2)
        let res = ddAdd(SIMD2DD(hi: 2.0 * v.hi, lo: 2.0 * v.lo), SIMD2DD(tail))
        let tiny = t .< 1.0e-35
        if _slowPath(any(tiny)) {
            return res.replacing(with: SIMD2DD(-t), where: tiny)
        }
        return res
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

    /// Scaled complementary error function `exp(t^2) * erfc(t)` for `t >= 0` without overflow/underflow.
    @inlinable
    @inline(__always)
    static func erfcxSIMD2(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let useCF = t .>= 10.0
        if all(useCF) {
            return erfcxLargeSIMD2(t)
        }
        let small = SIMDMath.erfc(t) * SIMDMath.exp(t * t)
        if !any(useCF) {
            return small
        }
        return small.replacing(with: erfcxLargeSIMD2(t.replacing(with: 10.0, where: .!useCF)), where: useCF)
    }

    @inlinable
    @inline(__always)
    static func erfcxLargeSIMD2(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let invT = 1.0 / t
        let invT2 = invT * invT
        var cf = SIMD2<Double>(repeating: 1.0)
        for k in stride(from: 10, through: 1, by: -1) {
            cf = 1.0 + (Double(k) * 0.5) * invT2 / cf
        }
        return (invT * (1.0 / Double.pi.squareRoot())) / cf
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

    @inlinable
    @inline(__always)
    static func ddOddRecipHorner(_ v2: SIMD2DD, tail: SIMD2<Double>) -> SIMD2DD {
        var acc = SIMD2DD(tail)
        acc = ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.1111111111111p-4),
                lo: SIMD2<Double>(repeating: 0x1.1111111111111p-60)),
            ddMul(v2, acc))
        acc = ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.3b13b13b13b14p-4),
                lo: SIMD2<Double>(repeating: -0x1.3b13b13b13b14p-58)),
            ddMul(v2, acc))
        acc = ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.745d1745d1746p-4),
                lo: SIMD2<Double>(repeating: -0x1.745d1745d1746p-59)),
            ddMul(v2, acc))
        acc = ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.c71c71c71c71cp-4),
                lo: SIMD2<Double>(repeating: 0x1.c71c71c71c71cp-58)),
            ddMul(v2, acc))
        acc = ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.2492492492492p-3),
                lo: SIMD2<Double>(repeating: 0x1.2492492492492p-57)),
            ddMul(v2, acc))
        acc = ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.999999999999ap-3),
                lo: SIMD2<Double>(repeating: -0x1.999999999999ap-57)),
            ddMul(v2, acc))
        return ddAdd(
            SIMD2DD(
                hi: SIMD2<Double>(repeating: 0x1.5555555555555p-2),
                lo: SIMD2<Double>(repeating: 0x1.5555555555555p-56)),
            ddMul(v2, acc))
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
        tail = SIMD2<Double>(repeating: 1.0 / 27.0).addingProduct(v2d, tail)
        tail = SIMD2<Double>(repeating: 1.0 / 25.0).addingProduct(v2d, tail)
        tail = SIMD2<Double>(repeating: 1.0 / 23.0).addingProduct(v2d, tail)
        tail = SIMD2<Double>(repeating: 1.0 / 21.0).addingProduct(v2d, tail)
        tail = SIMD2<Double>(repeating: 1.0 / 19.0).addingProduct(v2d, tail)
        tail = SIMD2<Double>(repeating: 1.0 / 17.0).addingProduct(v2d, tail)
        let acc = ddAdd(one, ddMul(v2, ddOddRecipHorner(v2, tail: tail)))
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
}
