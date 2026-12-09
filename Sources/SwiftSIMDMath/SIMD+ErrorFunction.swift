// MARK: - SIMD Error Functions: erf (<= 2 ULP) & erfc (<= 6 ULP, Exact Split-Exponent exp(-a^2))

extension SIMDMath {
    // MARK: - Public API: erf, erfc

    /// Evaluates IEEE-754 `erf(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erf(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let absBits = bits & 0x7FFF_FFFF_FFFF_FFFF
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isSmall = ax .< SIMD2<Double>(repeating: 0.84375)
        let isMid = (ax .>= SIMD2<Double>(repeating: 0.84375)) .& (ax .< SIMD2<Double>(repeating: 6.0))

        var mag = SIMD2<Double>(repeating: 1.0)
        if any(isSmall) {
            let safeSmall = ax.replacing(with: 0.0, where: .!isSmall)
            let t = safeSmall * safeSmall
            let c0Hi = SIMD2<Double>(repeating: 1.28379167095512586e-01)
            let c0Lo = SIMD2<Double>(repeating: -1.22634870615046910e-17)
            let valSmall =
                safeSmall
                .addingProduct(safeSmall, c0Hi)
                .addingProduct(safeSmall, c0Lo.addingProduct(t, erfSmallTailPoly(t)))
            mag = mag.replacing(with: valSmall, where: isSmall)
        }
        if any(isMid) {
            let safeMid = ax.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isMid)
            let tail = evalErfcPositive(safeMid, allowSubnormal: false)
            mag = mag.replacing(with: SIMD2<Double>(repeating: 1.0) - tail, where: isMid)
        }
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: isNaN)
    }

    /// Evaluates IEEE-754 `erf(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erf(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: erf(x.lowHalf), highHalf: erf(x.highHalf))
    }

    /// Evaluates IEEE-754 `erf(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erf(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: erf(x.lowHalf), highHalf: erf(x.highHalf))
    }

    /// Evaluates IEEE-754 `erfc(x) = 1 - erf(x)` on `SIMD2<Double>` (`<= 6 ULP`).
    @inlinable
    @inline(__always)
    public static func erfc(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & 0x7FFF_FFFF_FFFF_FFFF
        let ax = unsafeBitCast(absBits, to: SIMD2<Double>.self)
        let isNaN = x .!= x
        let isNeg = x .< .zero
        let isSmall = ax .< SIMD2<Double>(repeating: 0.84)
        let isPosTail = (.!isNeg) .& (ax .>= SIMD2<Double>(repeating: 0.84)) .& (ax .< SIMD2<Double>(repeating: 27.35))
        let isNegTail = isNeg .& (ax .>= SIMD2<Double>(repeating: 0.84)) .& (ax .< SIMD2<Double>(repeating: 6.0))
        let isTail = isPosTail .| isNegTail

        var result = SIMD2<Double>(repeating: 0.0).replacing(with: SIMD2<Double>(repeating: 2.0), where: isNeg)
        if any(isSmall) {
            let safeSmall = x.replacing(with: 0.0, where: .!isSmall)
            let t = safeSmall * safeSmall
            let c0Hi = SIMD2<Double>(repeating: 1.28379167095512586e-01)
            let c0Lo = SIMD2<Double>(repeating: -1.22634870615046910e-17)
            let tail = c0Lo.addingProduct(t, erfSmallTailPoly(t))
            let valPos = (SIMD2<Double>(repeating: 1.0) - safeSmall)
                .addingProduct(-safeSmall, c0Hi)
                .addingProduct(-safeSmall, tail)
            let valNeg =
                SIMD2<Double>(repeating: 1.0)
                - safeSmall.addingProduct(safeSmall, c0Hi).addingProduct(safeSmall, tail)
            let valSmall = valPos.replacing(with: valNeg, where: safeSmall .< 0.0)
            result = result.replacing(with: valSmall, where: isSmall)
        }
        if any(isTail) {
            let safeA = ax.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isTail)
            let needSubnormal = any(isPosTail .& (ax .>= SIMD2<Double>(repeating: 26.4)))
            let tail = evalErfcPositive(safeA, allowSubnormal: needSubnormal)
            result = result.replacing(with: tail, where: isPosTail)
            result = result.replacing(with: SIMD2<Double>(repeating: 2.0) - tail, where: isNegTail)
        }
        return result.replacing(with: x + x, where: isNaN)
    }

    /// Evaluates IEEE-754 `erfc(x) = 1 - erf(x)` on `SIMD4<Double>` (`<= 6 ULP`).
    @inlinable
    @inline(__always)
    public static func erfc(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: erfc(x.lowHalf), highHalf: erfc(x.highHalf))
    }

    /// Evaluates IEEE-754 `erfc(x) = 1 - erf(x)` on `SIMD8<Double>` (`<= 6 ULP`).
    @inlinable
    @inline(__always)
    public static func erfc(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: erfc(x.lowHalf), highHalf: erfc(x.highHalf))
    }

    // MARK: - Shared Exact Split-Exponent Positive Tail Kernel

    /// Evaluates `erfc(a)` for `a in [0.84, 27.35]` using exact 26-bit split `a = aHi + aLo`.
    @inlinable
    @inline(__always)
    static func evalErfcPositive(_ a: SIMD2<Double>, allowSubnormal: Bool) -> SIMD2<Double> {
        let one = SIMD2<Double>(repeating: 1.0)
        let inA = a .< SIMD2<Double>(repeating: 1.84)
        let inB = (a .>= SIMD2<Double>(repeating: 1.84)) .& (a .< SIMD2<Double>(repeating: 4.5))
        let inC = a .>= SIMD2<Double>(repeating: 4.5)

        var scaled = SIMD2<Double>.zero
        if any(inA) {
            let safeA = a.replacing(with: SIMD2<Double>(repeating: 1.34), where: .!inA)
            scaled = scaled.replacing(with: erfcPolyA(safeA - SIMD2<Double>(repeating: 1.34)), where: inA)
        }
        if any(inB) {
            let safeB = a.replacing(with: SIMD2<Double>(repeating: 2.5), where: .!inB)
            let invB = one / safeB
            let valB = erfcPolyB(invB - SIMD2<Double>(repeating: 0.383)) / safeB
            scaled = scaled.replacing(with: valB, where: inB)
        }
        if any(inC) {
            let safeC = a.replacing(with: SIMD2<Double>(repeating: 5.0), where: .!inC)
            let invC = one / safeC
            let valC = erfcPolyC(invC * invC) * invC
            scaled = scaled.replacing(with: valC, where: inC)
        }

        // Exact 26-bit split: aHi * aHi is exact in binary64; residual err <= 2.3e-5.
        let aHi = unsafeBitCast(
            unsafeBitCast(a, to: SIMD2<UInt64>.self) & 0xFFFF_FFFF_F800_0000, to: SIMD2<Double>.self)
        let err = (a + aHi) * (a - aHi)
        let negDelta =
            (-err)
            * one.addingProduct(
                -err,
                SIMD2<Double>(repeating: 0.5).addingProduct(-err, SIMD2<Double>(repeating: 1.0 / 6.0))
            )
        let negAHi2 = -(aHi * aHi)
        let expMain = allowSubnormal ? expCold(negAHi2) : expFast(negAHi2)
        let prod = expMain * scaled
        return prod.addingProduct(prod, negDelta)
    }

    /// Evaluates `(erf(x)/x - 2/sqrt(pi)) / x^2` on `t = x^2 in [0, 0.7225]` (`|x| <= 0.85`).
    @inlinable
    @inline(__always)
    static func erfSmallTailPoly(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let p01 = SIMD2<Double>(repeating: -3.76126389031837538e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 1.12837916709551261e-01))
        let p23 = SIMD2<Double>(repeating: -2.68661706451312071e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 5.22397762544136394e-03))
        let p45 = SIMD2<Double>(repeating: -8.54832702335943232e-04)
            .addingProduct(t, SIMD2<Double>(repeating: 1.20553329752123891e-04))
        let p67 = SIMD2<Double>(repeating: -1.49256500369329878e-05)
            .addingProduct(t, SIMD2<Double>(repeating: 1.64621034022745104e-06))
        let p89 = SIMD2<Double>(repeating: -1.63655807724181546e-07)
            .addingProduct(t, SIMD2<Double>(repeating: 1.48027201139796389e-08))
        let p1012 = SIMD2<Double>(repeating: -1.22381919397535095e-09)
            .addingProduct(t, SIMD2<Double>(repeating: 9.01704398822338495e-11))
            .addingProduct(t2, SIMD2<Double>(repeating: -4.80486355655308336e-12))
        let lo = p01.addingProduct(t2, p23).addingProduct(t4, p45.addingProduct(t2, p67))
        let hi = p89.addingProduct(t2, p1012)
        return lo.addingProduct(t8, hi)
    }

    /// Evaluates `exp(a^2) * erfc(a)` for `a in [0.84, 1.84]` via `t = a - 1.34 in [-0.5, 0.5]`.
    @inlinable
    @inline(__always)
    static func erfcPolyA(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let p01 = SIMD2<Double>(repeating: 3.49858774988974996e-01)
            .addingProduct(t, SIMD2<Double>(repeating: -1.90757650125059519e-01))
        let p23 = SIMD2<Double>(repeating: 9.42435238213951976e-02)
            .addingProduct(t, SIMD2<Double>(repeating: -4.29808854695989048e-02))
        let p45 = SIMD2<Double>(repeating: 1.83245686460715498e-02)
            .addingProduct(t, SIMD2<Double>(repeating: -7.37038539323112227e-03))
        let p67 = SIMD2<Double>(repeating: 2.81608407282499511e-03)
            .addingProduct(t, SIMD2<Double>(repeating: -1.02766650380568250e-03))
        let p89 = SIMD2<Double>(repeating: 3.59752744143948739e-04)
            .addingProduct(t, SIMD2<Double>(repeating: -1.21243855942848762e-04))
        let p1011 = SIMD2<Double>(repeating: 3.94571396029350861e-05)
            .addingProduct(t, SIMD2<Double>(repeating: -1.24319423706653856e-05))
        let p1213 = SIMD2<Double>(repeating: 3.80010984837278427e-06)
            .addingProduct(t, SIMD2<Double>(repeating: -1.12575504802008852e-06))
        let p1416 = SIMD2<Double>(repeating: 3.25812220624146322e-07)
            .addingProduct(t, SIMD2<Double>(repeating: -9.97666272664356623e-08))
            .addingProduct(t2, SIMD2<Double>(repeating: 2.73934812474970420e-08))
        let lo = p01.addingProduct(t2, p23).addingProduct(t4, p45.addingProduct(t2, p67))
        let hi = p89.addingProduct(t2, p1011).addingProduct(t4, p1213.addingProduct(t2, p1416))
        return lo.addingProduct(t8, hi)
    }

    /// Evaluates `a * exp(a^2) * erfc(a)` for `a in [1.835, 4.52]` via `t = 1/a - 0.383 in [-0.162, 0.162]`.
    @inlinable
    @inline(__always)
    static func erfcPolyB(_ t: SIMD2<Double>) -> SIMD2<Double> {
        let t2 = t * t
        let t4 = t2 * t2
        let t8 = t4 * t4
        let p01 = SIMD2<Double>(repeating: 5.29641864804922924e-01)
            .addingProduct(t, SIMD2<Double>(repeating: -1.53024372796568914e-01))
        let p23 = SIMD2<Double>(repeating: -8.78303888476505423e-02)
            .addingProduct(t, SIMD2<Double>(repeating: 1.73524788416375753e-01))
        let p45 = SIMD2<Double>(repeating: -1.17610399462996090e-01)
            .addingProduct(t, SIMD2<Double>(repeating: -2.87280973883279889e-02))
        let p67 = SIMD2<Double>(repeating: 1.82174779257770258e-01)
            .addingProduct(t, SIMD2<Double>(repeating: -2.46613809483072211e-01))
        let p89 = SIMD2<Double>(repeating: 1.46842453415654439e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 1.28566106157046556e-01))
        let p1011 = SIMD2<Double>(repeating: -4.88648471505792548e-01)
            .addingProduct(t, SIMD2<Double>(repeating: 7.27939032614329462e-01))
        let p1213 = SIMD2<Double>(repeating: -5.69123085824482233e-01)
            .addingProduct(t, SIMD2<Double>(repeating: -2.20914016732930957e-01))
        let p1416 = SIMD2<Double>(repeating: 1.66498518789873740e+00)
            .addingProduct(t, SIMD2<Double>(repeating: -3.23314476240282467e+00))
            .addingProduct(t2, SIMD2<Double>(repeating: 3.02165573941598886e+00))
        let lo = p01.addingProduct(t2, p23).addingProduct(t4, p45.addingProduct(t2, p67))
        let hi = p89.addingProduct(t2, p1011).addingProduct(t4, p1213.addingProduct(t2, p1416))
        return lo.addingProduct(t8, hi)
    }

    /// Evaluates `a * exp(a^2) * erfc(a)` for `a >= 4.47` via `w = 1/a^2 in [0, 0.05]`.
    @inlinable
    @inline(__always)
    static func erfcPolyC(_ w: SIMD2<Double>) -> SIMD2<Double> {
        let w2 = w * w
        let w4 = w2 * w2
        let w8 = w4 * w4
        let p01 = SIMD2<Double>(repeating: 5.64189583547756279e-01)
            .addingProduct(w, SIMD2<Double>(repeating: -2.82094791773871589e-01))
        let p23 = SIMD2<Double>(repeating: 4.23142187652246371e-01)
            .addingProduct(w, SIMD2<Double>(repeating: -1.05785546470281000e+00))
        let p45 = SIMD2<Double>(repeating: 3.70249292818758402e+00)
            .addingProduct(w, SIMD2<Double>(repeating: -1.66610235361353922e+01))
        let p67 = SIMD2<Double>(repeating: 9.16151172033121100e+01)
            .addingProduct(w, SIMD2<Double>(repeating: -5.94029490832693000e+02))
        let p89 = SIMD2<Double>(repeating: 4.38187936014102615e+03)
            .addingProduct(w, SIMD2<Double>(repeating: -3.46649719425862495e+04))
        let p1011 = SIMD2<Double>(repeating: 2.65564965444318077e+05)
            .addingProduct(w, SIMD2<Double>(repeating: -1.70684899800283415e+06))
        let p1213 = SIMD2<Double>(repeating: 7.62807570857794955e+06)
            .addingProduct(w, SIMD2<Double>(repeating: -1.69417701287626550e+07))
        let lo = p01.addingProduct(w2, p23).addingProduct(w4, p45.addingProduct(w2, p67))
        let hi = p89.addingProduct(w2, p1011).addingProduct(w4, p1213)
        return lo.addingProduct(w8, hi)
    }
}
