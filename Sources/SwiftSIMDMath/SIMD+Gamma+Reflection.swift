// MARK: - Vectorized Mixed-Sign Reflection & Compensated Ratio Helpers for lgamma / tgamma

extension SIMDMath {
    /// Vectorized `lgamma(x)` for mixed positive normal and negative non-integer lanes in `(-160, 2^996)`.
    @inline(__always)
    static func lgammaMixedReflection(
        _ x: SIMD2<Double>,
        isFastNeg: SIMDMask<SIMD2<Int64>>,
        frac: SIMD2<Double>
    ) -> SIMD2<Double> {
        let posArg = x.replacing(with: SIMD2<Double>(repeating: 1.0) - x, where: isFastNeg)
        let lg = lgammaPositiveFast(posArg)
        let safeFrac = frac.replacing(with: SIMD2<Double>(repeating: 0.5), where: .!isFastNeg)
        let sinPiF = evalSinPiHalfSIMD2(safeFrac)
        let (lnM, expInt) = mantissaLog(sinPiF)
        let lnSin = combineNaturalLog(lnM: lnM, expInt: expInt)
        let a = SIMD2<Double>(repeating: 1.14472988584940017) - lnSin
        let negRes = a - lg
        var out = lg.replacing(with: negRes, where: isFastNeg)

        let needsExact = isFastNeg .& (Self.abs(negRes) .< SIMD2<Double>(repeating: 0.30) * (a + Self.abs(lg)))
        if any(needsExact) {
            var rHi = SIMD2<Double>(repeating: 1.0)
            var rCorr = SIMD2<Double>.zero
            if needsExact[0] {
                (rHi[0], rCorr[0]) = lgammaReflectionRatioAndCorr(absX: -x[0], frac: frac[0])
            }
            if needsExact[1] {
                (rHi[1], rCorr[1]) = lgammaReflectionRatioAndCorr(absX: -x[1], frac: frac[1])
            }
            let (exactLnM, exactExpInt) = mantissaLog(rHi)
            let exactOut = combineNaturalLog(lnM: exactLnM, expInt: exactExpInt) + rCorr
            out = out.replacing(with: exactOut, where: needsExact)
        }
        return out
    }

    /// Evaluates `sin(pi * f)` for `f in [0, 0.5]` on `SIMD2<Double>`.
    @inline(__always)
    private static func evalSinPiHalfSIMD2(_ f: SIMD2<Double>) -> SIMD2<Double> {
        let f2 = f * f
        let f3 = f * f2
        let f4 = f2 * f2
        let f8 = f4 * f4
        let r01 = SIMD2<Double>(repeating: 2.55016403987734508e+00)
            .addingProduct(f2, SIMD2<Double>(repeating: -5.99264529320726380e-01))
        let r23 = SIMD2<Double>(repeating: 8.21458866069244426e-02)
            .addingProduct(f2, SIMD2<Double>(repeating: -7.37043084476165806e-03))
        let r46 = SIMD2<Double>(repeating: 4.66301650775197856e-04)
            .addingProduct(f2, SIMD2<Double>(repeating: -2.19085642294756898e-05))
            .addingProduct(f4, SIMD2<Double>(repeating: 7.75374162400719320e-07))
        let remPoly = r01.addingProduct(f4, r23).addingProduct(f8, r46)
        let tail = (f * SIMD2<Double>(repeating: 1.22464679914735321e-16))
            .addingProduct(f * f4, remPoly)
        let mid = tail.addingProduct(f3, SIMD2<Double>(repeating: -5.16771278004997026e+00))
        return mid.addingProduct(f, SIMD2<Double>(repeating: 3.14159265358979312e+00))
    }

    /// Evaluates reciprocal `1 / Gamma(1.5 + t)` on `t in [-0.5, 0.5]` (`x in [1.0, 2.0]`) in scalar.
    private static func rgamma12PolyScalar(_ t: Double) -> Double {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let p01 = (1.12837916709551256e+00).addingProduct(t, -4.11745264452830981e-02)
        let p23 = (-5.26654435525544473e-01).addingProduct(t, 1.75102026043934572e-01)
        let p45 = (5.09668602477062263e-02).addingProduct(t, -4.21551693685356180e-02)
        let p67 = (6.61289782681797472e-03).addingProduct(t, 2.12073144257358482e-03)
        let p89 = (-1.11073025446831587e-03).addingProduct(t, 1.52357620754171662e-04)
        let p1011 = (2.53552034610862564e-05).addingProduct(t, -1.38968055640370449e-05)
        let p1213 = (2.15621322023480843e-06).addingProduct(t, 5.79415946563359662e-08)
        let p1415 = (-8.91747996362538821e-08).addingProduct(t, 1.71076164952394848e-08)
        let p1617 = (-8.47527852114779266e-10).addingProduct(t, -2.76936022375561989e-10)
        let lo = p01.addingProduct(t2, p23).addingProduct(t4, p45.addingProduct(t2, p67))
        let hi = p89.addingProduct(t2, p1011).addingProduct(t4, p1213.addingProduct(t2, p1415))
        return lo.addingProduct(t8, hi.addingProduct(t8, p1617))
    }

    /// Fast 2-division reflection ratio `(qHi, corr)` for `lgamma` cancellation where `ln(ratio) ~= ln(qHi) + corr`.
    private static func lgammaReflectionRatioAndCorr(absX: Double, frac: Double) -> (hi: Double, corr: Double) {
        let piHi = 3.14159265358979312e+00
        let piLo = 1.22464679914735321e-16
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        if absX < 8.0 {
            var multHi = 1.0
            var multLo = 0.0
            let t: Double
            if absX < 1.0 {
                t = absX - 0.5
            } else {
                var u = absX
                multHi = absX
                while u >= 2.0 {
                    u -= 1.0
                    let p = multHi * u
                    let err = (-p).addingProduct(multHi, u) + multLo * u
                    multHi = p + err
                    multLo = (p - multHi) + err
                }
                t = u - 1.5
            }
            let invGammaU = rgamma12PolyScalar(t)
            let n0 = piHi * invGammaU
            let nErr = (-n0).addingProduct(piHi, invGammaU) + piLo * invGammaU
            let numHi = n0 + nErr
            let numLo = (n0 - numHi) + nErr

            let d0 = sinHi * multHi
            let dErr = (-d0).addingProduct(sinHi, multHi) + sinHi * multLo + sinLo * multHi
            let denHi = d0 + dErr
            let denLo = (d0 - denHi) + dErr

            let qHi = numHi / denHi
            let corr = (numHi.addingProduct(-qHi, denHi) + numLo.addingProduct(-qHi, denLo)) / numHi
            return (qHi, corr)
        }

        let (gHi, gLo) = tgammaExactPositiveScalarHiLo(absX)
        let dHi = sinHi * absX
        let dLo = (-dHi).addingProduct(sinHi, absX) + sinLo * absX
        let p0 = dHi * gHi
        let pErr = (-p0).addingProduct(dHi, gHi) + dHi * gLo + dLo * gHi
        let prodHi = p0 + pErr
        let prodLo = (p0 - prodHi) + pErr
        let qHi = piHi / prodHi
        let corr = (piHi.addingProduct(-qHi, prodHi) + piLo.addingProduct(-qHi, prodLo)) / piHi
        return (qHi, corr)
    }

    /// Evaluates reflection magnitude `pi / (sin(pi * frac) * Gamma(1 + absX))` as a compensated `(hi, lo)` pair.
    static func gammaReflectionRatioHiLo(absX: Double, frac: Double) -> (hi: Double, lo: Double) {
        let piHi = 3.14159265358979312e+00
        let piLo = 1.22464679914735321e-16
        let (sinHi, sinLo) = sinPiScalarHiLo(frac)
        if absX < 8.0 {
            var multHi = 1.0
            var multLo = 0.0
            let t: Double
            if absX < 1.0 {
                t = absX - 0.5
            } else {
                var u = absX
                multHi = absX
                while u >= 2.0 {
                    u -= 1.0
                    let p = multHi * u
                    let err = (-p).addingProduct(multHi, u) + multLo * u
                    multHi = p + err
                    multLo = (p - multHi) + err
                }
                t = u - 1.5
            }
            let invGammaU = rgamma12PolyScalar(t)
            let n0 = piHi * invGammaU
            let nErr = (-n0).addingProduct(piHi, invGammaU) + piLo * invGammaU
            let numHi = n0 + nErr
            let numLo = (n0 - numHi) + nErr

            let d0 = sinHi * multHi
            let dErr = (-d0).addingProduct(sinHi, multHi) + sinHi * multLo + sinLo * multHi
            let denHi = d0 + dErr
            let denLo = (d0 - denHi) + dErr

            let qHi = numHi / denHi
            let qLo = (numHi.addingProduct(-qHi, denHi) + numLo.addingProduct(-qHi, denLo)) / denHi
            let hi = qHi + qLo
            return (hi, (qHi - hi) + qLo)
        }

        let (gHi, gLo) = tgammaExactPositiveScalarHiLo(absX)
        let dHi = sinHi * absX
        let dLo = (-dHi).addingProduct(sinHi, absX) + sinLo * absX
        let p0 = dHi * gHi
        let pErr = (-p0).addingProduct(dHi, gHi) + dHi * gLo + dLo * gHi
        let prodHi = p0 + pErr
        let prodLo = (p0 - prodHi) + pErr
        let qHi = piHi / prodHi
        let qLo = (piHi.addingProduct(-qHi, prodHi) + piLo.addingProduct(-qHi, prodLo)) / prodHi
        let hi = qHi + qLo
        return (hi, (qHi - hi) + qLo)
    }
}
