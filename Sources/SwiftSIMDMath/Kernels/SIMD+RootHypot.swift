// MARK: - SIMD Cube Root, Reciprocal Square Root & Hypotenuse: cbrt, rsqrt, hypot (<= 1 ULP, Pure Swift IEEE-754)

/// Degree-6 Minimax initial-guess polynomial for `m^(1/3)` on `m in [0.5, 1.0)`.
///
/// Used by `cbrtFast` to seed a single residual Halley cube-root iteration (`<= 1 ULP`).
/// The degree-6 approximation achieves `< 10^-6` relative error on `[0.5, 1)`, so cubic-convergent
/// Halley refinement `(10^-6)^3 = 10^-18` reaches full 53-bit precision in one step:
///
///     cbrt(m) ≈ c0 + c1*m + c2*m^2 + c3*m^3 + c4*m^4 + c5*m^5 + c6*m^6
@usableFromInline
enum CbrtPoly {
    /// Constant term (`m^0`).
    @inlinable @inline(__always) static var c0: Double { 4.48642630804157450e-01 }
    /// Linear term (`m^1`).
    @inlinable @inline(__always) static var c1: Double { 9.43733811755257501e-01 }
    /// Quadratic term (`m^2`).
    @inlinable @inline(__always) static var c2: Double { -6.55068561722187970e-01 }
    /// Cubic term (`m^3`).
    @inlinable @inline(__always) static var c3: Double { 3.75147530142035612e-01 }
    /// Quartic term (`m^4`).
    @inlinable @inline(__always) static var c4: Double { -1.39248531710316176e-01 }
    /// Quintic term (`m^5`).
    @inlinable @inline(__always) static var c5: Double { 2.94967042519149458e-02 }
    /// Sextic term (`m^6`).
    @inlinable @inline(__always) static var c6: Double { -2.70333387041206104e-03 }
}

/// Domain-scaling and exponent-splitting constants for `cbrt` and `hypot`.
///
/// - `cbrt`: normalizes subnormals by `2^60` (unscaled by `2^-20`), splits the unbiased exponent
///   `e = 3*q + rem` via `floor(e * ceil(1/3))` and `rem in {0, 1, 2}`, and re-biases `q` with
///   `682 = 1023 - 341`: for `x = m * 2^e` with `m in [1, 2)` and biased exponent
///   `e_b = e + 1023 = 3*q + r`, `1023 = 3 * 341` gives `(e - r) / 3 + 1023 = q + (1023 - 341) = q + 682`,
///   reconstructing `2^(q - 341)` in `binary64` with `m` shifted to `[0.5, 1.0)`.
/// - `hypot`: fast-path checks `(maxBits - 2^-450) >= (2^500 - 2^-450)` (`0x3B60_0000_0000_0000`),
///   and the cold path rescales extreme inputs by `2^±600`.
@usableFromInline
package enum RootHypotConstants {
    /// `2^60` (`0x1.0p60`) — normalizes subnormals for `cbrt`.
    @inlinable @inline(__always) static var cbrtSubnormalScaleUp: Double { 0x1.0p60 }
    /// `2^-20` (`0x1.0p-20 = (2^60)^(-1/3)`) — undoes subnormal scaling after `cbrtFast`.
    @inlinable @inline(__always) static var cbrtSubnormalScaleDown: Double { 0x1.0p-20 }
    /// `ceil(1 / 3)` (`0x1.5555555555556p-2`) for exact floor-division of `binary64` exponents by `3`.
    @inlinable @inline(__always) static var cbrtRecipThree: Double { 0x1.5555555555556p-2 }
    /// Cube-root exponent divisor (`3.0`).
    @inlinable @inline(__always) static var cbrtDivisor: Double { 3.0 }
    /// Remainder scale `2^2 = 4.0` when `(biasedExp mod 3) == 2`.
    @inlinable @inline(__always) static var cbrtRem2Scale: Double { 4.0 }
    /// Biased exponent offset (`682 = 1023 - 341`) reconstructing `2^(q - 341)` in `binary64`.
    @inlinable @inline(__always) static var cbrtBiasOffset: UInt64 { 682 }
    /// Lower safe `hypot` magnitude threshold (`0x23D0_0000_0000_0000`, `2^-450`).
    @inlinable @inline(__always) package static var hypotMinSafe: SIMDThreshold {
        SIMDThreshold(bitPattern: 0x23D0_0000_0000_0000)
    }
    /// Upper safe `hypot` magnitude threshold (`0x5F30_0000_0000_0000`, `2^500`).
    @inlinable @inline(__always) package static var hypotMaxSafe: SIMDThreshold {
        SIMDThreshold(bitPattern: 0x5F30_0000_0000_0000)
    }
    /// Safe `hypot` bit-pattern span (`hypotMaxSafe.bits - hypotMinSafe.bits`).
    @inlinable @inline(__always) static var hypotSafeSpanBits: UInt64 {
        hypotMaxSafe.bits &- hypotMinSafe.bits
    }
    /// `2^-600` (`0x1.0p-600`) — scales down huge `hypot` inputs to prevent `x^2 + y^2` overflow.
    @inlinable @inline(__always) static var hypotScaleDown: Double { 0x1.0p-600 }
    /// `2^600` (`0x1.0p600`) — scales up tiny `hypot` inputs to prevent subnormal underflow.
    @inlinable @inline(__always) static var hypotScaleUp: Double { 0x1.0p600 }
}

extension SIMDMath {
    // MARK: - Public API: cbrt, rsqrt, hypot

    /// Evaluates IEEE-754 `cbrt(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func cbrt(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let absBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: IEEE754.absMask)
        let absMinus1 = absBits &- SIMD2<UInt64>(repeating: 1)
        let isSubnormal = absMinus1 .< SIMD2<UInt64>(repeating: IEEE754.mantissaMask)

        let scaled = x.replacing(
            with: x * SIMD2<Double>(repeating: RootHypotConstants.cbrtSubnormalScaleUp),
            where: isSubnormal
        )
        let scaledBits = unsafeBitCast(scaled, to: SIMD2<UInt64>.self)
        var out = cbrtFast(bits: scaledBits, absBits: scaledBits & SIMD2<UInt64>(repeating: IEEE754.absMask))
        out = out.replacing(
            with: out * SIMD2<Double>(repeating: RootHypotConstants.cbrtSubnormalScaleDown),
            where: isSubnormal
        )
        let isSpecial = absMinus1 .>= SIMD2<UInt64>(repeating: IEEE754.maxFiniteBits)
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

    /// Evaluates IEEE-754 `rsqrt(x) = 1 / sqrt(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func rsqrt(_ x: SIMD2<Double>) -> SIMD2<Double> {
        SIMD2<Double>(repeating: 1.0) / x.squareRoot()
    }

    /// Evaluates IEEE-754 `rsqrt(x) = 1 / sqrt(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func rsqrt(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: rsqrt(x.lowHalf), highHalf: rsqrt(x.highHalf))
    }

    /// Evaluates IEEE-754 `rsqrt(x) = 1 / sqrt(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func rsqrt(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: rsqrt(x.lowHalf), highHalf: rsqrt(x.highHalf))
    }

    /// Evaluates overflow/underflow-safe IEEE-754 `hypot(x, y)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func hypot(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let axBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let ayBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let swap = ayBits .> axBits
        let maxBits = axBits.replacing(with: ayBits, where: swap)
        if _slowPath(
            any(
                (maxBits &- RootHypotConstants.hypotMinSafe.bitsSplat)
                    .>= SIMD2<UInt64>(repeating: RootHypotConstants.hypotSafeSpanBits)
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
        let signBit = bits & SIMD2<UInt64>(repeating: IEEE754.signMask)
        let expF =
            unsafeBitCast(
                (absBits &>> UInt64(IEEE754.mantissaBits)) | SIMD2<UInt64>(repeating: IEEE754.twoPow52Bits),
                to: SIMD2<Double>.self
            ) - SIMD2<Double>(repeating: IEEE754.twoPow52)
        let qF = (expF * SIMD2<Double>(repeating: RootHypotConstants.cbrtRecipThree)).rounded(.down)
        let remF = expF.addingProduct(-qF, SIMD2<Double>(repeating: RootHypotConstants.cbrtDivisor))

        let mBits = (absBits & IEEE754.mantissaMask) | IEEE754.oneBits
        let m = unsafeBitCast(mBits, to: SIMD2<Double>.self)
        let m2 = m * m
        let m4 = m2 * m2

        let p01 = SIMD2<Double>(repeating: CbrtPoly.c0)
            .addingProduct(m, SIMD2<Double>(repeating: CbrtPoly.c1))
        let p23 = SIMD2<Double>(repeating: CbrtPoly.c2)
            .addingProduct(m, SIMD2<Double>(repeating: CbrtPoly.c3))
        let p46 = SIMD2<Double>(repeating: CbrtPoly.c4)
            .addingProduct(m, SIMD2<Double>(repeating: CbrtPoly.c5))
            .addingProduct(m2, SIMD2<Double>(repeating: CbrtPoly.c6))
        let poly = p01.addingProduct(m2, p23).addingProduct(m4, p46)

        let isRem1 = remF .== SIMD2<Double>(repeating: 1.0)
        let isRem2 = remF .== SIMD2<Double>(repeating: 2.0)
        let uScale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: 2.0), where: isRem1)
            .replacing(with: SIMD2<Double>(repeating: RootHypotConstants.cbrtRem2Scale), where: isRem2)
        let yScale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: MathConstants.cbrt2), where: isRem1)
            .replacing(with: SIMD2<Double>(repeating: MathConstants.cbrt4), where: isRem2)

        let u = m * uScale
        let y = poly * yScale
        let (y2, y2Err) = twoProd(y, y)
        let y3 = y * y2
        let residual = u.addingProduct(-y, y2).addingProduct(-y, y2Err)
        let refined = y.addingProduct(y, residual / u.addingProduct(SIMD2<Double>(repeating: 2.0), y3))

        let qBits = unsafeBitCast(
            qF + SIMD2<Double>(repeating: IEEE754.magicRound), to: SIMD2<UInt64>.self
        )
        let pow2 = unsafeBitCast(
            (qBits &+ SIMD2<UInt64>(repeating: RootHypotConstants.cbrtBiasOffset)) &<< UInt64(IEEE754.mantissaBits),
            to: SIMD2<Double>.self
        )
        let mag = refined * pow2
        return unsafeBitCast(unsafeBitCast(mag, to: SIMD2<UInt64>.self) | signBit, to: SIMD2<Double>.self)
    }

    // MARK: - Cold Path (hypot Subnormals, Overflow, Inf, NaN)

    @usableFromInline
    @inline(never)
    static func hypotCold(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> {
        let axBits = unsafeBitCast(x, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let ayBits = unsafeBitCast(y, to: SIMD2<UInt64>.self) & IEEE754.absMask
        let swap = ayBits .> axBits
        let maxBits = axBits.replacing(with: ayBits, where: swap)
        let minBits = ayBits.replacing(with: axBits, where: swap)
        let hi = unsafeBitCast(maxBits, to: SIMD2<Double>.self)
        let lo = unsafeBitCast(minBits, to: SIMD2<Double>.self)

        let isLarge = maxBits .>= RootHypotConstants.hypotMaxSafe.bitsSplat
        let isSmall = maxBits .< RootHypotConstants.hypotMinSafe.bitsSplat
        let scale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: RootHypotConstants.hypotScaleDown), where: isLarge)
            .replacing(with: SIMD2<Double>(repeating: RootHypotConstants.hypotScaleUp), where: isSmall)
        let invScale = SIMD2<Double>(repeating: 1.0)
            .replacing(with: SIMD2<Double>(repeating: RootHypotConstants.hypotScaleUp), where: isLarge)
            .replacing(with: SIMD2<Double>(repeating: RootHypotConstants.hypotScaleDown), where: isSmall)

        let hs = hi * scale
        let ls = lo * scale
        var out = (hs * hs).addingProduct(ls, ls).squareRoot() * invScale
        let infBits = SIMD2<UInt64>(repeating: IEEE754.infBits)
        if _slowPath(any(maxBits .>= infBits)) {
            let qNaNBit = SIMD2<UInt64>(repeating: IEEE754.qNaNBit)
            let isSNaN =
                ((axBits .> infBits) .& ((axBits & qNaNBit) .== .zero))
                .| ((ayBits .> infBits) .& ((ayBits & qNaNBit) .== .zero))
            let isInf = (axBits .== infBits) .| (ayBits .== infBits)
            let isNaN = (axBits .> infBits) .| (ayBits .> infBits)
            out = out.replacing(with: x + y, where: isNaN)
            out = out.replacing(with: SIMD2<Double>(repeating: .infinity), where: isInf .& .!isSNaN)
        }
        return out
    }
}
