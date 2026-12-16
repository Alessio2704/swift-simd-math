// MARK: - SIMD Error Functions: erf & erfc (<= 2 ULP, Adapted from ARM Optimized Routines)

extension SIMDMath {
    // MARK: - Public API: erf, erfc

    /// Evaluates IEEE-754 `erf(x)` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func erf(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.erfTablePointer.pointer
        let bits = unsafeBitCast(x, to: SIMD2<UInt64>.self)
        let signBit = bits & 0x8000_0000_0000_0000
        let ax = unsafeBitCast(bits & 0x7FFF_FFFF_FFFF_FFFF, to: SIMD2<Double>.self)
        let inRange = ax .< SIMD2<Double>(repeating: 6.0)
        let safeAx = ax.replacing(with: 0.0, where: .!inRange)
        let scaled = (safeAx * SIMD2<Double>(repeating: 128.0)).rounded(.down)
        let idx =
            unsafeBitCast(
                scaled + SIMD2<Double>(repeating: 0x1.8p+52),
                to: SIMD2<UInt64>.self
            ) & 1023
        let clampedIdx = idx.replacing(with: SIMD2<UInt64>(repeating: 768), where: .!inRange)
        let e0 = table[Int(truncatingIfNeeded: clampedIdx[0])]
        let e1 = table[Int(truncatingIfNeeded: clampedIdx[1])]
        let erfR = SIMD2(e0.erf, e1.erf)
        let scaleR = SIMD2(e0.scale, e1.scale)

        let r = scaled * SIMD2<Double>(repeating: 1.0 / 128.0)
        let d = safeAx - r
        let d2 = d * d
        let r2 = r * r
        let poly = erfTaylorTail(r: r, r2: r2, d: d, d2: d2)
        let approx = erfR.addingProduct(scaleR, d.addingProduct(-d2, poly))
        let mag = approx.replacing(with: SIMD2<Double>(repeating: 1.0), where: ax .>= SIMD2<Double>(repeating: 6.0))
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
        let absBits = bits & 0x7FFF_FFFF_FFFF_FFFF
        let maxABits = SIMD2<UInt64>(repeating: 0x403B_3E00_0000_0000)
        let a = unsafeBitCast(absBits.replacing(with: maxABits, where: absBits .>= maxABits), to: SIMD2<Double>.self)

        let shift = SIMD2<Double>(repeating: 0x1.0p+45)
        let z = a + shift
        let idx = unsafeBitCast(z, to: SIMD2<UInt64>.self) &- SIMD2<UInt64>(repeating: 0x42C0_0000_0000_0000)
        let e0 = table[Int(truncatingIfNeeded: idx[0])]
        let e1 = table[Int(truncatingIfNeeded: idx[1])]
        let erfcR = SIMD2(e0.erfc, e1.erfc)
        let scaleR = SIMD2(e0.scale, e1.scale)

        let r = z - shift
        let d = a - r
        let y = erfcTaylorTail(r: r, r2: r * r, d: d, d2: d * d)
        let raw = erfcR.addingProduct(-scaleR, d.addingProduct(-d * d, y))

        let sign = bits &>> 63
        let off = unsafeBitCast(sign &<< 62, to: SIMD2<Double>.self)
        let fac = unsafeBitCast((sign &<< 63) | SIMD2<UInt64>(repeating: 0x37F0_0000_0000_0000), to: SIMD2<Double>.self)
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
        let third = SIMD2<Double>(repeating: 0x1.5555555555556p-2)
        let p1 = r
        let p2 = third.addingProduct(-r2, third + third)
        let p3 = r * SIMD2<Double>(repeating: -0.5).addingProduct(r2, third)
        let p4 = SIMD2<Double>(repeating: -0x1.999999999999ap-4)
            .addingProduct(
                -r2,
                SIMD2<Double>(repeating: -0x1.999999999999ap-2)
                    .addingProduct(r2, SIMD2<Double>(repeating: 0x1.1111111111111p-3))
            )
        let p5 =
            r
            * (SIMD2<Double>(repeating: 0.5) * third)
            .addingProduct(
                r2,
                SIMD2<Double>(repeating: -0x1.c71c71c71c71cp-3)
                    .addingProduct(r2, SIMD2<Double>(repeating: 0x1.6c16c16c16c17p-5))
            )
        let p6 =
            (-p4) * SIMD2<Double>(repeating: 5.0 / 21.0)
            + (-r * p5) * SIMD2<Double>(repeating: 2.0 / 7.0)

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
        let third = SIMD2<Double>(repeating: 0x1.5555555555555p-2)
        let p1 = r
        let p2 = third.addingProduct(-r2, third + third)
        let p3 = r * SIMD2<Double>(repeating: -0.5).addingProduct(r2, third)
        let p4 = SIMD2<Double>(repeating: -0x1.999999999999ap-4)
            .addingProduct(
                -r2,
                SIMD2<Double>(repeating: -0x1.999999999999ap-2)
                    .addingProduct(r2, SIMD2<Double>(repeating: 0x1.1111111111111p-3))
            )
        let p5 =
            r
            * (SIMD2<Double>(repeating: 0.5) * third)
            .addingProduct(
                r2,
                SIMD2<Double>(repeating: -0x1.c71c71c71c71cp-3)
                    .addingProduct(r2, SIMD2<Double>(repeating: 0x1.6c16c16c16c17p-5))
            )
        let p6 =
            p4.addingProduct(p5, r * SIMD2<Double>(repeating: 0x1.3333333333333p+0))
            * SIMD2<Double>(repeating: -0x1.e79e79e79e79ep-3)
        let p7 =
            p5.addingProduct(p6, r * SIMD2<Double>(repeating: 0x1.2aaaaaaaaaaabp+0))
            * SIMD2<Double>(repeating: -0x1.b6db6db6db6dbp-3)
        let p8 =
            p6.addingProduct(p7, r * SIMD2<Double>(repeating: 0x1.2492492492492p+0))
            * SIMD2<Double>(repeating: -0x1.8e38e38e38e39p-3)
        let p9 =
            p7.addingProduct(p8, r * SIMD2<Double>(repeating: 0x1.2p+0))
            * SIMD2<Double>(repeating: -0x1.6c16c16c16c17p-3)
        let p10 =
            p8.addingProduct(p9, r * SIMD2<Double>(repeating: 0x1.1c71c71c71c72p+0))
            * SIMD2<Double>(repeating: -0x1.4f2094f2094f2p-3)

        let p90 = p9.addingProduct(d, p10)
        let p78 = p7.addingProduct(d, p8)
        let p56 = p5.addingProduct(d, p6)
        let p34 = p3.addingProduct(d, p4)
        let p12 = p1.addingProduct(d, p2)
        return p12.addingProduct(d2, p34.addingProduct(d2, p56.addingProduct(d2, p78.addingProduct(d2, p90))))
    }
}
