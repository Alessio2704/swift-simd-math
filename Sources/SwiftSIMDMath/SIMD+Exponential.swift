// MARK: - SIMD Exponential Math: exp, exp2, exp10, expm1 (<= 1-2 ULP, Pure Swift IEEE-754)

extension SIMDMath {
    // MARK: - Public Exponential API

    /// Evaluates IEEE-754 `exp(x)` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let safeX = Self.min(Self.max(x, SIMD2<Double>(repeating: -746.0)), SIMD2<Double>(repeating: 710.0))
        let magic = SIMD2<Double>(repeating: 0x1.8p+52)
        let z = magic.addingProduct(safeX, SIMD2<Double>(repeating: 0x1.71547652b82fep+7))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            safeX
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.62e42fefa39efp-8))
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-63))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: 0.5).addingProduct(r, SIMD2<Double>(repeating: 0x1.5555555555555p-3))
        let p23 = SIMD2<Double>(repeating: 0x1.5555555555555p-5)
            .addingProduct(r, SIMD2<Double>(repeating: 0x1.1111111111111p-7))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & 127
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: 0x4338_0000_0000_0000)
        let k1Shift = unsafeBitCast((nInt &>> 8) &<< 52, to: SIMD2<UInt64>.self)
        let scale1 = unsafeBitCast(SIMD2<UInt64>(repeating: 0x3FF0_0000_0000_0000) &+ k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< 45) &- k1Shift, to: SIMD2<Double>.self)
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
        let p01 = SIMD2<Double>(repeating: 0.5)
            .addingProduct(r, SIMD2<Double>(repeating: 1.66666666666619584e-01))
        let p23 = SIMD2<Double>(repeating: 4.16666666666199725e-02)
            .addingProduct(r, SIMD2<Double>(repeating: 8.33333333652807630e-03))
        let p45 = SIMD2<Double>(repeating: 1.38888889205114434e-03)
            .addingProduct(r, SIMD2<Double>(repeating: 1.98412626727496882e-04))
        let p67 = SIMD2<Double>(repeating: 2.48015163475950065e-05)
            .addingProduct(r, SIMD2<Double>(repeating: 2.75638576672777052e-06))
        let p89 = SIMD2<Double>(repeating: 2.76222258049990938e-07)
            .addingProduct(r, SIMD2<Double>(repeating: 2.29762871188039997e-08))
        let q0 = p01.addingProduct(r2, p23)
        let q1 = p45.addingProduct(r2, p67).addingProduct(r4, p89)
        return (SIMD2<Double>(repeating: 1.0) + r).addingProduct(r2, q0.addingProduct(r4, q1))
    }

    @inlinable
    @inline(__always)
    static func expFast(_ x: SIMD2<Double>, table: UnsafePointer<ExpTableEntry>) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: 0x1.8p+52)
        let z = magic.addingProduct(x, SIMD2<Double>(repeating: 0x1.71547652b82fep+7))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            x
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.62e42fefa39efp-8))
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-63))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: 0.5).addingProduct(r, SIMD2<Double>(repeating: 0x1.5555555555555p-3))
        let p23 = SIMD2<Double>(repeating: 0x1.5555555555555p-5)
            .addingProduct(r, SIMD2<Double>(repeating: 0x1.1111111111111p-7))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & 127
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale = unsafeBitCast(sbits &+ (u &<< 45), to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        return scale.addingProduct(scale, poly + tail)
    }

    @inlinable
    @inline(__always)
    static func expm1Fast(_ x: SIMD2<Double>, table: UnsafePointer<ExpTableEntry>) -> SIMD2<Double> {
        let magic = SIMD2<Double>(repeating: 0x1.8p+52)
        let z = magic.addingProduct(x, SIMD2<Double>(repeating: 0x1.71547652b82fep+7))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            x
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.62e42fefa39efp-8))
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-63))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: 0.5).addingProduct(r, SIMD2<Double>(repeating: 0x1.5555555555555p-3))
        let p23 = SIMD2<Double>(repeating: 0x1.5555555555555p-5)
            .addingProduct(r, SIMD2<Double>(repeating: 0x1.1111111111111p-7))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & 127
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale = unsafeBitCast(sbits &+ (u &<< 45), to: SIMD2<Double>.self)
        let tail = SIMD2(e0.tail, e1.tail)
        return (scale - SIMD2<Double>(repeating: 1.0)).addingProduct(scale, poly + tail)
    }

    // MARK: - Public API: exp2, exp10, expm1

    /// Evaluates IEEE-754 `exp2(x) = 2^x` on `SIMD2<Double>` (`<= 1 ULP`).
    @inlinable
    @inline(__always)
    public static func exp2(_ x: SIMD2<Double>) -> SIMD2<Double> {
        let table = Self.expTablePointer.pointer
        let safeX = Self.min(Self.max(x, SIMD2<Double>(repeating: -1075.0)), SIMD2<Double>(repeating: 1024.0))
        let shift = SIMD2<Double>(repeating: 0x1.8p+45)
        let z = safeX + shift
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - shift
        let r = safeX - n
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: 0x1.62e42fefa39efp-1)
            .addingProduct(r, SIMD2<Double>(repeating: 0x1.ebfbdff82c58fp-3))
        let p23 = SIMD2<Double>(repeating: 0x1.c6b08d704a0c0p-5)
            .addingProduct(r, SIMD2<Double>(repeating: 0x1.3b2ab6fba4e77p-7))
            .addingProduct(r2, SIMD2<Double>(repeating: 0x1.5d87fe78a6731p-10))
        let poly = r * p01.addingProduct(r2, p23)

        let j = u & 127
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: 0x42C8_0000_0000_0000)
        let k1Shift = unsafeBitCast((nInt &>> 8) &<< 52, to: SIMD2<UInt64>.self)
        let scale1 = unsafeBitCast(SIMD2<UInt64>(repeating: 0x3FF0_0000_0000_0000) &+ k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< 45) &- k1Shift, to: SIMD2<Double>.self)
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
        let safeX = Self.min(Self.max(x, SIMD2<Double>(repeating: -324.0)), SIMD2<Double>(repeating: 309.0))
        let magic = SIMD2<Double>(repeating: 0x1.8p+52)
        let z = magic.addingProduct(safeX, SIMD2<Double>(repeating: 0x1.a934f0979a371p+8))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            safeX
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.34413509f79ffp-9))
            .addingProduct(-n, SIMD2<Double>(repeating: -0x1.9dc1da994fd21p-66))
        let y = r * SIMD2<Double>(repeating: 0x1.26bb1bbb55516p+1)
        let y2 = y * y
        let p01 = SIMD2<Double>(repeating: 0.5).addingProduct(y, SIMD2<Double>(repeating: 0x1.5555555555555p-3))
        let p23 = SIMD2<Double>(repeating: 0x1.5555555555555p-5)
            .addingProduct(y, SIMD2<Double>(repeating: 0x1.1111111111111p-7))
        let poly = y.addingProduct(y2, p01.addingProduct(y2, p23))

        let j = u & 127
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: 0x4338_0000_0000_0000)
        let k1Shift = unsafeBitCast((nInt &>> 8) &<< 52, to: SIMD2<UInt64>.self)
        let scale1 = unsafeBitCast(SIMD2<UInt64>(repeating: 0x3FF0_0000_0000_0000) &+ k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< 45) &- k1Shift, to: SIMD2<Double>.self)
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
        let safeX = Self.min(Self.max(x, SIMD2<Double>(repeating: -40.0)), SIMD2<Double>(repeating: 710.0))
        let magic = SIMD2<Double>(repeating: 0x1.8p+52)
        let z = magic.addingProduct(safeX, SIMD2<Double>(repeating: 0x1.71547652b82fep+7))
        let u = unsafeBitCast(z, to: SIMD2<UInt64>.self)
        let n = z - magic
        let r =
            safeX
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.62e42fefa39efp-8))
            .addingProduct(-n, SIMD2<Double>(repeating: 0x1.abc9e3b39803fp-63))
        let r2 = r * r
        let p01 = SIMD2<Double>(repeating: 0.5).addingProduct(r, SIMD2<Double>(repeating: 0x1.5555555555555p-3))
        let p23 = SIMD2<Double>(repeating: 0x1.5555555555555p-5)
            .addingProduct(r, SIMD2<Double>(repeating: 0x1.1111111111111p-7))
        let poly = r.addingProduct(r2, p01.addingProduct(r2, p23))

        let j = u & 127
        let e0 = table[Int(truncatingIfNeeded: j[0])]
        let e1 = table[Int(truncatingIfNeeded: j[1])]
        let nInt = unsafeBitCast(u, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: 0x4338_0000_0000_0000)
        let k1Shift = unsafeBitCast((nInt &>> 8) &<< 52, to: SIMD2<UInt64>.self)
        let bias = SIMD2<UInt64>(repeating: 0x3FF0_0000_0000_0000)
        let scale1 = unsafeBitCast(bias &+ k1Shift, to: SIMD2<Double>.self)
        let invScale1 = unsafeBitCast(bias &- k1Shift, to: SIMD2<Double>.self)
        let sbits = unsafeBitCast(SIMD2(e0.sbits, e1.sbits), to: SIMD2<UInt64>.self)
        let scale2 = unsafeBitCast(sbits &+ (u &<< 45) &- k1Shift, to: SIMD2<Double>.self)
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
        let magic = SIMD2<Double>(repeating: 6_755_399_441_055_744.0)
        let kInt = unsafeBitCast(k + magic, to: SIMD2<Int64>.self) &- SIMD2<Int64>(repeating: 0x4338_0000_0000_0000)
        let k1 = kInt &>> 1
        let k2 = kInt &- k1
        let bias = SIMD2<Int64>(repeating: 1023)
        let scale1 = unsafeBitCast((k1 &+ bias) &<< 52, to: SIMD2<Double>.self)
        let scale2 = unsafeBitCast((k2 &+ bias) &<< 52, to: SIMD2<Double>.self)
        return (value * scale1) * scale2
    }
}
