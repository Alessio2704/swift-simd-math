// MARK: - SIMD Trigonometric Math: sin, cos, sincos, tan (<= 2 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    /// Evaluates IEEE-754 simultaneous `sin(x), cos(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sincos(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let overflow = (absBits &- SIMD2<UInt64>(repeating: 1)) .>= SIMD2<UInt64>(repeating: 0x419F_FFFF_FFFF_FFFF)
        if _slowPath(any(overflow)) {
            return sincosCold(x)
        }
        return sincosFast(x)
    }

    /// Evaluates IEEE-754 `sin(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func sin(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let overflow = (absBits &- SIMD2<UInt64>(repeating: 1)) .>= SIMD2<UInt64>(repeating: 0x419F_FFFF_FFFF_FFFF)
        if _slowPath(any(overflow)) {
            return sinCold(x)
        }
        return sincosFast(x).sin
    }

    /// Evaluates IEEE-754 `cos(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func cos(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let overflow = (absBits &- SIMD2<UInt64>(repeating: 1)) .>= SIMD2<UInt64>(repeating: 0x419F_FFFF_FFFF_FFFF)
        if _slowPath(any(overflow)) {
            return cosCold(x)
        }
        return sincosFast(x).cos
    }

    // MARK: - Fast FMA Cody-Waite & Estrin Kernels

    @inlinable
    @inline(__always)
    static func sincosFast(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let invHalfPi = SIMD2<Double>(repeating: 6.36619772367581382e-01)
        let halfPi1 = SIMD2<Double>(repeating: 1.57079632679489656e+00)
        let halfPi2 = SIMD2<Double>(repeating: 6.12323399573676604e-17)
        let halfPi3 = SIMD2<Double>(repeating: -1.49738490485916983e-33)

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

        let ps01 = SIMD2<Double>(repeating: -1.66666666666666435e-01)
            .addingProduct(r2, SIMD2<Double>(repeating: 8.33333333332367254e-03))
        let ps23 = SIMD2<Double>(repeating: -1.98412698301532724e-04)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.75573136551872668e-06))
        let ps45 = SIMD2<Double>(repeating: -2.50507351186882901e-08)
            .addingProduct(r2, SIMD2<Double>(repeating: 1.58947432838633983e-10))
        let ps = ps01.addingProduct(r4, ps23.addingProduct(r4, ps45))
        let sinR = r.addingProduct(r * r2, ps)

        let pc01 = SIMD2<Double>(repeating: -4.99999999999996336e-01)
            .addingProduct(r2, SIMD2<Double>(repeating: 4.16666666665218982e-02))
        let pc23 = SIMD2<Double>(repeating: -1.38888888722309752e-03)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.48015789564113583e-05))
        let pc45 = SIMD2<Double>(repeating: -2.75552610933629672e-07)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.06304656433169899e-09))
        let pc = pc01.addingProduct(r4, pc23.addingProduct(r4, pc45))
        let cosR = SIMD2<Double>(repeating: 1.0).addingProduct(r2, pc)

        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let swapMask = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let rawSin = sinR.replacing(with: cosR, where: swapMask)
        let rawCos = cosR.replacing(with: sinR, where: swapMask)

        let two = SIMD2<Int64>(repeating: 2)
        let sinSign = (qInt & two) &<< 62
        let cosSign = ((qInt &+ 1) & two) &<< 62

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

    /// First 1,280 fractional bits of `2 / pi` in big-endian `UInt64` limbs.
    private static let twoOverPiWords: [UInt64] = [
        0xA2F9_836E_4E44_1529, 0xFC27_57D1_F534_DDC0, 0xDB62_9599_3C43_9041, 0xFE51_63AB_DEBB_C561,
        0xB724_6E3A_424D_D2E0, 0x0649_2EEA_09D1_921C, 0xFE1D_EB1C_B129_A73E, 0xE882_35F5_2EBB_4484,
        0xE99C_7026_B45F_7E41, 0x3991_D639_8353_39F4, 0x9C84_5F8B_BDF9_283B, 0x1FF8_97FF_DE05_980F,
        0xEF2F_118B_5A0A_6D1F, 0x6D36_7ECF_27CB_09B7, 0x4F46_3F66_9E5F_EA2D, 0x7527_BAC7_EBE5_F17B,
        0x3D07_39F7_8A52_92EA, 0x6BFB_5FB1_1F8D_5D08, 0x5603_3046_FC7B_6BAB, 0xF0CF_BC20_9AF4_361D
    ]

    @inlinable
    @inline(__always)
    static func evaluateReducedSinCosWithLo(
        r: SIMD2<Double>,
        rLo: SIMD2<Double>,
        q: SIMD2<Double>
    ) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let r2 = r * r
        let r4 = r2 * r2

        let ps01 = SIMD2<Double>(repeating: -1.66666666666666435e-01)
            .addingProduct(r2, SIMD2<Double>(repeating: 8.33333333332367254e-03))
        let ps23 = SIMD2<Double>(repeating: -1.98412698301532724e-04)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.75573136551872668e-06))
        let ps45 = SIMD2<Double>(repeating: -2.50507351186882901e-08)
            .addingProduct(r2, SIMD2<Double>(repeating: 1.58947432838633983e-10))
        let ps = ps01.addingProduct(r4, ps23.addingProduct(r4, ps45))
        let rawSin = r.addingProduct(r * r2, ps)

        let pc01 = SIMD2<Double>(repeating: -4.99999999999996336e-01)
            .addingProduct(r2, SIMD2<Double>(repeating: 4.16666666665218982e-02))
        let pc23 = SIMD2<Double>(repeating: -1.38888888722309752e-03)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.48015789564113583e-05))
        let pc45 = SIMD2<Double>(repeating: -2.75552610933629672e-07)
            .addingProduct(r2, SIMD2<Double>(repeating: 2.06304656433169899e-09))
        let pc = pc01.addingProduct(r4, pc23.addingProduct(r4, pc45))
        let rawCos = SIMD2<Double>(repeating: 1.0).addingProduct(r2, pc)

        let sinR = rawSin.addingProduct(rLo, rawCos)
        let cosR = rawCos.addingProduct(-rLo, rawSin)

        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let swapMask = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let rawSinOut = sinR.replacing(with: cosR, where: swapMask)
        let rawCosOut = cosR.replacing(with: sinR, where: swapMask)

        let two = SIMD2<Int64>(repeating: 2)
        let sinSign = (qInt & two) &<< 62
        let cosSign = ((qInt &+ 1) & two) &<< 62

        let sBits = unsafeBitCast(rawSinOut, to: SIMD2<Int64>.self) ^ sinSign
        let cBits = unsafeBitCast(rawCosOut, to: SIMD2<Int64>.self) ^ cosSign
        return (unsafeBitCast(sBits, to: SIMD2<Double>.self), unsafeBitCast(cBits, to: SIMD2<Double>.self))
    }

    @inline(__always)
    private static func reduceTrigCold(
        _ x: SIMD2<Double>,
        absBits: SIMD2<UInt64>
    ) -> (rHi: SIMD2<Double>, rLo: SIMD2<Double>, q: SIMD2<Double>) {
        let isFast = (absBits &- SIMD2<UInt64>(repeating: 1)) .< SIMD2<UInt64>(repeating: 0x419F_FFFF_FFFF_FFFF)
        let safeX = x.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isFast)
        var q = (safeX * SIMD2<Double>(repeating: 6.36619772367581382e-01)).rounded(.toNearestOrAwayFromZero)
        var rHi =
            safeX
            .addingProduct(-q, SIMD2<Double>(repeating: 1.57079632679489656e+00))
            .addingProduct(-q, SIMD2<Double>(repeating: 6.12323399573676604e-17))
            .addingProduct(-q, SIMD2<Double>(repeating: -1.49738490485916983e-33))
        var rLo = SIMD2<Double>.zero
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
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let (rHi, rLo, q) = reduceTrigCold(x, absBits: absBits)
        var sinOut = evaluateReducedSinCosWithLo(r: rHi, rLo: rLo, q: q).sin
        sinOut = sinOut.replacing(with: x, where: x .== .zero)
        return sinOut.replacing(with: x - x, where: absBits .>= SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000))
    }

    @usableFromInline
    @inline(never)
    static func cosCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let (rHi, rLo, q) = reduceTrigCold(x, absBits: absBits)
        var cosOut = evaluateReducedSinCosWithLo(r: rHi, rLo: rLo, q: q).cos
        cosOut = cosOut.replacing(with: SIMD2<Double>(repeating: 1.0), where: x .== .zero)
        return cosOut.replacing(with: x - x, where: absBits .>= SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000))
    }

    @usableFromInline
    @inline(never)
    static func sincosCold(_ x: SIMD2<Double>) -> (sin: SIMD2<Double>, cos: SIMD2<Double>) {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let (rHi, rLo, q) = reduceTrigCold(x, absBits: absBits)
        var (sinOut, cosOut) = evaluateReducedSinCosWithLo(r: rHi, rLo: rLo, q: q)
        let isZero = x .== .zero
        sinOut = sinOut.replacing(with: x, where: isZero)
        cosOut = cosOut.replacing(with: SIMD2<Double>(repeating: 1.0), where: isZero)
        let isNonFinite = absBits .>= SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000)
        let nan = x - x
        return (sinOut.replacing(with: nan, where: isNonFinite), cosOut.replacing(with: nan, where: isNonFinite))
    }

    private static func payneHanekReduceHiLo(_ x: Double) -> (rHi: Double, rLo: Double, quadrant: UInt64) {
        let bits = x.bitPattern
        let isNeg = (bits >> 63) != 0
        let exp = Int((bits >> 52) & 0x7FF) - 1023
        let mant = (bits & 0x000F_FFFF_FFFF_FFFF) | 0x0010_0000_0000_0000
        let p = exp - 52
        let j0 = p >= 2 ? (p - 2) >> 6 : 0

        let prod: Limb5
        if j0 == 0 {
            prod = multiplyMantissaByConstantPrefix(mant: mant)
        } else {
            prod = multiplyMantissaByFourWords(mant: mant, startIndex: j0)
        }
        let binaryPoint = 64 * (j0 + 4) - p

        var q = extract64(from: prod, at: binaryPoint) & 3
        let fracHi = extract64(from: prod, at: binaryPoint - 64)
        let fracLo = extract64(from: prod, at: binaryPoint - 128)

        let fracNeg = (fracHi >> 63) != 0
        let magHi: UInt64
        let magLo: UInt64
        if fracNeg {
            q = (q &+ 1) & 3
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
            q = (0 &- q) & 3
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
        let m3 = mant.multipliedFullWidth(by: 0xFE51_63AB_DEBB_C561)
        let m2 = mant.multipliedFullWidth(by: 0xDB62_9599_3C43_9041)
        let (p1, c1) = m2.low.addingReportingOverflow(m3.high)
        let carry2 = m2.high &+ (c1 ? 1 : 0)

        let m1 = mant.multipliedFullWidth(by: 0xFC27_57D1_F534_DDC0)
        let (p2, c2) = m1.low.addingReportingOverflow(carry2)
        let carry1 = m1.high &+ (c2 ? 1 : 0)

        let m0 = mant.multipliedFullWidth(by: 0xA2F9_836E_4E44_1529)
        let (p3, c3) = m0.low.addingReportingOverflow(carry1)
        let p4 = m0.high &+ (c3 ? 1 : 0)
        return Limb5(p0: m3.low, p1: p1, p2: p2, p3: p3, p4: p4)
    }

    private static func multiplyMantissaByFourWords(mant: UInt64, startIndex j0: Int) -> Limb5 {
        let w0 = twoOverPiWords[j0]
        let w1 = twoOverPiWords[j0 + 1]
        let w2 = twoOverPiWords[j0 + 2]
        let w3 = twoOverPiWords[j0 + 3]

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
        let word = bitIndex >> 6
        let shift = bitIndex & 63
        let lo = prod.limb(word) >> shift
        if shift == 0 {
            return lo
        }
        return lo | (prod.limb(word + 1) << (64 - shift))
    }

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
            normHi = lz == 0 ? magHi : (magHi << lz) | (magLo >> (64 - lz))
            normLo = magLo << lz
        } else {
            let subLz = magLo.leadingZeroBitCount
            lz = 64 + subLz
            normHi = magLo << subLz
            normLo = 0
        }

        let hi53 = normHi >> 11
        let lo53 = ((normHi & 0x7FF) << 42) | (normLo >> 22)
        let scaleHi = Double(bitPattern: UInt64(1023 - lz - 53) << 52)
        let scaleLo = Double(bitPattern: UInt64(1023 - lz - 106) << 52)

        var fHi = Double(hi53) * scaleHi
        var fLo = Double(lo53) * scaleLo
        if isNegative {
            fHi = -fHi
            fLo = -fLo
        }

        let hpHi = 1.57079632679489656e+00
        let hpLo = 6.12323399573676604e-17
        let prodHi = fHi * hpHi
        let prodLo = (-prodHi).addingProduct(fHi, hpHi).addingProduct(fHi, hpLo).addingProduct(fLo, hpHi)
        let rHi = prodHi + prodLo
        let rLo = (prodHi - rHi) + prodLo
        return (rHi, rLo)
    }

    /// Evaluates IEEE-754 `tan(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func tan(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let overflow = (absBits &- SIMD2<UInt64>(repeating: 1)) .>= SIMD2<UInt64>(repeating: 0x419F_FFFF_FFFF_FFFF)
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
        let invHalfPi = SIMD2<Double>(repeating: 6.36619772367581382e-01)
        let halfPi1 = SIMD2<Double>(repeating: 1.57079632679489656e+00)
        let halfPi2 = SIMD2<Double>(repeating: 6.12323399573676604e-17)
        let halfPi3 = SIMD2<Double>(repeating: -1.49738490485916983e-33)

        let q = (x * invHalfPi).rounded(.toNearestOrAwayFromZero)
        let r = x.addingProduct(-q, halfPi1).addingProduct(-q, halfPi2).addingProduct(-q, halfPi3)

        let u = r * r
        let u2 = u * u
        let u4 = u2 * u2
        let p01 = SIMD2<Double>(repeating: -3.33333333333333315e-01)
            .addingProduct(u, SIMD2<Double>(repeating: -2.22222222222223792e-02))
        let p23 = SIMD2<Double>(repeating: -2.11640211639373479e-03)
            .addingProduct(u, SIMD2<Double>(repeating: -2.11640211813618619e-04))
        let p45 = SIMD2<Double>(repeating: -2.13777973369386974e-05)
            .addingProduct(u, SIMD2<Double>(repeating: -2.16441520973364275e-06))
        let p67 = SIMD2<Double>(repeating: -2.19219640324982525e-07)
            .addingProduct(u, SIMD2<Double>(repeating: -2.23039397371981415e-08))
        let p89 = SIMD2<Double>(repeating: -2.13117846969655881e-09)
            .addingProduct(u, SIMD2<Double>(repeating: -3.14084100006416884e-10))
        let q03 = p01.addingProduct(u2, p23)
        let q47 = p45.addingProduct(u2, p67)
        let qPoly = q03.addingProduct(u4, q47.addingProduct(u4, p89))
        let denR = SIMD2<Double>(repeating: 1.0).addingProduct(u, qPoly)

        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let qInt = unsafeBitCast(q + magic, to: SIMD2<Int64>.self)
        let isOdd = (qInt & SIMD2<Int64>(repeating: 1)) .!= .zero

        let num = r.replacing(with: -denR, where: isOdd)
        let den = denR.replacing(with: r, where: isOdd)
        return num / den
    }

    // MARK: - Cold Path (Zero, Infinity, NaN, and 1280-Bit Payne-Hanek for |x| >= 2^27)

    @usableFromInline
    @inline(never)
    static func tanCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let isFast = (absBits &- SIMD2<UInt64>(repeating: 1)) .< SIMD2<UInt64>(repeating: 0x419F_FFFF_FFFF_FFFF)
        var out = tanFast(x.replacing(with: SIMD2<Double>(repeating: 1.0), where: .!isFast))
        for lane in 0..<2 where !isFast[lane] {
            out[lane] = tanColdScalar(x[lane])
        }
        return out
    }

    private static func tanColdScalar(_ x: Double) -> Double {
        if x == 0.0 {
            return x
        }
        if !x.isFinite {
            return x - x
        }
        let (r, rLo, q) = payneHanekReduceHiLo(x)
        let r2 = r * r
        var ps = -7.58669711770691831e-13
        ps = (1.60585316189861469e-10).addingProduct(r2, ps)
        ps = (-2.50521062324475780e-08).addingProduct(r2, ps)
        ps = (2.75573192193391672e-06).addingProduct(r2, ps)
        ps = (-1.98412698412650653e-04).addingProduct(r2, ps)
        ps = (8.33333333333333148e-03).addingProduct(r2, ps)
        ps = (-1.66666666666666657e-01).addingProduct(r2, ps)
        let sinTerm = (r * r2) * ps
        let sHi0 = r + sinTerm
        let sLo0 = (r - sHi0) + sinTerm

        var pc = -1.13679986540224937e-11
        pc = (2.08758867380470521e-09).addingProduct(r2, pc)
        pc = (-2.75573155663418950e-07).addingProduct(r2, pc)
        pc = (2.48015872936934593e-05).addingProduct(r2, pc)
        pc = (-1.38888888888807752e-03).addingProduct(r2, pc)
        pc = (4.16666666666666366e-02).addingProduct(r2, pc)
        pc = (-5.00000000000000000e-01).addingProduct(r2, pc)
        let cosTerm = r2 * pc
        let cHi0 = 1.0 + cosTerm
        let cLo0 = (1.0 - cHi0) + cosTerm

        let sLo = sLo0.addingProduct(rLo, cHi0)
        let sHi = sHi0 + sLo
        let sRem = (sHi0 - sHi) + sLo

        let cLo = cLo0.addingProduct(-rLo, sHi0)
        let cHi = cHi0 + cLo
        let cRem = (cHi0 - cHi) + cLo

        let (numHi, numLo, denHi, denLo) =
            (q & 1) == 0 ? (sHi, sRem, cHi, cRem) : (-cHi, -cRem, sHi, sRem)
        let quotient = numHi / denHi
        let residual = numHi.addingProduct(-quotient, denHi) + numLo.addingProduct(-quotient, denLo)
        return quotient + residual / denHi
    }
}
