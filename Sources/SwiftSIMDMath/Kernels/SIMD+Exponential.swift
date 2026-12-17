// MARK: - SIMD Exponential Math: exp, exp2, exp10, expm1 (<= 1-2 ULP, Pure Swift IEEE-754)

/// Degree-11 Minimax (Remez) polynomial coefficients for `exp(r)` on `r in [-ln(2)/2, ln(2)/2]`.
///
/// Used by `expPoly` when no table lookup is performed (wider reduction interval `|r| <= 0.3466`),
/// spreading approximation error evenly across the interval to achieve `<= 1 ULP` in degree 11:
///
///     exp(r) = 1 + r + r^2 * (c2 + c3*r + c4*r^2 + ... + c11*r^9)
@usableFromInline
enum ExpPoly {
    /// `1 / 2!` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { 0.5 }
    /// `r^3` minimax coefficient (`~1 / 3!`).
    @inlinable @inline(__always) static var c3: Double { 1.66666666666619584e-01 }
    /// `r^4` minimax coefficient (`~1 / 4!`).
    @inlinable @inline(__always) static var c4: Double { 4.16666666666199725e-02 }
    /// `r^5` minimax coefficient (`~1 / 5!`).
    @inlinable @inline(__always) static var c5: Double { 8.33333333652807630e-03 }
    /// `r^6` minimax coefficient (`~1 / 6!`).
    @inlinable @inline(__always) static var c6: Double { 1.38888889205114434e-03 }
    /// `r^7` minimax coefficient (`~1 / 7!`).
    @inlinable @inline(__always) static var c7: Double { 1.98412626727496882e-04 }
    /// `r^8` minimax coefficient (`~1 / 8!`).
    @inlinable @inline(__always) static var c8: Double { 2.48015163475950065e-05 }
    /// `r^9` minimax coefficient (`~1 / 9!`).
    @inlinable @inline(__always) static var c9: Double { 2.75638576672777052e-06 }
    /// `r^10` minimax coefficient (`~1 / 10!`).
    @inlinable @inline(__always) static var c10: Double { 2.76222258049990938e-07 }
    /// `r^11` minimax coefficient (`~1 / 11!`).
    @inlinable @inline(__always) static var c11: Double { 2.29762871188039997e-08 }
}

/// Degree-5 Taylor coefficients for `exp(r) - 1` on `|r| <= ln(2) / 256` (`~0.00271`).
///
/// Used by `exp`, `expFast`, `expm1Fast`, `exp10`, and `expm1` after 128-entry table reduction.
/// Because `|r| <= 0.00271`, the dropped `r^6 / 6!` term is `< 2^-59` (`< 0.01 ULP`):
///
///     exp(r) - 1 = r + r^2 * (c2 + c3*r + c4*r^2 + c5*r^3)
@usableFromInline
enum ExpTailPoly {
    /// `1 / 2!` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { 0.5 }
    /// `1 / 3!` (`r^3` term).
    @inlinable @inline(__always) static var c3: Double { 0x1.5555555555555p-3 }
    /// `1 / 4!` (`r^4` term).
    @inlinable @inline(__always) static var c4: Double { 0x1.5555555555555p-5 }
    /// `1 / 5!` (`r^5` term).
    @inlinable @inline(__always) static var c5: Double { 0x1.1111111111111p-7 }
}

/// Degree-5 Taylor coefficients `(ln 2)^k / k!` for `(2^r - 1) / r` on `|r| <= 1 / 256`.
///
/// Shared by `exp2`, `pow` (`exp2TableFast` / `exp2SplitScale`), and `tgamma` after 128-entry
/// table reduction so `2^r - 1` preserves full precision before FMA recombination:
///
///     2^r - 1 = r * (c1 + c2*r + c3*r^2 + c4*r^3 + c5*r^4)
@usableFromInline
enum Exp2TailPoly {
    /// `ln(2)` (`r^1` term).
    @inlinable @inline(__always) static var c1: Double { 0x1.62e42fefa39efp-1 }
    /// `(ln 2)^2 / 2!` (`r^2` term).
    @inlinable @inline(__always) static var c2: Double { 0x1.ebfbdff82c58fp-3 }
    /// `(ln 2)^3 / 3!` (`r^3` term).
    @inlinable @inline(__always) static var c3: Double { 0x1.c6b08d704a0c0p-5 }
    /// `(ln 2)^4 / 4!` (`r^4` term).
    @inlinable @inline(__always) static var c4: Double { 0x1.3b2ab6fba4e77p-7 }
    /// `(ln 2)^5 / 5!` (`r^5` term).
    @inlinable @inline(__always) static var c5: Double { 0x1.5d87fe78a6731p-10 }
}

/// Table-indexing, split-exponent scaling, and domain-clamping constants for `exp`, `exp2`, `exp10`, and `expm1`.
///
/// All four functions reduce `x` onto a 128-entry `2^(j/128)` lookup table (`j = n & 127`) and
/// split the integer exponent `k = n >> 7` into `k1 + k2` (`scale1 * scale2`) so `2^k` never
/// overflows/underflows intermediate `Double` bit-packing across subnormals and `DBL_MAX`:
///
///     exp(x)   = 2^(n / 128) * exp(r),      |r| <= ln(2) / 256
///     exp2(x)  = 2^(n / 128) * 2^r,         |r| <= 1 / 256
///     exp10(x) = 2^(n / 128) * exp(r*ln10), |r| <= log10(2) / 256
@usableFromInline
enum ExpConstants {
    /// 7-bit table index mask (`127`) for the 128-entry `2^(j/128)` LUT.
    @inlinable @inline(__always) static var tableIndexMask: UInt64 { 127 }
    /// `128 / ln(2)` (`0x1.71547652b82fep+7`) range-reduction multiplier for 128-entry `exp`.
    @inlinable @inline(__always) static var invLn2Times128: Double { 0x1.71547652b82fep+7 }
    /// `ln(2) / 128` high 53 bits (`0x1.62e42fefa39efp-8`).
    @inlinable @inline(__always) static var ln2Over128Hi: Double { 0x1.62e42fefa39efp-8 }
    /// `ln(2) / 128` low 53 bits (`0x1.abc9e3b39803fp-63`).
    @inlinable @inline(__always) static var ln2Over128Lo: Double { 0x1.abc9e3b39803fp-63 }
    /// Exponent bit shift (`45 = 52 - 7`) aligning `k = n >> 7` into the `binary64` exponent field.
    @inlinable @inline(__always) static var expShift: UInt64 { 45 }
    /// Shift (`8`) extracting the upper split exponent `k1` from `nInt` (`k1Shift = (nInt >> 8) << 52`).
    @inlinable @inline(__always) static var splitHalfShift: Int64 { 8 }
    /// Underflow clamp (`-746.0 < ln(2^-1075)`) ensuring `exp(safeX)` flushes cleanly to `+0.0`.
    @inlinable @inline(__always) static var expMinClamp: Double { -746.0 }
    /// Overflow clamp (`710.0 > ln(DBL_MAX)`) ensuring `exp(safeX)` saturates cleanly to `+Infinity`.
    @inlinable @inline(__always) static var expMaxClamp: Double { 710.0 }
    /// Underflow clamp (`-1075.0`) for `exp2(x)` below smallest subnormal `2^-1074`.
    @inlinable @inline(__always) static var exp2MinClamp: Double { -1075.0 }
    /// Overflow clamp (`1024.0`) for `exp2(x)` at `2^1024 = +Infinity`.
    @inlinable @inline(__always) static var exp2MaxClamp: Double { 1024.0 }
    /// Magic rounding constant `1.5 * 2^45` (`0x1.8p+45`) rounding `x` to multiples of `1/128`.
    @inlinable @inline(__always) static var exp2MagicShift: Double { 0x1.8p+45 }
    /// Raw bit pattern of `1.5 * 2^45` (`0x42C8_0000_0000_0000`) subtracted to extract `nInt`.
    @inlinable @inline(__always) static var exp2MagicShiftBits: Int64 { 0x42C8_0000_0000_0000 }
    /// Underflow clamp (`-324.0 < log10(2^-1074)`) for `exp10(x)`.
    @inlinable @inline(__always) static var exp10MinClamp: Double { -324.0 }
    /// Overflow clamp (`309.0 > log10(DBL_MAX)`) for `exp10(x)`.
    @inlinable @inline(__always) static var exp10MaxClamp: Double { 309.0 }
    /// `128 / log10(2)` (`0x1.a934f0979a371p+8`) range-reduction multiplier for `exp10`.
    @inlinable @inline(__always) static var invLog10Of2Times128: Double { 0x1.a934f0979a371p+8 }
    /// `log10(2) / 128` high 53 bits (`0x1.34413509f79ffp-9`).
    @inlinable @inline(__always) static var log10Of2Over128Hi: Double { 0x1.34413509f79ffp-9 }
    /// `log10(2) / 128` low tail (`-0x1.9dc1da994fd21p-66`).
    @inlinable @inline(__always) static var log10Of2Over128Lo: Double { -0x1.9dc1da994fd21p-66 }
    /// Underflow clamp (`-40.0 < ln(2^-55)`) where `expm1(x)` saturates to `-1.0`.
    @inlinable @inline(__always) static var expm1MinClamp: Double { -40.0 }
}

extension SIMDMath {
    // MARK: - Public Exponential API

    /// Evaluates IEEE-754 `exp(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let safeX = Self.min(
            Self.max(x, SIMD2<Double>(repeating: ExpConstants.expMinClamp)),
            SIMD2<Double>(repeating: ExpConstants.expMaxClamp)
        )
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let z = magic.addingProduct(safeX, SIMD2<Double>(repeating: ExpConstants.invLn2Times128))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            safeX
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Hi))
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Lo))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: ExpTailPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpTailPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c5))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & ExpConstants.tableIndexMask
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: IEEE754.magicRoundBits)
        let k1Shift = unsafeBitCast(
            (nInt &>> ExpConstants.splitHalfShift) &<< Int64(IEEE754.mantissaBits),
            to: SIMD2<UInt64>.self
        )
        let scale1 = unsafeBitCast(SIMD2<UInt64>(repeating: IEEE754.oneBits) &+ k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< ExpConstants.expShift) &- k1Shift, to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        let result = scale1 * scale2.addingProduct(scale2, poly + tail)
        return result.replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `exp(x)` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: exp(x.lowHalf), highHalf: exp(x.highHalf))
    }

    /// Evaluates IEEE-754 `exp(x)` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: exp(x.lowHalf), highHalf: exp(x.highHalf))
    }

    // MARK: - Core Degree-11 Minimax Polynomial & Fast Kernels

    @inlinable
    @inline(__always)
    static func expPoly(_ r: SIMD2<Double>) -> SIMD2<Double> {
        let r2 = r * r
        let r4 = r2 * r2
        let p01 = SIMD2<Double>(repeating: ExpPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: ExpPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: ExpPoly.c5))
        let p45 = SIMD2<Double>(repeating: ExpPoly.c6)
            .addingProduct(r, SIMD2<Double>(repeating: ExpPoly.c7))
        let p67 = SIMD2<Double>(repeating: ExpPoly.c8)
            .addingProduct(r, SIMD2<Double>(repeating: ExpPoly.c9))
        let p89 = SIMD2<Double>(repeating: ExpPoly.c10)
            .addingProduct(r, SIMD2<Double>(repeating: ExpPoly.c11))
        let q0 = p01.addingProduct(r2, p23)
        let q1 = p45.addingProduct(r2, p67).addingProduct(r4, p89)
        return (SIMD2<Double>(repeating: 1.0) + r).addingProduct(r2, q0.addingProduct(r4, q1))
    }

    @inlinable
    @inline(__always)
    static func expFast(_ x: SIMD2<Double>, table: UnsafePointer<ExpTableEntry>) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let z = magic.addingProduct(x, SIMD2<Double>(repeating: ExpConstants.invLn2Times128))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            x
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Hi))
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Lo))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: ExpTailPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpTailPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c5))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & ExpConstants.tableIndexMask
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale = unsafeBitCast(sbits &+ (u &<< ExpConstants.expShift), to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        return scale.addingProduct(scale, poly + tail)
    }

    @inlinable
    @inline(__always)
    static func expm1Fast(_ x: SIMD2<Double>, table: UnsafePointer<ExpTableEntry>) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let z = magic.addingProduct(x, SIMD2<Double>(repeating: ExpConstants.invLn2Times128))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            x
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Hi))
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Lo))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: ExpTailPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpTailPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c5))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & ExpConstants.tableIndexMask
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale = unsafeBitCast(sbits &+ (u &<< ExpConstants.expShift), to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        return (scale - SIMD2<Double>(repeating: 1.0)).addingProduct(scale, poly + tail)
    }

    // MARK: - Public API: exp2, exp10, expm1

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let safeX = Self.min(
            Self.max(x, SIMD2<Double>(repeating: ExpConstants.exp2MinClamp)),
            SIMD2<Double>(repeating: ExpConstants.exp2MaxClamp)
        )
        let shift = SIMD2<Double>(repeating: ExpConstants.exp2MagicShift)
        let z = safeX + shift
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - shift
        let r = safeX - n
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: Exp2TailPoly.c1)
            .addingProduct(r, SIMD2<Double>(repeating: Exp2TailPoly.c2))
        let p23 = SIMD2<Double>(repeating: Exp2TailPoly.c3)
            .addingProduct(r, SIMD2<Double>(repeating: Exp2TailPoly.c4))
            .addingProduct(r2, SIMD2<Double>(repeating: Exp2TailPoly.c5))
        let poly = r * p01.addingProduct(r2, p23)

        let j = u & ExpConstants.tableIndexMask
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt =
            unsafeBitCast(u, to: SIMD2<Int64>.self)
            &- SIMD2<Int64>(repeating: ExpConstants.exp2MagicShiftBits)
        let k1Shift = unsafeBitCast(
            (nInt &>> ExpConstants.splitHalfShift) &<< Int64(IEEE754.mantissaBits),
            to: SIMD2<UInt64>.self
        )
        let scale1 = unsafeBitCast(SIMD2<UInt64>(repeating: IEEE754.oneBits) &+ k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< ExpConstants.expShift) &- k1Shift, to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        let result = scale1 * scale2.addingProduct(scale2, poly + tail)
        return result.replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: exp2(x.lowHalf), highHalf: exp2(x.highHalf))
    }

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: exp2(x.lowHalf), highHalf: exp2(x.highHalf))
    }

    /// Evaluates IEEE-754 `exp10(x) = 10^x` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp10(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let safeX = Self.min(
            Self.max(x, SIMD2<Double>(repeating: ExpConstants.exp10MinClamp)),
            SIMD2<Double>(repeating: ExpConstants.exp10MaxClamp)
        )
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let z = magic.addingProduct(safeX, SIMD2<Double>(repeating: ExpConstants.invLog10Of2Times128))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            safeX
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.log10Of2Over128Hi))
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.log10Of2Over128Lo))
        let y = r * SIMD2<Double>(repeating: MathConstants.ln10)
        let y2 = y * y
        let p01 = SIMD2<Double>(repeating: ExpTailPoly.c2)
            .addingProduct(y, SIMD2<Double>(repeating: ExpTailPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpTailPoly.c4)
            .addingProduct(y, SIMD2<Double>(repeating: ExpTailPoly.c5))
        let poly = y.addingProduct(y2, p01.addingProduct(y2, p23))

        let j = u & ExpConstants.tableIndexMask
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: IEEE754.magicRoundBits)
        let k1Shift = unsafeBitCast(
            (nInt &>> ExpConstants.splitHalfShift) &<< Int64(IEEE754.mantissaBits),
            to: SIMD2<UInt64>.self
        )
        let scale1 = unsafeBitCast(SIMD2<UInt64>(repeating: IEEE754.oneBits) &+ k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< ExpConstants.expShift) &- k1Shift, to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        let result = scale1 * scale2.addingProduct(scale2, poly + tail)
        return result.replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `exp10(x) = 10^x` on `SIMD4<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp10(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: exp10(x.lowHalf), highHalf: exp10(x.highHalf))
    }

    /// Evaluates IEEE-754 `exp10(x) = 10^x` on `SIMD8<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp10(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: exp10(x.lowHalf), highHalf: exp10(x.highHalf))
    }

    /// Evaluates IEEE-754 `expm1(x) = e^x - 1` on `SIMD2<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func expm1(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let safeX = Self.min(
            Self.max(x, SIMD2<Double>(repeating: ExpConstants.expm1MinClamp)),
            SIMD2<Double>(repeating: ExpConstants.expMaxClamp)
        )
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let z = magic.addingProduct(safeX, SIMD2<Double>(repeating: ExpConstants.invLn2Times128))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            safeX
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Hi))
            .addingProduct(-n, SIMD2<Double>(repeating: ExpConstants.ln2Over128Lo))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: ExpTailPoly.c2)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c3))
        let p23 = SIMD2<Double>(repeating: ExpTailPoly.c4)
            .addingProduct(r, SIMD2<Double>(repeating: ExpTailPoly.c5))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & ExpConstants.tableIndexMask
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: IEEE754.magicRoundBits)
        let k1Shift = unsafeBitCast(
            (nInt &>> ExpConstants.splitHalfShift) &<< Int64(IEEE754.mantissaBits),
            to: SIMD2<UInt64>.self
        )
        let bias = SIMD2<UInt64>(repeating: IEEE754.oneBits)
        let scale1 = unsafeBitCast(bias &+ k1Shift, to: SIMD2<Double>.self)
        let invScale1 = unsafeBitCast(bias &- k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< ExpConstants.expShift) &- k1Shift, to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        let raw = scale1 * (scale2 - invScale1).addingProduct(scale2, poly + tail)
        let zeroFixed = raw.replacing(with: x, where: x .== .zero)
        return zeroFixed.replacing(with: x + x, where: x .!= x)
    }

    /// Evaluates IEEE-754 `expm1(x) = e^x - 1` on `SIMD4<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func expm1(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(lowHalf: expm1(x.lowHalf), highHalf: expm1(x.highHalf))
    }

    /// Evaluates IEEE-754 `expm1(x) = e^x - 1` on `SIMD8<Double>` (`<= 2 ULP`).
    @inlinable
    @inline(__always)
    public static func expm1(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(lowHalf: expm1(x.lowHalf), highHalf: expm1(x.highHalf))
    }

    // MARK: - Split-Exponent Scaling Helper

    @inlinable
    @inline(__always)
    static func splitScalePow2(_ value: SIMD2<Double>, k: SIMD2<Double>) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: IEEE754.magicRound)
        let kInt = unsafeBitCast(k + magic, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: IEEE754.magicRoundBits)
        let k1 = kInt &>> 1
        let k2 = kInt &- k1
        let bias = SIMD2<Int64>(repeating: Int64(IEEE754.exponentBias))
        let scale1 = unsafeBitCast((k1 &+ bias) &<< Int64(IEEE754.mantissaBits), to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((k2 &+ bias) &<< Int64(IEEE754.mantissaBits), to: SIMD2<Double>.self)
        return (value * scale1) * scale2
    }
}
