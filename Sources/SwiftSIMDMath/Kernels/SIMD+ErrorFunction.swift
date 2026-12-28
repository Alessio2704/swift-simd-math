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
