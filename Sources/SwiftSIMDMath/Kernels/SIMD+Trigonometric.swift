// MARK: - SIMD Trigonometric Math: sin, cos, sincos, tan (<= 2 ULP, Pure Swift IEEE-754)

/// Degree-13 odd Minimax polynomial coefficients for `sin(r)` on `r in [-pi/4, pi/4]`.
///
/// Used by `evaluateReducedSinCos` after Cody-Waite or Payne-Hanek quadrant reduction.
/// Odd symmetry eliminates even terms, reaching `<= 2 ULP` across the reduced quadrant:
///
///     sin(r) = r + r^3 * (c3 + c5*r^2 + c7*r^4 + c9*r^6 + c11*r^8 + c13*r^10)
@usableFromInline
enum SinPoly {
    /// `r^3` minimax coefficient (`~-1 / 3!`).
    @inlinable @inline(__always) static var c3: Double { -1.66666666666666435e-01 }
    /// `r^5` minimax coefficient (`~+1 / 5!`).
    @inlinable @inline(__always) static var c5: Double { 8.33333333332367254e-03 }
    /// `r^7` minimax coefficient (`~-1 / 7!`).
    @inlinable @inline(__always) static var c7: Double { -1.98412698301532724e-04 }
    /// `r^9` minimax coefficient (`~+1 / 9!`).
    @inlinable @inline(__always) static var c9: Double { 2.75573136551872668e-06 }
    /// `r^11` minimax coefficient (`~-1 / 11!`).
    @inlinable @inline(__always) static var c11: Double { -2.50507351186882901e-08 }
    /// `r^13` minimax coefficient (`~+1 / 13!`).
    @inlinable @inline(__always) static var c13: Double { 1.58947432838633983e-10 }
}

/// Degree-12 even Minimax polynomial coefficients for `cos(r)` on `r in [-pi/4, pi/4]`.
///
/// Paired with `SinPoly` in `evaluateReducedSinCos` after quadrant reduction so `sin` and `cos`
/// can be swapped via quadrant parity `(q & 1)` with zero branching:
///
///     cos(r) = 1 + r^2 * (c2 + c4*r^2 + c6*r^4 + c8*r^6 + c10*r^8 + c12*r^10)
@usableFromInline
enum CosPoly {
    /// `r^2` minimax coefficient (`~-1 / 2!`).
    @inlinable @inline(__always) static var c2: Double { -4.99999999999996336e-01 }
    /// `r^4` minimax coefficient (`~+1 / 4!`).
    @inlinable @inline(__always) static var c4: Double { 4.16666666665218982e-02 }
    /// `r^6` minimax coefficient (`~-1 / 6!`).
    @inlinable @inline(__always) static var c6: Double { -1.38888888722309752e-03 }
    /// `r^8` minimax coefficient (`~+1 / 8!`).
    @inlinable @inline(__always) static var c8: Double { 2.48015789564113583e-05 }
    /// `r^10` minimax coefficient (`~-1 / 10!`).
    @inlinable @inline(__always) static var c10: Double { -2.75552610933629672e-07 }
    /// `r^12` minimax coefficient (`~+1 / 12!`).
    @inlinable @inline(__always) static var c12: Double { 2.06304656433169899e-09 }
}

/// Degree-20 even polynomial coefficients for `r * cot(r)` on `r in [-pi/4, pi/4]`.
///
/// Used by `evaluateReducedTan` to evaluate `tan(r) = r / (r * cot(r))` (and `cot(r)` on odd
/// quadrants) with a single smooth polynomial across `[-pi/4, pi/4]`, avoiding poles near `pi/2`:
///
///     r * cot(r) = 1 + u * (c1 + c2*u + c3*u^2 + ... + c10*u^9),   u = r^2
@usableFromInline
enum RCotPoly {
    /// `u^1` coefficient (`-1 / 3`).
    @inlinable @inline(__always) static var c1: Double { -3.33333333333333315e-01 }
    /// `u^2` coefficient (`-1 / 45`).
    @inlinable @inline(__always) static var c2: Double { -2.22222222222223792e-02 }
    /// `u^3` coefficient (`-2 / 945`).
    @inlinable @inline(__always) static var c3: Double { -2.11640211639373479e-03 }
    /// `u^4` coefficient (`-1 / 4725`).
    @inlinable @inline(__always) static var c4: Double { -2.11640211813618619e-04 }
    /// `u^5` coefficient.
    @inlinable @inline(__always) static var c5: Double { -2.13777973369386974e-05 }
    /// `u^6` coefficient.
    @inlinable @inline(__always) static var c6: Double { -2.16441520973364275e-06 }
    /// `u^7` coefficient.
    @inlinable @inline(__always) static var c7: Double { -2.19219640324982525e-07 }
    /// `u^8` coefficient.
    @inlinable @inline(__always) static var c8: Double { -2.23039397371981415e-08 }
    /// `u^9` coefficient.
    @inlinable @inline(__always) static var c9: Double { -2.13117846969655881e-09 }
    /// `u^10` coefficient.
    @inlinable @inline(__always) static var c10: Double { -3.14084100006416884e-10 }
}

/// Range-reduction thresholds and quadrant sign-bit shifts for `sin`, `cos`, `sincos`, and `tan`.
///
/// Arguments with `|x| < 2^27` (`~1.34e8`, bit pattern `0x419F_FFFF_FFFF_FFFF = 2^27 - 1 ULP`)
/// use 3-term FMA Cody-Waite reduction (`x - q * halfPi1 - q * halfPi2 - q * halfPi3`); larger
/// finite arguments fall back to 1,280-bit Payne-Hanek reduction (`PayneHanekConstants`).
@usableFromInline
package enum TrigConstants {
    /// Exact threshold (`0x419F_FFFF_FFFF_FFFF = 2^27 - 1 ULP`) where fast Cody-Waite switches to Payne-Hanek.
    @inlinable @inline(__always) package static var payneHanekThreshold: SIMDThreshold {
        SIMDThreshold(bitPattern: 0x419F_FFFF_FFFF_FFFF)
    }
    /// Left-shift (`62`) moving quadrant bit 1 (`q & 2`) into IEEE-754 sign bit 63.
    @inlinable @inline(__always) static var quadrantSignShift: Int64 { 62 }
}

/// Fixed-point limb geometry and leading `2 / pi` limbs for Payne-Hanek reduction (`|x| >= 2^27`).
///
/// Multiplies the 53-bit significand of `x` against 4 consecutive `UInt64` limbs of `2 / pi`
/// (`SIMDMath.payneHanekTwoOverPiPointer` in `SIMD+MathTables.swift`, with `w0..w3` inlined for `j0 == 0`)
/// starting at word `j0 = max(0, (p - 2) >> 6)`, producing a 5-limb (`Limb5`) fixed-point product
/// from which the 2-bit quadrant `q` and 128-bit signed fraction `(magHi, magLo)` are extracted.
enum PayneHanekConstants {
    /// Word 0 of `2 / pi` (bits `-1 .. -64`).
    static var w0: UInt64 { 0xA2F9_836E_4E44_1529 }
    /// Word 1 of `2 / pi` (bits `-65 .. -128`).
    static var w1: UInt64 { 0xFC27_57D1_F534_DDC0 }
    /// Word 2 of `2 / pi` (bits `-129 .. -192`).
    static var w2: UInt64 { 0xDB62_9599_3C43_9041 }
    /// Word 3 of `2 / pi` (bits `-193 .. -256`).
    static var w3: UInt64 { 0xFE51_63AB_DEBB_C561 }

    /// Bit width (`64`) of each `UInt64` fixed-point limb.
    static var limbBits: Int { 64 }
    /// `log2(64)` (`6`) — converts a bit offset into a `UInt64` limb index.
    static var limbLog2Bits: Int { 6 }
    /// Intra-limb bit-offset mask (`63 = 64 - 1`).
    static var limbBitMask: Int { 63 }
    /// Bit width (`128`) of the 2-limb fractional remainder `(fracHi, fracLo)`.
    static var twoLimbBits: Int { 128 }
    /// Number of `2 / pi` limbs (`4`) multiplied per reduction (`j0 .. j0 + 3`).
    static var prefixLimbCount: Int { 4 }
    /// 2-bit quadrant mask (`3`) extracting `q mod 4`.
    static var quadrantMask: UInt64 { 3 }
    /// Right-shift (`11 = 64 - 53`) aligning `normHi` to 53-bit `hi53`.
    static var hi53RightShift: Int { 11 }
    /// Left-shift (`42 = 53 - 11`) combining the low 11 bits of `normHi` into `lo53`.
    static var lo53LeftShift: Int { 42 }
    /// Right-shift (`22 = 64 - 42`) taking the top 42 bits of `normLo` into `lo53`.
    static var lo53RightShift: Int { 22 }
    /// Total bit precision (`106 = 53 + 53`) of the `(fHi, fLo)` double-double fraction.
    static var doubleSignificandBits: Int { 106 }
    /// 11-bit mask (`0x7FF`) isolating the bottom 11 fractional bits of `normHi`.
    static var low11BitMask: UInt64 { 0x7FF }
}

extension SIMDMath {
    /// Evaluates IEEE-754 simultaneous `sin(x), cos(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincos(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let overflow =
            (absBits &- SIMD2<UInt64>(repeating: 1))
            .>= TrigConstants.payneHanekThreshold.bitsSplat
        if _slowPath(any(overflow)) {
            return sincosCold(x)
        }
        return sincosFast(x)
    }

    /// Evaluates IEEE-754 `sin(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sin(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let overflow =
            (absBits &- SIMD2<UInt64>(repeating: 1))
            .>= TrigConstants.payneHanekThreshold.bitsSplat
        if _slowPath(any(overflow)) {
            return sinCold(x)
        }
        return sincosFast(x).sin
    }

    /// Evaluates IEEE-754 `cos(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cos(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let overflow =
            (absBits &- SIMD2<UInt64>(repeating: 1))
            .>= TrigConstants.payneHanekThreshold.bitsSplat
        if _slowPath(any(overflow)) {
            return cosCold(x)
        }
        return sincosFast(x).cos
    }

    // MARK: - Fast FMA Cody-Waite & Estrin Kernels

    @inlinable
    @inline(__always)
    static func sincosFast(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let invHalfPi = SIMD2<Double>(repeating: MathConstants.twoOverPi)
        let halfPi1 = SIMD2<Double>(repeating: MathConstants.halfPiHi)
        let halfPi2 = SIMD2<Double>(repeating: MathConstants.halfPiLo)
        let halfPi3 = SIMD2<Double>(repeating: MathConstants.halfPi3)

        let y = x * invHalfPi
        let q = y.rounded(.toNearestOrAwayFromZero)
        let r = x.addingProduct(-q, halfPi1).addingProduct(-q, halfPi2).addingProduct(-q, halfPi3)
        return evaluateReducedSinCos(r: r, q: q)
    }

    @inlinable
    @inline(__always)
    static func evaluateReducedSinCos(
        r: SIMD2<Double>,
        q: SIMD2<Double>
    ) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let r2 = r * r
        let r4 = r2 * r2

        let ps01 = SIMD2<Double>(repeating: SinPoly.c3)
            .addingProduct(r2, SIMD2<Double>(repeating: SinPoly.c5))
        let ps23 = SIMD2<Double>(repeating: SinPoly.c7)
            .addingProduct(r2, SIMD2<Double>(repeating: SinPoly.c9))
        let ps45 = SIMD2<Double>(repeating: SinPoly.c11)
            .addingProduct(r2, SIMD2<Double>(repeating: SinPoly.c13))
        let ps = ps01.addingProduct(r4, ps23.addingProduct(r4, ps45))
        let sinR = r.addingProduct(r * r2, ps)

        let pc01 = SIMD2<Double>(repeating: CosPoly.c2)
            .addingProduct(r2, SIMD2<Double>(repeating: CosPoly.c4))
        let pc23 = SIMD2<Double>(repeating: CosPoly.c6)
            .addingProduct(r2, SIMD2<Double>(repeating: CosPoly.c8))
        let pc45 = SIMD2<Double>(repeating: CosPoly.c10)
            .addingProduct(r2, SIMD2<Double>(repeating: CosPoly.c12))
        let pc = pc01.addingProduct(r4, pc23.addingProduct(r4, pc45))
        let cosR = SIMD2<Double>(repeating: 1.0).addingProduct(r2, pc)

        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let swapMask = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let rawSin = sinR.replacing(with: cosR, where: swapMask)
        let rawCos = cosR.replacing(with: sinR, where: swapMask)

        let two = SIMD2<Int64>(repeating: 2)
        let sinSign = (qInt & two) &<< TrigConstants.quadrantSignShift
        let cosSign = ((qInt &+ 1) & two) &<< TrigConstants.quadrantSignShift

        let sBits = unsafeBitCast(rawSin, to: SIMD2<Int64>.self) ^ sinSign
        let cBits = unsafeBitCast(rawCos, to: SIMD2<Int64>.self) ^ cosSign
        return (unsafeBitCast(sBits, to: SIMD2<Double>.self), unsafeBitCast(cBits, to: SIMD2<Double>.self))
    }

    /// Evaluates IEEE-754 simultaneous `sin(x), cos(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincos(_ x: SIMD4<Double>) -> (sin: SIMD4<Double>, cos: SIMD4<Double>) {
        let lo = sincos(x.lowHalf)
        let hi = sincos(x.highHalf)
        return (SIMD4<Double>(lowHalf: lo.sin, highHalf: hi.sin), SIMD4<Double>(lowHalf: lo.cos, highHalf: hi.cos))
    }

    /// Evaluates IEEE-754 simultaneous `sin(x), cos(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincos(_ x: SIMD8<Double>) -> (sin: SIMD8<Double>, cos: SIMD8<Double>) {
        let lo = sincos(x.lowHalf)
        let hi = sincos(x.highHalf)
        return (SIMD8<Double>(lowHalf: lo.sin, highHalf: hi.sin), SIMD8<Double>(lowHalf: lo.cos, highHalf: hi.cos))
    }

    /// Evaluates IEEE-754 `sin(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sin(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: sin(x.lowHalf), highHalf: sin(x.highHalf))
    }

    /// Evaluates IEEE-754 `cos(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cos(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: cos(x.lowHalf), highHalf: cos(x.highHalf))
    }

    /// Evaluates IEEE-754 `sin(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sin(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: sin(x.lowHalf), highHalf: sin(x.highHalf))
    }

    /// Evaluates IEEE-754 `cos(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cos(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: cos(x.lowHalf), highHalf: cos(x.highHalf))
    }

    @inlinable
    @inline(__always)
    static func evaluateReducedSinCosWithLo(
        r: SIMD2<Double>,
        rLo: SIMD2<Double>,
        q: SIMD2<Double>
    ) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let r2 = r * r
        let r4 = r2 * r2

        let ps01 = SIMD2<Double>(repeating: SinPoly.c3)
            .addingProduct(r2, SIMD2<Double>(repeating: SinPoly.c5))
        let ps23 = SIMD2<Double>(repeating: SinPoly.c7)
            .addingProduct(r2, SIMD2<Double>(repeating: SinPoly.c9))
        let ps45 = SIMD2<Double>(repeating: SinPoly.c11)
            .addingProduct(r2, SIMD2<Double>(repeating: SinPoly.c13))
        let ps = ps01.addingProduct(r4, ps23.addingProduct(r4, ps45))
        let rawSin = r.addingProduct(r * r2, ps)

        let pc01 = SIMD2<Double>(repeating: CosPoly.c2)
            .addingProduct(r2, SIMD2<Double>(repeating: CosPoly.c4))
        let pc23 = SIMD2<Double>(repeating: CosPoly.c6)
            .addingProduct(r2, SIMD2<Double>(repeating: CosPoly.c8))
        let pc45 = SIMD2<Double>(repeating: CosPoly.c10)
            .addingProduct(r2, SIMD2<Double>(repeating: CosPoly.c12))
        let pc = pc01.addingProduct(r4, pc23.addingProduct(r4, pc45))
        let rawCos = SIMD2<Double>(repeating: 1.0).addingProduct(r2, pc)

        let sinR = rawSin.addingProduct(rLo, rawCos)
        let cosR = rawCos.addingProduct(-rLo, rawSin)

        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let swapMask = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let rawSinOut = sinR.replacing(with: cosR, where: swapMask)
        let rawCosOut = cosR.replacing(with: sinR, where: swapMask)

        let two = SIMD2<Int64>(repeating: 2)
        let sinSign = (qInt & two) &<< TrigConstants.quadrantSignShift
        let cosSign = ((qInt &+ 1) & two) &<< TrigConstants.quadrantSignShift

        let sBits = unsafeBitCast(rawSinOut, to: SIMD2<Int64>.self) ^ sinSign
        let cBits = unsafeBitCast(rawCosOut, to: SIMD2<Int64>.self) ^ cosSign
        return (unsafeBitCast(sBits, to: SIMD2<Double>.self), unsafeBitCast(cBits, to: SIMD2<Double>.self))
    }

    @inline(__always)
    private static func reduceTrigCold(
        _ x: SIMD2<Double>,
        absBits: SIMD2<UInt64>
    ) -> (rHi: SIMD2<Double>, rLo: SIMD2<Double>, q: SIMD2<Double>) {
        let isFast =
            (absBits &- SIMD2<UInt64>(repeating: 1))
            .< TrigConstants.payneHanekThreshold.bitsSplat
        var rHi = SIMD2<Double>.zero
        var rLo = SIMD2<Double>.zero
        var q = SIMD2<Double>.zero
        if any(isFast) {
            let safeX = x.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isFast)
            q = (safeX * SIMD2<Double>(repeating: MathConstants.twoOverPi)).rounded(.toNearestOrAwayFromZero)
            rHi =
                safeX
                .addingProduct(-q, SIMD2<Double>(repeating: MathConstants.halfPiHi))
                .addingProduct(-q, SIMD2<Double>(repeating: MathConstants.halfPiLo))
                .addingProduct(-q, SIMD2<Double>(repeating: MathConstants.halfPi3))
        }
        for lane in 0..<2 where !isFast[lane] {
            let v = x[lane]
            if v != 0.0, v.isFinite {
                let (hi, lo, qi) = payneHanekReduceHiLo(v)
                rHi[lane] = hi
                rLo[lane] = lo
                q[lane] = Double(qi)
            }
        }
        return (rHi, rLo, q)
    }

    @usableFromInline
    @inline(never)
    static func sinCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let (rHi, rLo, q) = reduceTrigCold(x, absBits: absBits)
        var sinOut = evaluateReducedSinCosWithLo(r: rHi, rLo: rLo, q: q).sin
        sinOut = sinOut.replacing(with: x, where: x .== .zero)
        return sinOut.replacing(with: x - x, where: absBits .>= SIMD2<UInt64>(repeating: IEEE754.infBits))
    }

    @usableFromInline
    @inline(never)
    static func cosCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let (rHi, rLo, q) = reduceTrigCold(x, absBits: absBits)
        var cosOut = evaluateReducedSinCosWithLo(r: rHi, rLo: rLo, q: q).cos
        cosOut = cosOut.replacing(with: SIMD2<Double>(repeating: 1.0), where: x .== .zero)
        return cosOut.replacing(with: x - x, where: absBits .>= SIMD2<UInt64>(repeating: IEEE754.infBits))
    }

    @usableFromInline
    @inline(never)
    static func sincosCold(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let (rHi, rLo, q) = reduceTrigCold(x, absBits: absBits)
        var (sinOut, cosOut) = evaluateReducedSinCosWithLo(r: rHi, rLo: rLo, q: q)
        let isZero = x .== .zero
        sinOut = sinOut.replacing(with: x, where: isZero)
        cosOut = cosOut.replacing(with: SIMD2<Double>(repeating: 1.0), where: isZero)
        let isNonFinite = absBits .>= SIMD2<UInt64>(repeating: IEEE754.infBits)
        let nan = x - x
        return (sinOut.replacing(with: nan, where: isNonFinite), cosOut.replacing(with: nan, where: isNonFinite))
    }

    private static func payneHanekReduceHiLo(_ x: Double) -> (rHi: Double, rLo: Double, quadrant: UInt64) {
        let bits = x.bitPattern
        let isNeg = (bits >> UInt64(IEEE754.signBitShift)) != 0
        let exp = Int((bits >> IEEE754.mantissaBits) & IEEE754.biasedExpMask) - IEEE754.exponentBias
        let mant = (bits & IEEE754.mantissaMask) | IEEE754.minNormalBits
        let p = exp - IEEE754.mantissaBits
        let j0 = p >= 2 ? (p - 2) >> PayneHanekConstants.limbLog2Bits : 0

        let prod: Limb5
        if j0 == 0 {
            prod = multiplyMantissaByConstantPrefix(mant: mant)
        } else {
            prod = multiplyMantissaByFourWords(mant: mant, startIndex: j0)
        }
        let binaryPoint = PayneHanekConstants.limbBits * (j0 + PayneHanekConstants.prefixLimbCount) - p

        var q = extract64(from: prod, at: binaryPoint) & PayneHanekConstants.quadrantMask
        let fracHi = extract64(from: prod, at: binaryPoint - PayneHanekConstants.limbBits)
        let fracLo = extract64(from: prod, at: binaryPoint - PayneHanekConstants.twoLimbBits)

        let fracNeg = (fracHi >> UInt64(IEEE754.signBitShift)) != 0
        let magHi: UInt64
        let magLo: UInt64
        if fracNeg {
            q = (q &+ 1) & PayneHanekConstants.quadrantMask
            let (negLo, borrow) = (0 as UInt64).subtractingReportingOverflow(fracLo)
            magLo = negLo
            magHi = (0 as UInt64) &- fracHi &- (borrow ? 1 : 0)
        } else {
            magHi = fracHi
            magLo = fracLo
        }

        var (rHi, rLo) = convertFractionToRadiansHiLo(magHi: magHi, magLo: magLo, isNegative: fracNeg)
        if isNeg {
            rHi = -rHi
            rLo = -rLo
            q = (0 &- q) & PayneHanekConstants.quadrantMask
        }
        return (rHi, rLo, q)
    }

    private struct Limb5 {
        let p0: UInt64
        let p1: UInt64
        let p2: UInt64
        let p3: UInt64
        let p4: UInt64

        @inline(__always)
        func limb(_ idx: Int) -> UInt64 {
            switch idx {
            case 0: p0
            case 1: p1
            case 2: p2
            case 3: p3
            case 4: p4
            default: 0
            }
        }
    }

    @inline(__always)
    private static func multiplyMantissaByConstantPrefix(mant: UInt64) -> Limb5 {
        let m3 = mant.multipliedFullWidth(by: PayneHanekConstants.w3)
        let m2 = mant.multipliedFullWidth(by: PayneHanekConstants.w2)
        let (p1, c1) = m2.low.addingReportingOverflow(m3.high)
        let carry2 = m2.high &+ (c1 ? 1 : 0)

        let m1 = mant.multipliedFullWidth(by: PayneHanekConstants.w1)
        let (p2, c2) = m1.low.addingReportingOverflow(carry2)
        let carry1 = m1.high &+ (c2 ? 1 : 0)

        let m0 = mant.multipliedFullWidth(by: PayneHanekConstants.w0)
        let (p3, c3) = m0.low.addingReportingOverflow(carry1)
        let p4 = m0.high &+ (c3 ? 1 : 0)
        return Limb5(p0: m3.low, p1: p1, p2: p2, p3: p3, p4: p4)
    }

    @inline(__always)
    private static func multiplyMantissaByFourWords(mant: UInt64, startIndex j0: Int) -> Limb5 {
        let words = Self.payneHanekTwoOverPiPointer.pointer
        let w0 = words[j0]
        let w1 = words[j0 + 1]
        let w2 = words[j0 + 2]
        let w3 = words[j0 + (PayneHanekConstants.prefixLimbCount - 1)]

        let m3 = mant.multipliedFullWidth(by: w3)
        let m2 = mant.multipliedFullWidth(by: w2)
        let (p1, c1) = m2.low.addingReportingOverflow(m3.high)
        let carry2 = m2.high &+ (c1 ? 1 : 0)

        let m1 = mant.multipliedFullWidth(by: w1)
        let (p2, c2) = m1.low.addingReportingOverflow(carry2)
        let carry1 = m1.high &+ (c2 ? 1 : 0)

        let m0 = mant.multipliedFullWidth(by: w0)
        let (p3, c3) = m0.low.addingReportingOverflow(carry1)
        let p4 = m0.high &+ (c3 ? 1 : 0)
        return Limb5(p0: m3.low, p1: p1, p2: p2, p3: p3, p4: p4)
    }

    @inline(__always)
    private static func extract64(from prod: Limb5, at bitIndex: Int) -> UInt64 {
        let word = bitIndex >> PayneHanekConstants.limbLog2Bits
        let shift = bitIndex & PayneHanekConstants.limbBitMask
        let lo = prod.limb(word) >> shift
        if shift == 0 {
            return lo
        }
        return lo | (prod.limb(word + 1) << (PayneHanekConstants.limbBits - shift))
    }

    @inline(__always)
    private static func convertFractionToRadiansHiLo(
        magHi: UInt64,
        magLo: UInt64,
        isNegative: Bool
    ) -> (Double, Double) {
        if magHi == 0, magLo == 0 {
            return (0.0, 0.0)
        }
        let lz: Int
        let normHi: UInt64
        let normLo: UInt64
        if magHi != 0 {
            lz = magHi.leadingZeroBitCount
            normHi = lz == 0 ? magHi : (magHi << lz) | (magLo >> (PayneHanekConstants.limbBits - lz))
            normLo = magLo << lz
        } else {
            let subLz = magLo.leadingZeroBitCount
            lz = PayneHanekConstants.limbBits + subLz
            normHi = magLo << subLz
            normLo = 0
        }

        let hi53 = normHi >> PayneHanekConstants.hi53RightShift
        let lo53 =
            ((normHi & PayneHanekConstants.low11BitMask) << PayneHanekConstants.lo53LeftShift)
            | (normLo >> PayneHanekConstants.lo53RightShift)
        let scaleHi = Double(
            bitPattern: UInt64(IEEE754.exponentBias - lz - IEEE754.significandBits) << IEEE754.mantissaBits
        )
        let scaleLo = Double(
            bitPattern: UInt64(IEEE754.exponentBias - lz - PayneHanekConstants.doubleSignificandBits)
                << IEEE754.mantissaBits
        )

        var fHi = Double(hi53) * scaleHi
        var fLo = Double(lo53) * scaleLo
        if isNegative {
            fHi = -fHi
            fLo = -fLo
        }

        let hpHi = MathConstants.halfPiHi
        let hpLo = MathConstants.halfPiLo
        let (prodHi, prodErr) = twoProd(fHi, hpHi)
        let prodLo = prodErr.addingProduct(fHi, hpLo).addingProduct(fLo, hpHi)
        return fastTwoSum(prodHi, prodLo)
    }

    /// Evaluates IEEE-754 `tan(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let overflow =
            (absBits &- SIMD2<UInt64>(repeating: 1))
            .>= TrigConstants.payneHanekThreshold.bitsSplat
        if _slowPath(any(overflow)) {
            return tanCold(x)
        }
        return tanFast(x)
    }

    /// Evaluates IEEE-754 `tan(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: tan(x.lowHalf), highHalf: tan(x.highHalf))
    }

    /// Evaluates IEEE-754 `tan(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: tan(x.lowHalf), highHalf: tan(x.highHalf))
    }

    // MARK: - Fast FMA Cody-Waite & Estrin r*cot(r) Kernel

    @inlinable
    @inline(__always)
    static func tanFast(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let invHalfPi = SIMD2<Double>(repeating: MathConstants.twoOverPi)
        let halfPi1 = SIMD2<Double>(repeating: MathConstants.halfPiHi)
        let halfPi2 = SIMD2<Double>(repeating: MathConstants.halfPiLo)
        let halfPi3 = SIMD2<Double>(repeating: MathConstants.halfPi3)

        let q = (x * invHalfPi).rounded(.toNearestOrAwayFromZero)
        let r1 = x.addingProduct(-q, halfPi1)
        let (rHi, rSumErr) = twoSum(r1, -q * halfPi2)
        let rLo = rSumErr.addingProduct(-q, halfPi3)
        let t = evaluateReducedTan(r: rHi, q: q)
        return t.addingProduct(rLo, SIMD2<Double>(repeating: 1.0).addingProduct(t, t))
    }

    @inlinable
    @inline(__always)
    static func evaluateReducedTan(r: SIMD2<Double>, q: SIMD2<Double>) -> SIMD2<Double> {
        let u = r * r
        let u2 = u * u
        let u4 = u2 * u2
        let p01 = SIMD2<Double>(repeating: RCotPoly.c1)
            .addingProduct(u, SIMD2<Double>(repeating: RCotPoly.c2))
        let p23 = SIMD2<Double>(repeating: RCotPoly.c3)
            .addingProduct(u, SIMD2<Double>(repeating: RCotPoly.c4))
        let p45 = SIMD2<Double>(repeating: RCotPoly.c5)
            .addingProduct(u, SIMD2<Double>(repeating: RCotPoly.c6))
        let p67 = SIMD2<Double>(repeating: RCotPoly.c7)
            .addingProduct(u, SIMD2<Double>(repeating: RCotPoly.c8))
        let p89 = SIMD2<Double>(repeating: RCotPoly.c9)
            .addingProduct(u, SIMD2<Double>(repeating: RCotPoly.c10))
        let q03 = p01.addingProduct(u2, p23)
        let q47 = p45.addingProduct(u2, p67)
        let qPoly = q03.addingProduct(u4, q47.addingProduct(u4, p89))
        let denR = SIMD2<Double>(repeating: 1.0).addingProduct(u, qPoly)

        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let isOdd = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let num = r.replacing(with: -denR, where: isOdd)
        let den = denR.replacing(with: r, where: isOdd)
        return num / den
    }

    // MARK: - Cold Path (Zero, Infinity, NaN, and 1280-Bit Payne-Hanek for |x| >= 2^27)

    @inline(__always)
    private static func reduceTanCold(
        _ x: SIMD2<Double>,
        absBits: SIMD2<UInt64>
    ) -> (rHi: SIMD2<Double>, rLo: SIMD2<Double>, q: SIMD2<Double>) {
        let isFast =
            (absBits &- SIMD2<UInt64>(repeating: 1))
            .< TrigConstants.payneHanekThreshold.bitsSplat
        var rHi = SIMD2<Double>.zero
        var rLo = SIMD2<Double>.zero
        var q = SIMD2<Double>.zero
        if any(isFast) {
            let safeX = x.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isFast)
            q = (safeX * SIMD2<Double>(repeating: MathConstants.twoOverPi)).rounded(.toNearestOrAwayFromZero)
            let r1 = safeX.addingProduct(-q, SIMD2<Double>(repeating: MathConstants.halfPiHi))
            let (hi, rSumErr) = twoSum(r1, -q * SIMD2<Double>(repeating: MathConstants.halfPiLo))
            rHi = hi
            rLo = rSumErr.addingProduct(-q, SIMD2<Double>(repeating: MathConstants.halfPi3))
        }
        for lane in 0..<2 where !isFast[lane] {
            let v = x[lane]
            if v != 0.0, v.isFinite {
                let (hi, lo, qi) = payneHanekReduceHiLo(v)
                rHi[lane] = hi
                rLo[lane] = lo
                q[lane] = Double(qi)
            }
        }
        return (rHi, rLo, q)
    }

    @usableFromInline
    @inline(never)
    static func tanCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let (rHi, rLo, q) = reduceTanCold(x, absBits: absBits)
        let t = evaluateReducedTan(r: rHi, q: q)
        var out = t.addingProduct(rLo, SIMD2<Double>(repeating: 1.0).addingProduct(t, t))
        out = out.replacing(with: x, where: x .== .zero)
        return out.replacing(with: x - x, where: absBits .>= SIMD2<UInt64>(repeating: IEEE754.infBits))
    }
}
