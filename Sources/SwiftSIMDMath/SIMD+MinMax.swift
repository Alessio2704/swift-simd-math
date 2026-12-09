// MARK: - LLVM Vector Math Intrinsics (Direct Hardware Instructions)

// Stable upstream LLVM LangRef intrinsics lowering to 1-cycle ARM64 fminnm.2d / fmaxnm.2d
// (guarded by `#if !arch(arm64)` in SIMD.swift).
@usableFromInline
@_silgen_name("llvm.minnum.v2f64")
func llvmMinnumV2F64(_: SIMD2<Double>, _: SIMD2<Double>) -> SIMD2<Double>

@usableFromInline
@_silgen_name("llvm.maxnum.v2f64")
func llvmMaxnumV2F64(_: SIMD2<Double>, _: SIMD2<Double>) -> SIMD2<Double>

// MARK: - LLVM Vector Math Intrinsics (NaN-Propagating Hardware Instructions)

// Stable upstream LLVM LangRef intrinsics lowering to 1-cycle ARM64 fmin.2d / fmax.2d
// (guarded by `#if !arch(arm64)` in SIMD.swift).
@usableFromInline
@_silgen_name("llvm.minimum.v2f64")
func llvmMinimumV2F64(_: SIMD2<Double>, _: SIMD2<Double>) -> SIMD2<Double>

@usableFromInline
@_silgen_name("llvm.maximum.v2f64")
func llvmMaximumV2F64(_: SIMD2<Double>, _: SIMD2<Double>) -> SIMD2<Double>

// MARK: - IEEE-754-2019 NaN-Propagating Min / Max / Clamp (0 ULP, Pure Hardware Instructions)

extension SIMDMath {
    // MARK: - Concrete Double Vector Overloads (Pure Hardware Instructions)

    /// Evaluates IEEE-754-2019 NaN-ignoring `minimumNumber(a, b)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func min(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        llvmMinnumV2F64(a, b)
    }

    /// Evaluates IEEE-754-2019 NaN-ignoring `minimumNumber(a, b)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func min(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: llvmMinnumV2F64(a.lowHalf, b.lowHalf),
            highHalf: llvmMinnumV2F64(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-ignoring `minimumNumber(a, b)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func min(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: min(a.lowHalf, b.lowHalf),
            highHalf: min(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-ignoring `maximumNumber(a, b)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func max(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        llvmMaxnumV2F64(a, b)
    }

    /// Evaluates IEEE-754-2019 NaN-ignoring `maximumNumber(a, b)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func max(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: llvmMaxnumV2F64(a.lowHalf, b.lowHalf),
            highHalf: llvmMaxnumV2F64(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-ignoring `maximumNumber(a, b)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func max(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: max(a.lowHalf, b.lowHalf),
            highHalf: max(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates NaN-ignoring `clamp(x, min: lower, max: upper)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func clamp(
        _ x: SIMD2<Double>, min lower: SIMD2<Double>, max upper: SIMD2<Double>
    ) -> SIMD2<Double> {
        min(max(x, lower), upper)
    }

    /// Evaluates NaN-ignoring `clamp(x, min: lower, max: upper)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func clamp(
        _ x: SIMD4<Double>, min lower: SIMD4<Double>, max upper: SIMD4<Double>
    ) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: clamp(x.lowHalf, min: lower.lowHalf, max: upper.lowHalf),
            highHalf: clamp(x.highHalf, min: lower.highHalf, max: upper.highHalf)
        )
    }

    /// Evaluates NaN-ignoring `clamp(x, min: lower, max: upper)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func clamp(
        _ x: SIMD8<Double>, min lower: SIMD8<Double>, max upper: SIMD8<Double>
    ) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: clamp(x.lowHalf, min: lower.lowHalf, max: upper.lowHalf),
            highHalf: clamp(x.highHalf, min: lower.highHalf, max: upper.highHalf)
        )
    }

    /// Evaluates IEEE-754 `abs(x)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func abs(_ x: SIMD2<Double>) -> SIMD2<Double> {
        unsafeBitCast(
            unsafeBitCast(x, to: SIMD2<UInt64>.self) & SIMD2<UInt64>(repeating: 0x7FFF_FFFF_FFFF_FFFF),
            to: SIMD2<Double>.self
        )
    }

    /// Evaluates IEEE-754 `abs(x)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func abs(_ x: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: abs(x.lowHalf),
            highHalf: abs(x.highHalf)
        )
    }

    /// Evaluates IEEE-754 `abs(x)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func abs(_ x: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: abs(x.lowHalf),
            highHalf: abs(x.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `minimum(a, b)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func minimum(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        llvmMinimumV2F64(a, b)
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `minimum(a, b)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func minimum(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: llvmMinimumV2F64(a.lowHalf, b.lowHalf),
            highHalf: llvmMinimumV2F64(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `minimum(a, b)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func minimum(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: minimum(a.lowHalf, b.lowHalf),
            highHalf: minimum(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `maximum(a, b)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func maximum(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> {
        llvmMaximumV2F64(a, b)
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `maximum(a, b)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func maximum(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: llvmMaximumV2F64(a.lowHalf, b.lowHalf),
            highHalf: llvmMaximumV2F64(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `maximum(a, b)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func maximum(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: maximum(a.lowHalf, b.lowHalf),
            highHalf: maximum(a.highHalf, b.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `clamp(x, min: lower, max: upper)` on `SIMD2<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func clampPropagating(
        _ x: SIMD2<Double>, min lower: SIMD2<Double>, max upper: SIMD2<Double>
    ) -> SIMD2<Double> {
        minimum(maximum(x, lower), upper)
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `clamp(x, min: lower, max: upper)` on `SIMD4<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func clampPropagating(
        _ x: SIMD4<Double>, min lower: SIMD4<Double>, max upper: SIMD4<Double>
    ) -> SIMD4<Double> {
        SIMD4<Double>(
            lowHalf: clampPropagating(x.lowHalf, min: lower.lowHalf, max: upper.lowHalf),
            highHalf: clampPropagating(x.highHalf, min: lower.highHalf, max: upper.highHalf)
        )
    }

    /// Evaluates IEEE-754-2019 NaN-propagating `clamp(x, min: lower, max: upper)` on `SIMD8<Double>` (`0 ULP`).
    @inlinable
    @inline(__always)
    public static func clampPropagating(
        _ x: SIMD8<Double>, min lower: SIMD8<Double>, max upper: SIMD8<Double>
    ) -> SIMD8<Double> {
        SIMD8<Double>(
            lowHalf: clampPropagating(x.lowHalf, min: lower.lowHalf, max: upper.lowHalf),
            highHalf: clampPropagating(x.highHalf, min: lower.highHalf, max: upper.highHalf)
        )
    }
}
