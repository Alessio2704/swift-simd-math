// MARK: - SIMD Cube Root & Overflow-Safe Hypotenuse: cbrt, hypot (<= 1 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    // MARK: - Public API: cbrt, hypot

    /// Evaluates IEEE-754 `cbrt(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func cbrt(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF)
        let absMinus1 = absBits &- SIMD2<UInt64>(repeating: 1)
        let isSubnormal = absMinus1 .< SIMD2<UInt64>(repeating: 0x000F_FFFF_FFFF_FFFF)

        let scaled = x.replacing(with: x * SIMD2<Double>(repeating: 0x1.0p60), where: isSubnormal)
        let scaledBits = unsafeBitCast(scaled, to: SIMD2<UInt64>.self)
        var out = cbrtFast(bits: scaledBits, absBits: scaledBits & SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF))
        out = out.replacing(with: out * SIMD2<Double>(repeating: 0x1.0p-20), where: isSubnormal)
        let isSpecial = absMinus1 .>= SIMD2<UInt64>(repeating: 0x7FEF_FFFF_FFFF_FFFF)
        return out.replacing(with: x + x, where: isSpecial)
    }

    /// Evaluates IEEE-754 `cbrt(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func cbrt(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: cbrt(x.lowHalf), highHalf: cbrt(x.highHalf))
    }

    /// Evaluates IEEE-754 `cbrt(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func cbrt(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: cbrt(x.lowHalf), highHalf: cbrt(x.highHalf))
    }

    /// Evaluates overflow/underflow-safe IEEE-754 `hypot(x, y)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func hypot(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let axBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let ayBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let swap = ayBits .> axBits
        let maxBits = axBits.replacing(with: ayBits, where: swap)
        if _slowPath(
            any(
                (maxBits &- SIMD2<UInt64>(repeating: 0x23D0_0000_0000_0000))
                    .>= SIMD2<UInt64>(repeating: 0x3B60_0000_0000_0000)
            )
        ) {
            return hypotCold(x, y)
        }
        let minBits = ayBits.replacing(with: axBits, where: swap)
        let hi = unsafeBitCast(maxBits, to: SIMD2<Double>.self)
        let lo = unsafeBitCast(minBits, to: SIMD2<Double>.self)
        return (hi * hi).addingProduct(lo, lo).squareRoot()
    }

    /// Evaluates overflow/underflow-safe IEEE-754 `hypot(x, y)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func hypot(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: hypot(x.lowHalf, y.lowHalf), highHalf: hypot(x.highHalf, y.highHalf))
    }

    /// Evaluates overflow/underflow-safe IEEE-754 `hypot(x, y)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func hypot(_ x: SIMD8<Double>, _ y: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: hypot(x.lowHalf, y.lowHalf), highHalf: hypot(x.highHalf, y.highHalf))
    }

    // MARK: - Fast cbrt Kernel (Deg-6 Estrin Initial Guess + 1 Residual Halley Iteration)

    @inlinable
    @inline(__always)
    static func cbrtFast(bits: SIMD2<UInt64>, absBits: SIMD2<UInt64>) -> SIMD2<Double> {
        let signBit = bits & SIMD2<UInt64>(repeating: 0x8000_0000_0000_0000)
        let expF =
            unsafeBitCast(
                (absBits &>> 52) | SIMD2<UInt64>(repeating: 0x4330_0000_0000_0000),
                to: SIMD2<Double>.self
            ) - SIMD2<Double>(repeating: 0x1.0p52)
        let qF = (expF * SIMD2<Double>(repeating: 0x1.5555555555556p-2)).rounded(.down)
        let remF = expF.addingProduct(-qF, SIMD2<Double>(repeating: 3.0))

        let mBits = (absBits & 0x000F_FFFF_FFFF_FFFF) | 0x3FF0_0000_0000_0000
        let m = unsafeBitCast(mBits, to: SIMD2<Double>.self)
        let m2 = m * m
        let m4 = m2 * m2

        let p01 = SIMD2<Double>(repeating: 4.48642630804157450e-01)
            .addingProduct(m, SIMD2<Double>(repeating: 9.43733811755257501e-01))
        let p23 = SIMD2<Double>(repeating: -6.55068561722187970e-01)
            .addingProduct(m, SIMD2<Double>(repeating: 3.75147530142035612e-01))
        let p46 = SIMD2<Double>(repeating: -1.39248531710316176e-01)
            .addingProduct(m, SIMD2<Double>(repeating: 2.94967042519149458e-02))
            .addingProduct(m2, SIMD2<Double>(repeating: -2.70333387041206104e-03))
        let poly = p01.addingProduct(m2, p23).addingProduct(m4, p46)

        let isRem1 = remF .== SIMD2<Double>(repeating: 1.0)
        let isRem2 = remF .== SIMD2<Double>(repeating: 2.0)
        let uScale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 2.0), where: isRem1)
            .replacing(with: SIMD2<Double>(repeating: 4.0), where: isRem2)
        let yScale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 1.25992104989487319e+00), where: isRem1)
            .replacing(with: SIMD2<Double>(repeating: 1.58740105196819958e+00), where: isRem2)

        let u = m * uScale
        let y = poly * yScale
        let y2 = y * y
        let y2Err = (-y2).addingProduct(y, y)
        let y3 = y * y2
        let residual = u.addingProduct(-y, y2).addingProduct(-y, y2Err)
        let refined = y.addingProduct(y, residual / u.addingProduct(SIMD2<Double>(repeating: 2.0), y3))

        let qBits = unsafeBitCast(
            qF + SIMD2<Double>(repeating: 6_755_399_441_055_744.0), to: SIMD2<UInt64>.self
        )
        let pow2 = unsafeBitCast((qBits &+ SIMD2<UInt64>(repeating: 682)) &<< 52, to: SIMD2<Double>.self)
        let mag = refined * pow2
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    // MARK: - Cold Path (hypot Subnormals, Overflow, Inf, NaN)

    @usableFromInline
    @inline(never)
    static func hypotCold(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let axBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let ayBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & 0x7FFF_FFFF_FFFF_FFFF
        let qNaNBit = SIMD2<UInt64>(repeating: 0x0008_0000_0000_0000)
        let infBits = SIMD2<UInt64>(repeating: 0x7FF0_0000_0000_0000)
        let isSNaN =
            ((axBits .> infBits) .& ((axBits & qNaNBit) .== .zero))
            .| ((ayBits .> infBits) .& ((ayBits & qNaNBit) .== .zero))
        let isInf = (axBits .== infBits) .| (ayBits .== infBits)
        let isNaN = (axBits .> infBits) .| (ayBits .> infBits)

        let swap = ayBits .> axBits
        let maxBits = axBits.replacing(with: ayBits, where: swap)
        let minBits = ayBits.replacing(with: axBits, where: swap)
        let hi = unsafeBitCast(maxBits, to: SIMD2<Double>.self)
        let lo = unsafeBitCast(minBits, to: SIMD2<Double>.self)

        let isLarge = maxBits .>= SIMD2<UInt64>(repeating: 0x5F30_0000_0000_0000)
        let isSmall = maxBits .< SIMD2<UInt64>(repeating: 0x23D0_0000_0000_0000)
        let scale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 0x1.0p-600), where: isLarge)
            .replacing(with: SIMD2<Double>(repeating: 0x1.0p600), where: isSmall)
        let invScale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 0x1.0p600), where: isLarge)
            .replacing(with: SIMD2<Double>(repeating: 0x1.0p-600), where: isSmall)

        let hs = hi * scale
        let ls = lo * scale
        var out = (hs * hs).addingProduct(ls, ls).squareRoot() * invScale
        out = out.replacing(with: x + y, where: isNaN)
        return out.replacing(with: SIMD2<Double>(repeating: .infinity), where: isInf .& .!isSNaN)
    }
}
