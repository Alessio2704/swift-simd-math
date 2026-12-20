// MARK: - IEEE-754 Error-Free Transformations (EFT)

extension SIMDMath {
    /// Exact FMA product decomposition (`a * b == hi + lo`, `|lo| <= 0.5 ulp(hi)`).
    @inlinable
    @inline(__always)
    package static func twoProd(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let hi = a * b
        return (hi, (-hi).addingProduct(a, b))
    }

    /// Exact FMA product decomposition (`a * b == hi + lo`, `|lo| <= 0.5 ulp(hi)`).
    @inlinable
    @inline(__always)
    package static func twoProd(_ a: Double, _ b: Double) -> (hi: Double, lo: Double) {
        let hi = a * b
        return (hi, (-hi).addingProduct(a, b))
    }

    /// Exact Dekker 3-flop sum (`a + b == hi + lo`) assuming `|a| >= |b|` (or `a == 0`).
    @inlinable
    @inline(__always)
    package static func fastTwoSum(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let hi = a + b
        return (hi, (a - hi) + b)
    }

    /// Exact Dekker 3-flop sum (`a + b == hi + lo`) assuming `|a| >= |b|` (or `a == 0`).
    @inlinable
    @inline(__always)
    package static func fastTwoSum(_ a: Double, _ b: Double) -> (hi: Double, lo: Double) {
        let hi = a + b
        return (hi, (a - hi) + b)
    }

    /// Exact Knuth 6-flop sum (`a + b == hi + lo`) for arbitrary operand magnitudes.
    @inlinable
    @inline(__always)
    package static func twoSum(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let hi = a + b
        let v = hi - a
        return (hi, (a - (hi - v)) + (b - v))
    }

    /// Exact Knuth 6-flop sum (`a + b == hi + lo`) for arbitrary operand magnitudes.
    @inlinable
    @inline(__always)
    package static func twoSum(_ a: Double, _ b: Double) -> (hi: Double, lo: Double) {
        let hi = a + b
        let v = hi - a
        return (hi, (a - (hi - v)) + (b - v))
    }

    /// Exact Knuth 6-flop difference (`a - b == hi + lo`) for arbitrary operand magnitudes.
    @inlinable
    @inline(__always)
    package static func twoDiff(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> (hi: SIMD2<Double>, lo: SIMD2<Double>) {
        let hi = a - b
        let v = hi - a
        return (hi, (a - (hi - v)) - (b + v))
    }

    /// Exact Knuth 6-flop difference (`a - b == hi + lo`) for arbitrary operand magnitudes.
    @inlinable
    @inline(__always)
    package static func twoDiff(_ a: Double, _ b: Double) -> (hi: Double, lo: Double) {
        let hi = a - b
        let v = hi - a
        return (hi, (a - (hi - v)) - (b + v))
    }
}
