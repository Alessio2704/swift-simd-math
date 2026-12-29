// MARK: - SIMD Error Functions: erf & erfc (<= 2 ULP, Adapted from ARM Optimized Routines)

/// Taylor-series recurrence constants for `erf(r + d)` and `erfc(r + d)` around 1/128-spaced table nodes `r`.
///
/// Both `erf` and `erfc` expand `f(r + d)` around the nearest table node `r = idx / 128` where
/// `|d| <= 1/256`. Because the derivative of `erf(r)` is `(2/sqrt(pi)) * exp(-r^2)`, each
/// Taylor coefficient `p_k(r)` is a polynomial in `r` computed from the Hermite recurrence:
///
///     erf(r + d)  = erf(r)  + scale * d * (1 - d * (p1 + p2*d + ... + p6*d^5))
///     erfc(r + d) = erfc(r) - scale * d * (1 - d * (p1 + p2*d + ... + p10*d^9))
@usableFromInline
enum ErfTaylorPoly {
    /// `1 / 3` (rounded up) for `erfTaylorTail`.
    @inlinable @inline(__always) static var thirdUp: Double { 0x1.5555555555556p-2 }
    /// `1 / 3` (rounded to nearest) for `erfcTaylorTail`.
    @inlinable @inline(__always) static var third: Double { 0x1.5555555555555p-2 }
    /// `-1 / 10` (`p4` constant term).
    @inlinable @inline(__always) static var negTenth: Double { -0x1.999999999999ap-4 }
    /// `-2 / 5` (`p4` `r^2` coefficient).
    @inlinable @inline(__always) static var negTwoFifths: Double { -0x1.999999999999ap-2 }
    /// `2 / 15` (`p4` `r^4` coefficient).
    @inlinable @inline(__always) static var twoFifteenths: Double { 0x1.1111111111111p-3 }
    /// `-7 / 30` (`p5` `r^2` coefficient).
    @inlinable @inline(__always) static var negSevenThirtieths: Double { -0x1.c71c71c71c71cp-3 }
    /// `2 / 45` (`p5` `r^4` coefficient).
    @inlinable @inline(__always) static var twoFortyFifths: Double { 0x1.6c16c16c16c17p-5 }
    /// `5 / 21` (`erf` `p6` weight on `-p4`).
    @inlinable @inline(__always) static var erfP6P4Weight: Double { 5.0 / 21.0 }
    /// `2 / 7` (`erf` `p6` weight on `-r * p5`).
    @inlinable @inline(__always) static var erfP6P5Weight: Double { 2.0 / 7.0 }
    /// `6 / 5` (`erfc` `p6` recurrence ratio).
    @inlinable @inline(__always) static var erfcP6Ratio: Double { 0x1.3333333333333p+0 }
    /// `-5 / 21` (`erfc` `p6` recurrence scale).
    @inlinable @inline(__always) static var erfcP6Scale: Double { -0x1.e79e79e79e79ep-3 }
    /// `7 / 6` (`erfc` `p7` recurrence ratio).
    @inlinable @inline(__always) static var erfcP7Ratio: Double { 0x1.2aaaaaaaaaaabp+0 }
    /// `-3 / 14` (`erfc` `p7` recurrence scale).
    @inlinable @inline(__always) static var erfcP7Scale: Double { -0x1.b6db6db6db6dbp-3 }
    /// `8 / 7` (`erfc` `p8` recurrence ratio).
    @inlinable @inline(__always) static var erfcP8Ratio: Double { 0x1.2492492492492p+0 }
    /// `-7 / 36` (`erfc` `p8` recurrence scale).
    @inlinable @inline(__always) static var erfcP8Scale: Double { -0x1.8e38e38e38e39p-3 }
    /// `9 / 8` (`erfc` `p9` recurrence ratio).
    @inlinable @inline(__always) static var erfcP9Ratio: Double { 0x1.2p+0 }
    /// `-8 / 45` (`erfc` `p9` recurrence scale).
    @inlinable @inline(__always) static var erfcP9Scale: Double { -0x1.6c16c16c16c17p-3 }
    /// `10 / 9` (`erfc` `p10` recurrence ratio).
    @inlinable @inline(__always) static var erfcP10Ratio: Double { 0x1.1c71c71c71c72p+0 }
    /// `-9 / 55` (`erfc` `p10` recurrence scale).
    @inlinable @inline(__always) static var erfcP10Scale: Double { -0x1.4f2094f2094f2p-3 }
}

/// Table-indexing, domain-clamping, and branchless sign-folding constants for `erf` and `erfc`.
///
/// Both kernels index 1/128-spaced LUT nodes `r = idx / 128`:
/// - `erf` clamps `|x| >= 6.0` (where `erf(|x|) == 1.0` in `binary64`) and uses `magicRound`.
/// - `erfc` clamps `|x| >= 27.2421875` (`0x403B_3E00_0000_0000`, where `erfc(|x|) == 0.0` in
///   `binary64`) and uses `0x1.0p+45` magic rounding (`idx = bits(a + 2^45) - 0x42C0_0000_0000_0000`).
///   Because `erfcTable` stores values prescaled by `2^128` to avoid subnormals, negative inputs
///   fold branchlessly via `erfc(-x) = off + fac * raw` where `fac = (-1)^sign * 2^-128` and
///   `off = 2.0` for `x < 0` (else `0.0`), giving `erfc(-x) = 2 - erfc(x)`.
@usableFromInline
package enum ErfConstants {
    /// Saturation domain bound for `erf(x)` (`|x| >= 6.0` yields `±1.0` in `binary64`).
    @inlinable @inline(__always) package static var erfSaturationLimit: SIMDThreshold { SIMDThreshold(6.0) }
    /// Uniform LUT grid scale (`128.0` nodes per unit).
    @inlinable @inline(__always) static var erfGridScale: Double { 128.0 }
    /// Uniform LUT grid spacing (`1.0 / 128.0`).
    @inlinable @inline(__always) static var erfGridStep: Double { 1.0 / 128.0 }
    /// 10-bit table index mask (`1023`) for `erf` LUT lookup.
    @inlinable @inline(__always) static var erfIndexMask: UInt64 { 1023 }
    /// Fallback `erf` LUT index (`768`, corresponding to `r = 6.0`) for out-of-range lanes.
    @inlinable @inline(__always) static var erfClampIndex: UInt64 { 768 }
    /// Underflow clamp bound (`0x403B_3E00_0000_0000 = 27.2421875`) where `erfc(x)` saturates to `0.0`.
    @inlinable @inline(__always) package static var erfcUnderflowLimit: SIMDThreshold {
        SIMDThreshold(bitPattern: 0x403B_3E00_0000_0000)
    }
    /// Magic rounding constant `2^45` (`0x1.0p+45`) for `1/128`-grid `erfc` indexing.
    @inlinable @inline(__always) static var erfcMagicShift: Double { 0x1.0p+45 }
    /// Base bit pattern of `2^45` (`0x42C0_0000_0000_0000`) subtracted to extract the LUT index.
    @inlinable @inline(__always) static var erfcMagicShiftBits: UInt64 { 0x42C0_0000_0000_0000 }
    /// Left-shift (`62`) turning sign bit `0/1` into `0.0` (`0x0000...`) or `2.0` (`0x4000...`).
    @inlinable @inline(__always) static var erfcSignOffsetShift: UInt64 { 62 }
    /// Pre-scaled `erfc` table multiplier bit pattern (`0x37F0_0000_0000_0000`, `2^-128`).
    @inlinable @inline(__always) static var erfcScaleFactorBits: UInt64 { 0x37F0_0000_0000_0000 }
}

extension SIMDMath {
    // MARK: - Public API: erf, erfc

    /// Evaluates IEEE-754 `erf(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erf(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.erfTablePointer.pointer
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let ax = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)
        let inRange = ax .< ErfConstants.erfSaturationLimit.splat
        let safeAx = ax.replacing(with: 0.0, where: .!inRange)
        let scaled = (safeAx * SIMD2<Double>(repeating: ErfConstants.erfGridScale)).rounded(.down)
        let idx =
            unsafeBitCast(
                scaled + SIMD2<Double>(repeating: IEEE754.magicRound),
                to: SIMD2<UInt64>.self
            ) & ErfConstants.erfIndexMask
        let clampedIndex = idx.replacing(
            with: SIMD2<UInt64>(repeating: ErfConstants.erfClampIndex), where: .!inRange)
        let e0 = table[Int(truncatingIfNeeded: clampedIndex[0])]
        let e1 = table[Int(truncatingIfNeeded: clampedIndex[1])]
        let erfR = SIMD2(e0.erf, e1.erf)
        let scaleR = SIMD2(e0.scale, e1.scale)

        let r = scaled * SIMD2<Double>(repeating: ErfConstants.erfGridStep)
        let d = safeAx - r
        let d2 = d * d
        let r2 = r * r
        let poly = erfTaylorTail(r: r, r2: r2, d: d, d2: d2)
        let approx = erfR.addingProduct(scaleR, d.addingProduct(-d2, poly))
        let mag = approx.replacing(
            with: SIMD2<Double>(repeating: 1.0),
            where: ax .>= ErfConstants.erfSaturationLimit.splat
        )
        let signed = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        return signed.replacing(with: x + x, where: x .!= x)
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

    /// Evaluates IEEE-754 `erfc(x) = 1 - erf(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erfc(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.erfcTablePointer.pointer
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let absBits = bits & IEEE754.absMask
        let maxABits = ErfConstants.erfcUnderflowLimit.bitsSplat
        let a = unsafeBitCast(absBits.replacing(with: maxABits, where: absBits .>= maxABits), to: SIMD2<Double>.self)

        let shift = SIMD2<Double>(repeating: ErfConstants.erfcMagicShift)
        let z = a + shift
        let idx =
            unsafeBitCast(z, to: SIMD2<UInt64>.self)
            &- SIMD2<UInt64>(repeating: ErfConstants.erfcMagicShiftBits)
        let e0 = table[Int(truncatingIfNeeded: idx[0])]
        let e1 = table[Int(truncatingIfNeeded: idx[1])]
        let erfcR = SIMD2(e0.erfc, e1.erfc)
        let scaleR = SIMD2(e0.scale, e1.scale)

        let r = z - shift
        let d = a - r
        let y = erfcTaylorTail(r: r, r2: r * r, d: d, d2: d * d)
        let raw = erfcR.addingProduct(-scaleR, d.addingProduct(-d * d, y))

        let sign = bits &>> UInt64(IEEE754.signBitShift)
        let off = unsafeBitCast(sign &<< ErfConstants.erfcSignOffsetShift, to: SIMD2<Double>.self)
        let fac = unsafeBitCast(
            (sign &<< UInt64(IEEE754.signBitShift)) | SIMD2<UInt64>(repeating: ErfConstants.erfcScaleFactorBits),
            to: SIMD2<Double>.self
        )
        return off.addingProduct(fac, raw).replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `erfc(x) = 1 - erf(x)` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erfc(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: erfc(x.lowHalf), highHalf: erfc(x.highHalf))
    }

    /// Evaluates IEEE-754 `erfc(x) = 1 - erf(x)` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erfc(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: erfc(x.lowHalf), highHalf: erfc(x.highHalf))
    }

    // MARK: - Taylor & Rational Kernels

    @inlinable
    @inline(__always)
    static func erfTaylorTail(
        r: SIMD2<Double>,
        r2: SIMD2<Double>,
        d: SIMD2<Double>,
        d2: SIMD2<Double>
    ) -> SIMD2<Double> {
        let third = SIMD2<Double>(repeating: ErfTaylorPoly.thirdUp)
        let p1 = r
        let p2 = third.addingProduct(-r2, third + third)
        let p3 = r * SIMD2<Double>(repeating: -0.5).addingProduct(r2, third)
        let p4 = SIMD2<Double>(repeating: ErfTaylorPoly.negTenth)
            .addingProduct(
                -r2,
                SIMD2<Double>(repeating: ErfTaylorPoly.negTwoFifths)
                    .addingProduct(r2, SIMD2<Double>(repeating: ErfTaylorPoly.twoFifteenths))
            )
        let p5 =
            r
            * (SIMD2<Double>(repeating: 0.5) * third)
            .addingProduct(
                r2,
                SIMD2<Double>(repeating: ErfTaylorPoly.negSevenThirtieths)
                    .addingProduct(r2, SIMD2<Double>(repeating: ErfTaylorPoly.twoFortyFifths))
            )
        let p6 =
            (-p4) * SIMD2<Double>(repeating: ErfTaylorPoly.erfP6P4Weight)
            + (-r * p5) * SIMD2<Double>(repeating: ErfTaylorPoly.erfP6P5Weight)

        let p12 = p1.addingProduct(d, p2)
        let p34 = p3.addingProduct(d, p4)
        let p56 = p5.addingProduct(d, p6)
        return p12.addingProduct(d2, p34.addingProduct(d2, p56))
    }

    /// Evaluates degree-10 Taylor tail `poly(r, d)` for `erfc(r + d) = erfc(r) - scale * (d - d^2 * poly(r, d))`.
    @inlinable
    @inline(__always)
    static func erfcTaylorTail(
        r: SIMD2<Double>,
        r2: SIMD2<Double>,
        d: SIMD2<Double>,
        d2: SIMD2<Double>
    ) -> SIMD2<Double> {
        let third = SIMD2<Double>(repeating: ErfTaylorPoly.third)
        let p1 = r
        let p2 = third.addingProduct(-r2, third + third)
        let p3 = r * SIMD2<Double>(repeating: -0.5).addingProduct(r2, third)
        let p4 = SIMD2<Double>(repeating: ErfTaylorPoly.negTenth)
            .addingProduct(
                -r2,
                SIMD2<Double>(repeating: ErfTaylorPoly.negTwoFifths)
                    .addingProduct(r2, SIMD2<Double>(repeating: ErfTaylorPoly.twoFifteenths))
            )
        let p5 =
            r
            * (SIMD2<Double>(repeating: 0.5) * third)
            .addingProduct(
                r2,
                SIMD2<Double>(repeating: ErfTaylorPoly.negSevenThirtieths)
                    .addingProduct(r2, SIMD2<Double>(repeating: ErfTaylorPoly.twoFortyFifths))
            )
        let p6 =
            p4.addingProduct(p5, r * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP6Ratio))
            * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP6Scale)
        let p7 =
            p5.addingProduct(p6, r * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP7Ratio))
            * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP7Scale)
        let p8 =
            p6.addingProduct(p7, r * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP8Ratio))
            * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP8Scale)
        let p9 =
            p7.addingProduct(p8, r * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP9Ratio))
            * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP9Scale)
        let p10 =
            p8.addingProduct(p9, r * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP10Ratio))
            * SIMD2<Double>(repeating: ErfTaylorPoly.erfcP10Scale)

        let p90 = p9.addingProduct(d, p10)
        let p78 = p7.addingProduct(d, p8)
        let p56 = p5.addingProduct(d, p6)
        let p34 = p3.addingProduct(d, p4)
        let p12 = p1.addingProduct(d, p2)
        return p12.addingProduct(d2, p34.addingProduct(d2, p56.addingProduct(d2, p78.addingProduct(d2, p90))))
    }
}

// MARK: - SIMD Inverse Error Function: erfinv (Chebyshev Estrin-15 + Tail LUT)

@usableFromInline
package enum ErfInvConstants {
    /// Central polynomial cutoff (`|x| <= 0.5`).
    @inlinable @inline(__always) package static var centralBound: SIMDThreshold { SIMDThreshold(0.5) }
    /// Tail fast-path bound (`c = 1 - |x| < 0.125`, i.e., `|x| > 0.875`) where `u - poly` needs no `uLo` correction.
    @inlinable @inline(__always) static var tailFastBound: SIMDThreshold { SIMDThreshold(0.125) }
    /// Near-central tail boundary (`|x| = 0.875`, where `c = 1 - |x| = 0.125`).
    @inlinable @inline(__always) package static var tailNearCentralBound: SIMDThreshold { SIMDThreshold(0.875) }

    // P0: central |x| <= 0.5, r = x^2 in [0, 0.25], result = x * (c0Hi + (c0Lo + r * estrin15(r)))
    @inlinable @inline(__always) static var p0C0Hi: Double { 0x1.c5bf891b4ef6bp-1 }
    @inlinable @inline(__always) static var p0C0Lo: Double { -0x1.61adec05128e6p-55 }
    @inlinable @inline(__always) static var p0Lo0: SIMD4<Double> {
        SIMD4(0x1.db29fb2fee5e5p-3, 0x1.053c2c0ab907ep-3, 0x1.62847c47f2ffap-4, 0x1.0a13189695612p-4)
    }
    @inlinable @inline(__always) static var p0Lo1: SIMD4<Double> {
        SIMD4(0x1.a7c85e789a166p-5, 0x1.5eeae7c60e672p-5, 0x1.2abe946bcb1a4p-5, 0x1.0362baad0e061p-5)
    }
    @inlinable @inline(__always) static var p0Hi0: SIMD4<Double> {
        SIMD4(0x1.ce8fd0b7136fcp-6, 0x1.7c8509c1851d6p-6, 0x1.0563748cff366p-5, -0x1.bef0943c98e9fp-7)
    }
    @inlinable @inline(__always) static var p0Hi1: SIMD4<Double> {
        SIMD4(0x1.aef1c6b3fcdd4p-4, -0x1.e982dfd36a6c6p-4, 0x1.063bf23dd4b2bp-3, 0.0)
    }
}

extension SIMDMath {
    // MARK: - Public API: erfinv

    /// Evaluates IEEE-754 `erfinv(x)` on `SIMD2<Double>` for `x in [-1, 1]`.
    @inlinable
    @inline(__always)
    public static func erfinv(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bound = ErfInvConstants.centralBound.splat
        if _fastPath(all(abs(x) .<= bound)) {
            return erfInvCentral(x)
        }
        return erfinvNonCentral(x)
    }

    @usableFromInline
    @inline(never)
    static func erfinvNonCentral(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let x0 = x[0]
        let x1 = x[1]
        let ax0 = Swift.abs(x0)
        let ax1 = Swift.abs(x1)
        if _slowPath(!(ax0 < 1.0 && ax1 < 1.0)) {
            return erfinvCold(x)
        }
        let bound = ErfInvConstants.centralBound.value
        let c0 = ax0 <= bound
        let c1 = ax1 <= bound
        if !c0, !c1 {
            let mag = erfcInvTail(SIMD2(1.0 - ax0, 1.0 - ax1))
            let signBit = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.signMask
            return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        }
        let cIn = c0 ? x0 : x1
        let tAx = c0 ? ax1 : ax0
        let tSign = (c0 ? x1.bitPattern : x0.bitPattern) & IEEE754.signMask
        let cOut = erfInvCentralScalar(cIn)
        let tOut = Double(bitPattern: erfcInvTailScalar(1.0 - tAx).bitPattern | tSign)
        return c0 ? SIMD2(cOut, tOut) : SIMD2(tOut, cOut)
    }

    @usableFromInline
    @inline(never)
    static func erfinvCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & IEEE754.signMask
        let ax = unsafeBitCast(bits & IEEE754.absMask, to: SIMD2<Double>.self)
        let isInterior = ax .< 1.0
        var res = SIMD2<Double>.zero

        if any(isInterior) {
            let safeAx = ax.replacing(with: 0.0, where: .!isInterior)
            let isCentral = isInterior .& (safeAx .<= ErfInvConstants.centralBound.splat)
            let isTail = isInterior .& (safeAx .> ErfInvConstants.centralBound.splat)
            var mag = SIMD2<Double>.zero

            if any(isCentral) {
                let sx = safeAx.replacing(with: 0.0, where: .!isCentral)
                mag = mag.replacing(with: erfInvCentral(sx), where: isCentral)
            }
            if any(isTail) {
                let sx = safeAx.replacing(with: 0.75, where: .!isTail)
                mag = mag.replacing(with: erfcInvTail(1.0 - sx), where: isTail)
            }
            res = unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
        }

        let isOne = ax .== 1.0
        if any(isOne) {
            let infSigned = unsafeBitCast(
                SIMD2<UInt64>(repeating: Double.infinity.bitPattern) | signBit, to: SIMD2<Double>.self)
            res = res.replacing(with: infSigned, where: isOne)
        }
        let isInvalid = .!(ax .<= 1.0)
        return res.replacing(with: .nan, where: isInvalid)
    }

    /// Evaluates IEEE-754 `erfinv(x)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func erfinv(_ x: SIMD4<Double>) -> SIMD4<Double> {
        let bound = SIMD4<Double>(repeating: ErfInvConstants.centralBound.value)
        if _fastPath(all(abs(x) .<= bound)) {
            return SIMD4<Double>(lowHalf: erfInvCentral(x.lowHalf), highHalf: erfInvCentral(x.highHalf))
        }
        return SIMD4<Double>(lowHalf: erfinv(x.lowHalf), highHalf: erfinv(x.highHalf))
    }

    /// Evaluates IEEE-754 `erfinv(x)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func erfinv(_ x: SIMD8<Double>) -> SIMD8<Double> {
        let bound = SIMD8<Double>(repeating: ErfInvConstants.centralBound.value)
        if _fastPath(all(abs(x) .<= bound)) {
            let lo = SIMD4<Double>(
                lowHalf: erfInvCentral(x.lowHalf.lowHalf), highHalf: erfInvCentral(x.lowHalf.highHalf))
            let hi = SIMD4<Double>(
                lowHalf: erfInvCentral(x.highHalf.lowHalf), highHalf: erfInvCentral(x.highHalf.highHalf))
            return SIMD8<Double>(lowHalf: lo, highHalf: hi)
        }
        return SIMD8<Double>(lowHalf: erfinv(x.lowHalf), highHalf: erfinv(x.highHalf))
    }

    // MARK: - Public API: erfcinv

    /// Evaluates IEEE-754 `erfcinv(x)` on `SIMD2<Double>` for `x in [0, 2]`.
    @inlinable
    @inline(__always)
    public static func erfcinv(_ x: SIMD2<Double>) -> SIMD2<Double> {
        if _fastPath(all((x .>= 0.5) .& (x .<= 1.5))) {
            return erfInvCentral(1.0 - x)
        }
        return erfcinvNonCentral(x)
    }

    @usableFromInline
    @inline(never)
    static func erfcinvNonCentral(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let x0 = x[0]
        let x1 = x[1]
        if _slowPath(!(x0 > 0.0 && x0 < 2.0 && x1 > 0.0 && x1 < 2.0)) {
            return erfcinvCold(x)
        }
        let n0 = x0 > 1.0
        let n1 = x1 > 1.0
        let c0 = n0 ? (2.0 - x0) : x0
        let c1 = n1 ? (2.0 - x1) : x1
        let t0 = c0 < ErfInvConstants.centralBound.value
        let t1 = c1 < ErfInvConstants.centralBound.value
        if t0, t1 {
            let mag = erfcInvTail(SIMD2(c0, c1))
            return mag.replacing(with: -mag, where: SIMD2(x0, x1) .> 1.0)
        }
        let cIn = t0 ? (1.0 - c1) : (1.0 - c0)
        let tIn = t0 ? c0 : c1
        let cOut = erfInvCentralScalar(cIn)
        let tOut = erfcInvTailScalar(tIn)
        let m0 = t0 ? tOut : cOut
        let m1 = t0 ? cOut : tOut
        return SIMD2(n0 ? -m0 : m0, n1 ? -m1 : m1)
    }

    @usableFromInline
    @inline(never)
    static func erfcinvCold(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let isValid = (x .>= 0.0) .& (x .<= 2.0)
        let isInterior = (x .> 0.0) .& (x .< 2.0)
        var res = SIMD2<Double>.zero

        if any(isInterior) {
            let sx = x.replacing(with: 1.0, where: .!isInterior)
            let isNeg = sx .> 1.0
            let c = sx.replacing(with: 2.0 - sx, where: isNeg)
            let isCentral = isInterior .& (c .>= ErfInvConstants.centralBound.splat)
            let isTail = isInterior .& (c .< ErfInvConstants.centralBound.splat)
            var mag = SIMD2<Double>.zero

            if any(isCentral) {
                let sc = c.replacing(with: 1.0, where: .!isCentral)
                mag = mag.replacing(with: erfInvCentral(1.0 - sc), where: isCentral)
            }
            if any(isTail) {
                let sc = c.replacing(with: 0.25, where: .!isTail)
                mag = mag.replacing(with: erfcInvTail(sc), where: isTail)
            }
            let signed = mag.replacing(with: -mag, where: isNeg)
            res = signed.replacing(with: 0.0, where: sx .== 1.0)
        }

        res = res.replacing(with: .infinity, where: x .== 0.0)
        res = res.replacing(with: -.infinity, where: x .== 2.0)
        return res.replacing(with: .nan, where: .!isValid)
    }

    /// Evaluates IEEE-754 `erfcinv(x)` on `SIMD4<Double>`.
    @inlinable
    @inline(__always)
    public static func erfcinv(_ x: SIMD4<Double>) -> SIMD4<Double> {
        if _fastPath(all((x .>= 0.5) .& (x .<= 1.5))) {
            let d = 1.0 - x
            return SIMD4<Double>(lowHalf: erfInvCentral(d.lowHalf), highHalf: erfInvCentral(d.highHalf))
        }
        return SIMD4<Double>(lowHalf: erfcinv(x.lowHalf), highHalf: erfcinv(x.highHalf))
    }

    /// Evaluates IEEE-754 `erfcinv(x)` on `SIMD8<Double>`.
    @inlinable
    @inline(__always)
    public static func erfcinv(_ x: SIMD8<Double>) -> SIMD8<Double> {
        if _fastPath(all((x .>= 0.5) .& (x .<= 1.5))) {
            let d = 1.0 - x
            let lo = SIMD4<Double>(
                lowHalf: erfInvCentral(d.lowHalf.lowHalf), highHalf: erfInvCentral(d.lowHalf.highHalf))
            let hi = SIMD4<Double>(
                lowHalf: erfInvCentral(d.highHalf.lowHalf), highHalf: erfInvCentral(d.highHalf.highHalf))
            return SIMD8<Double>(lowHalf: lo, highHalf: hi)
        }
        return SIMD8<Double>(lowHalf: erfcinv(x.lowHalf), highHalf: erfcinv(x.highHalf))
    }

    // MARK: - Chebyshev Estrin-15 Evaluation Helpers

    @inlinable
    @inline(__always)
    static func estrin15(
        _ s: SIMD2<Double>,
        _ lo0: SIMD4<Double>,
        _ lo1: SIMD4<Double>,
        _ hi0: SIMD4<Double>,
        _ hi1: SIMD4<Double>
    ) -> SIMD2<Double> {
        let s2 = s * s
        let s4 = s2 * s2
        let s8 = s4 * s4
        let p01 = SIMD2<Double>(repeating: lo0[0]).addingProduct(SIMD2<Double>(repeating: lo0[1]), s)
        let p23 = SIMD2<Double>(repeating: lo0[2]).addingProduct(SIMD2<Double>(repeating: lo0[3]), s)
        let p45 = SIMD2<Double>(repeating: lo1[0]).addingProduct(SIMD2<Double>(repeating: lo1[1]), s)
        let p67 = SIMD2<Double>(repeating: lo1[2]).addingProduct(SIMD2<Double>(repeating: lo1[3]), s)
        let p89 = SIMD2<Double>(repeating: hi0[0]).addingProduct(SIMD2<Double>(repeating: hi0[1]), s)
        let p1011 = SIMD2<Double>(repeating: hi0[2]).addingProduct(SIMD2<Double>(repeating: hi0[3]), s)
        let p1213 = SIMD2<Double>(repeating: hi1[0]).addingProduct(SIMD2<Double>(repeating: hi1[1]), s)
        let p1415 = SIMD2<Double>(repeating: hi1[2]).addingProduct(SIMD2<Double>(repeating: hi1[3]), s)
        let p03 = p01.addingProduct(p23, s2)
        let p47 = p45.addingProduct(p67, s2)
        let p811 = p89.addingProduct(p1011, s2)
        let p1215 = p1213.addingProduct(p1415, s2)
        let p07 = p03.addingProduct(p47, s4)
        let p815 = p811.addingProduct(p1215, s4)
        return p07.addingProduct(p815, s8)
    }

    @inlinable
    @inline(__always)
    static func estrin15(
        _ s: Double,
        _ lo0: SIMD4<Double>,
        _ lo1: SIMD4<Double>,
        _ hi0: SIMD4<Double>,
        _ hi1: SIMD4<Double>
    ) -> Double {
        let s2 = s * s
        let s4 = s2 * s2
        let s8 = s4 * s4
        let p01 = lo0[0].addingProduct(lo0[1], s)
        let p23 = lo0[2].addingProduct(lo0[3], s)
        let p45 = lo1[0].addingProduct(lo1[1], s)
        let p67 = lo1[2].addingProduct(lo1[3], s)
        let p89 = hi0[0].addingProduct(hi0[1], s)
        let p1011 = hi0[2].addingProduct(hi0[3], s)
        let p1213 = hi1[0].addingProduct(hi1[1], s)
        let p1415 = hi1[2].addingProduct(hi1[3], s)
        let p03 = p01.addingProduct(p23, s2)
        let p47 = p45.addingProduct(p67, s2)
        let p811 = p89.addingProduct(p1011, s2)
        let p1215 = p1213.addingProduct(p1415, s2)
        let p07 = p03.addingProduct(p47, s4)
        let p815 = p811.addingProduct(p1215, s4)
        return p07.addingProduct(p815, s8)
    }

    @inlinable
    @inline(__always)
    static func erfInvCentral(_ ax: SIMD2<Double>) -> SIMD2<Double> {
        let r = ax * ax
        let tail = estrin15(
            r,
            ErfInvConstants.p0Lo0, ErfInvConstants.p0Lo1,
            ErfInvConstants.p0Hi0, ErfInvConstants.p0Hi1
        )
        let lo = SIMD2<Double>(repeating: ErfInvConstants.p0C0Lo).addingProduct(r, tail)
        return ax * (SIMD2<Double>(repeating: ErfInvConstants.p0C0Hi) + lo)
    }

    @inlinable
    @inline(__always)
    static func erfInvCentralScalar(_ ax: Double) -> Double {
        let r = ax * ax
        let tail = estrin15(
            r,
            ErfInvConstants.p0Lo0, ErfInvConstants.p0Lo1,
            ErfInvConstants.p0Hi0, ErfInvConstants.p0Hi1
        )
        let lo = ErfInvConstants.p0C0Lo.addingProduct(r, tail)
        return ax * (ErfInvConstants.p0C0Hi + lo)
    }

    @inlinable
    @inline(__always)
    static func erfcInvTail(_ c: SIMD2<Double>) -> SIMD2<Double> {
        let fastBound = ErfInvConstants.tailFastBound.value
        let minNorm = Double.leastNormalMagnitude
        if _slowPath(c[0] >= fastBound || c[1] >= fastBound || c[0] < minNorm || c[1] < minNorm) {
            return erfcInvTailNonFast(c)
        }
        let logTable = Self.logTablePointer.pointer
        let cBits = unsafeBitCast(c, to: SIMD2<UInt64>.self)
        let uOff = cBits &- SIMD2<UInt64>(repeating: LogConstants.galOffsetBits)
        let k = SIMD2<Double>(unsafeBitCast(uOff, to: SIMD2<Int64>.self) &>> Int64(IEEE754.mantissaBits))
        let z = unsafeBitCast(cBits &- (uOff & IEEE754.expSignMask), to: SIMD2<Double>.self)
        let logIdx = (uOff &>> LogConstants.galIndexShift) & LogConstants.galIndexMask
        let le0 = logTable[Int(truncatingIfNeeded: logIdx[0])]
        let le1 = logTable[Int(truncatingIfNeeded: logIdx[1])]
        let invC = SIMD2(le0.invC, le1.invC)
        let logC = SIMD2(le0.logC, le1.logC)
        let r = SIMD2<Double>(repeating: -1.0).addingProduct(z, invC)
        let logTail = logC + (r + logGalPoly(r)).addingProduct(k, SIMD2<Double>(repeating: MathConstants.ln2SplitLo))
        let neg = (-logTail).addingProduct(-k, SIMD2<Double>(repeating: MathConstants.ln2SplitHi))

        let u = neg.squareRoot()
        let uBits = unsafeBitCast(u, to: SIMD2<UInt64>.self)
        let baseBits = SIMD2<UInt64>(repeating: 0x3FEA_0000_0000_0000)
        let idx = (uBits &- baseBits) &>> 47
        let centerMask = SIMD2<UInt64>(repeating: ~0x0000_7FFF_FFFF_FFFF)
        let centerHalf = SIMD2<UInt64>(repeating: 0x0000_4000_0000_0000)
        let center = unsafeBitCast((uBits & centerMask) | centerHalf, to: SIMD2<Double>.self)

        let pairTable = UnsafeRawPointer(Self.erfcInvTailTablePointer.pointer)
            .assumingMemoryBound(to: SIMD2<Double>.self)
        let p0 = pairTable + (Int(truncatingIfNeeded: idx[0]) &<< 2)
        let p1 = pairTable + (Int(truncatingIfNeeded: idx[1]) &<< 2)
        let s = u - center
        let s2 = s * s
        let s4 = s2 * s2
        let s2Lane0 = SIMD2<Double>(repeating: s2[0])
        let s4Lane0 = SIMD2<Double>(repeating: s4[0])
        let ev0 = p0[0].addingProduct(p0[1], s2Lane0)
            .addingProduct(p0[2].addingProduct(p0[3], s2Lane0), s4Lane0)
        let s2Lane1 = SIMD2<Double>(repeating: s2[1])
        let s4Lane1 = SIMD2<Double>(repeating: s4[1])
        let ev1 = p1[0].addingProduct(p1[1], s2Lane1)
            .addingProduct(p1[2].addingProduct(p1[3], s2Lane1), s4Lane1)
        let poly = SIMD2(ev0[0], ev1[0]).addingProduct(SIMD2(ev0[1], ev1[1]), s)
        return u - poly
    }

    @usableFromInline
    @inline(never)
    static func erfcInvTailNonFast(_ c: SIMD2<Double>) -> SIMD2<Double> {
        let fastBound = ErfInvConstants.tailFastBound.value
        let minNorm = Double.leastNormalMagnitude
        let r0: Double =
            c[0] < minNorm
            ? erfcInvTailSubnormal(SIMD2<Double>(repeating: c[0]))[0]
            : (c[0] < fastBound ? erfcInvTailFastScalar(c[0]) : erfcInvTailNearCentralScalar(c[0]))
        let r1: Double =
            c[1] < minNorm
            ? erfcInvTailSubnormal(SIMD2<Double>(repeating: c[1]))[0]
            : (c[1] < fastBound ? erfcInvTailFastScalar(c[1]) : erfcInvTailNearCentralScalar(c[1]))
        return SIMD2(r0, r1)
    }

    @inlinable
    @inline(__always)
    static func erfcInvTailSubnormal(_ c: SIMD2<Double>) -> SIMD2<Double> {
        let normC = c * SIMD2<Double>(repeating: IEEE754.subnormalScale)
        let expAdj = SIMD2<Int64>(repeating: Int64(IEEE754.subnormalExpAdjust))
        let neg = -logTableFast(
            u: unsafeBitCast(normC, to: SIMD2<UInt64>.self),
            expAdjust: expAdj,
            table: Self.logTablePointer.pointer
        )
        let u = neg.squareRoot()
        let uBits = unsafeBitCast(u, to: SIMD2<UInt64>.self)
        let baseBits = SIMD2<UInt64>(repeating: 0x3FEA_0000_0000_0000)
        let rawIdx = (uBits &- baseBits) &>> 47
        let clampedIdx = rawIdx.replacing(with: 162, where: rawIdx .> 162)
        let safeIdx = clampedIdx.replacing(with: 0, where: uBits .< baseBits)
        let centerMask = SIMD2<UInt64>(repeating: ~0x0000_7FFF_FFFF_FFFF)
        let centerHalf = SIMD2<UInt64>(repeating: 0x0000_4000_0000_0000)
        let center = unsafeBitCast((uBits & centerMask) | centerHalf, to: SIMD2<Double>.self)
        let table = Self.erfcInvTailTablePointer.pointer
        let t0 = table + (Int(truncatingIfNeeded: safeIdx[0]) &<< 3)
        let t1 = table + (Int(truncatingIfNeeded: safeIdx[1]) &<< 3)
        let s = u - center
        let s2 = s * s
        let s4 = s2 * s2
        let p01 = SIMD2(t0[0], t1[0]).addingProduct(SIMD2(t0[1], t1[1]), s)
        let p23 = SIMD2(t0[2], t1[2]).addingProduct(SIMD2(t0[3], t1[3]), s)
        let p45 = SIMD2(t0[4], t1[4]).addingProduct(SIMD2(t0[5], t1[5]), s)
        let p67 = SIMD2(t0[6], t1[6]).addingProduct(SIMD2(t0[7], t1[7]), s)
        let p03 = p01.addingProduct(p23, s2)
        let p47 = p45.addingProduct(p67, s2)
        return u - p03.addingProduct(p47, s4)
    }

    @inlinable
    @inline(__always)
    static func erfcInvTailScalar(_ c: Double) -> Double {
        if _slowPath(c >= ErfInvConstants.tailFastBound.value) {
            return erfcInvTailNearCentralScalar(c)
        }
        if _slowPath(c < Double.leastNormalMagnitude) {
            return erfcInvTailSubnormal(SIMD2<Double>(repeating: c))[0]
        }
        return erfcInvTailFastScalar(c)
    }

    @inlinable
    @inline(__always)
    static func erfcInvTailFastScalar(_ c: Double) -> Double {
        let logTable = Self.logTablePointer.pointer
        let cBits = c.bitPattern
        let uOff = cBits &- LogConstants.galOffsetBits
        let k = Double(Int64(bitPattern: uOff) &>> Int64(IEEE754.mantissaBits))
        let z = Double(bitPattern: cBits &- (uOff & IEEE754.expSignMask))
        let logIdx = Int(truncatingIfNeeded: (uOff &>> LogConstants.galIndexShift) & LogConstants.galIndexMask)
        let le = logTable[logIdx]
        let r = (-1.0).addingProduct(z, le.invC)
        let logTail = le.logC + (r + logGalPoly(r)).addingProduct(k, MathConstants.ln2SplitLo)
        let neg = (-logTail).addingProduct(-k, MathConstants.ln2SplitHi)

        let u = neg.squareRoot()
        let uBits = u.bitPattern
        let idx = Int(truncatingIfNeeded: (uBits &- 0x3FEA_0000_0000_0000) &>> 47)
        let center = Double(bitPattern: (uBits & ~0x0000_7FFF_FFFF_FFFF) | 0x0000_4000_0000_0000)
        let pairTable = UnsafeRawPointer(Self.erfcInvTailTablePointer.pointer)
            .assumingMemoryBound(to: SIMD2<Double>.self)
        let p = pairTable + (idx &<< 2)
        let s = u - center
        let s2 = s * s
        let s4 = s2 * s2
        let s2Vec = SIMD2<Double>(repeating: s2)
        let s4Vec = SIMD2<Double>(repeating: s4)
        let ev = p[0].addingProduct(p[1], s2Vec)
            .addingProduct(p[2].addingProduct(p[3], s2Vec), s4Vec)
        let poly = ev[0].addingProduct(ev[1], s)
        return u - poly
    }

    @usableFromInline
    @inline(never)
    static func erfcInvTailNearCentralScalar(_ c: Double) -> Double {
        let logTable = Self.logTablePointer.pointer
        let cBits = c.bitPattern
        let uOff = cBits &- LogConstants.galOffsetBits
        let k = Double(Int64(bitPattern: uOff) &>> Int64(IEEE754.mantissaBits))
        let z = Double(bitPattern: cBits &- (uOff & IEEE754.expSignMask))
        let logIdx = Int(truncatingIfNeeded: (uOff &>> LogConstants.galIndexShift) & LogConstants.galIndexMask)
        let le = logTable[logIdx]
        let r = (-1.0).addingProduct(z, le.invC)
        let logTail = le.logC + (r + logGalPoly(r)).addingProduct(k, MathConstants.ln2SplitLo)
        let kHi = -k * MathConstants.ln2SplitHi
        let (negHi, negLo) = fastTwoSum(kHi, -logTail)

        let u = negHi.squareRoot()
        let uBits = u.bitPattern
        let inv2U = Double(bitPattern: 0x7FD0_0000_0000_0000 &- uBits)
        let uLo = (negHi.addingProduct(-u, u) + negLo) * inv2U

        let idx = Int(truncatingIfNeeded: (uBits &- 0x3FEA_0000_0000_0000) &>> 47)
        let center = Double(bitPattern: (uBits & ~0x0000_7FFF_FFFF_FFFF) | 0x0000_4000_0000_0000)
        let pairTable = UnsafeRawPointer(Self.erfcInvTailTablePointer.pointer)
            .assumingMemoryBound(to: SIMD2<Double>.self)
        let p = pairTable + (idx &<< 2)
        let s = u - center
        let s2 = s * s
        let s4 = s2 * s2
        let s2Vec = SIMD2<Double>(repeating: s2)
        let s4Vec = SIMD2<Double>(repeating: s4)
        let ev = p[0].addingProduct(p[1], s2Vec)
            .addingProduct(p[2].addingProduct(p[3], s2Vec), s4Vec)
        let poly = ev[0].addingProduct(ev[1], s)
        return (u - poly).addingProduct(1.0 - p[0][1], uLo)
    }
}
