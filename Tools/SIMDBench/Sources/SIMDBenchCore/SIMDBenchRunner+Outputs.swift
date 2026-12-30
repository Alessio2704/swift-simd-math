package import SwiftSIMDMathTestSupport
package import _SIMDTesting

package protocol SIMDBenchOutput {
    static var zero: Self { get }
    static var laneCount: Int { get }
    static func += (lhs: inout Self, rhs: Self)
    func checksumSum() -> Double
    func verifyParity(
        against baselineInitial: Self,
        swiftAccumulator: Self,
        baselineAccumulator: Self,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult
}

package protocol SIMDBenchScalableOutput: SIMDBenchOutput {
    associatedtype ScalarReduction: SIMDBenchOutput
    func verifyScalingParity(
        against refInitial: Self,
        simdAccumulator: Self,
        scalarAccumulator: ScalarReduction,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult
}

package struct SIMDBenchDualOutput<Element: SIMDBenchOutput>: SIMDBenchOutput {
    package var first: Element
    package var second: Element

    package init(first: Element, second: Element) {
        self.first = first
        self.second = second
    }

    package static var zero: Self { Self(first: .zero, second: .zero) }
    package static var laneCount: Int { Element.laneCount }

    package static func += (lhs: inout Self, rhs: Self) {
        lhs.first += rhs.first
        lhs.second += rhs.second
    }

    package func checksumSum() -> Double {
        first.checksumSum() + second.checksumSum()
    }

    private static func verifyDualParity(
        _ first: SIMDBenchParity.ParityResult, _ second: SIMDBenchParity.ParityResult
    ) -> SIMDBenchParity.ParityResult {
        SIMDBenchParity.ParityResult(
            passed: first.passed && second.passed,
            maxInitULP: Swift.max(first.maxInitULP, second.maxInitULP),
            maxAccRelDiff: Swift.max(first.maxAccRelDiff, second.maxAccRelDiff)
        )
    }

    package func verifyParity(
        against baselineInitial: Self, swiftAccumulator: Self, baselineAccumulator: Self, maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let f = first.verifyParity(
            against: baselineInitial.first, swiftAccumulator: swiftAccumulator.first,
            baselineAccumulator: baselineAccumulator.first, maxInitULP: maxInitULP
        )
        let s = second.verifyParity(
            against: baselineInitial.second, swiftAccumulator: swiftAccumulator.second,
            baselineAccumulator: baselineAccumulator.second, maxInitULP: maxInitULP
        )
        return Self.verifyDualParity(f, s)
    }
}

extension SIMDBenchDualOutput: SIMDBenchScalableOutput where Element: SIMDBenchScalableOutput {
    package typealias ScalarReduction = SIMDBenchDualOutput<Element.ScalarReduction>

    package func verifyScalingParity(
        against refInitial: Self, simdAccumulator: Self, scalarAccumulator: ScalarReduction, maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let f = first.verifyScalingParity(
            against: refInitial.first, simdAccumulator: simdAccumulator.first,
            scalarAccumulator: scalarAccumulator.first, maxInitULP: maxInitULP
        )
        let s = second.verifyScalingParity(
            against: refInitial.second, simdAccumulator: simdAccumulator.second,
            scalarAccumulator: scalarAccumulator.second, maxInitULP: maxInitULP
        )
        return Self.verifyDualParity(f, s)
    }
}

package struct SIMDBenchBaseline<Output: SIMDBenchOutput> {
    package let kind: SIMDPerformanceBaseline
    package let initialOutput: Output
    package let measure: (_ iterations: Int) -> (accumulator: Output, seconds: Double)

    package init(
        kind: SIMDPerformanceBaseline,
        initialOutput: Output,
        measure: @escaping (_ iterations: Int) -> (accumulator: Output, seconds: Double)
    ) {
        self.kind = kind
        self.initialOutput = initialOutput
        self.measure = measure
    }
}

package protocol SIMDBenchDoubleVector: SIMD, SIMDBenchScalableOutput
where Scalar == Double, ScalarReduction == Double {
    static var benchWidth: SIMDVectorWidth { get }
    static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self]
    func zeroPaddedToSIMD8() -> SIMD8<Double>
    static func applyUnary<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type, to input: Self) -> Self
    static func applyBinary<Kernel: SIMDBenchBinaryKernel>(_ kernel: Kernel.Type, to lhs: Self, _ rhs: Self) -> Self
    static func applyTernary<Kernel: SIMDBenchTernaryKernel>(
        _ kernel: Kernel.Type, to first: Self, _ second: Self, _ third: Self
    ) -> Self
    static func applyDualUnary<Kernel: SIMDBenchDualUnaryKernel>(
        _ kernel: Kernel.Type, to input: Self
    ) -> (first: Self, second: Self)
}

extension SIMDBenchDoubleVector {
    package static var laneCount: Int { benchWidth.laneCount }

    package func checksumSum() -> Double { sum() }

    package func verifyParity(
        against baselineInitial: Self,
        swiftAccumulator: Self,
        baselineAccumulator: Self,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let lanes = Self.benchWidth.laneCount
        let initParity = SIMDBenchParity.verifyVectorParity(
            swift: zeroPaddedToSIMD8(),
            ref: baselineInitial.zeroPaddedToSIMD8(),
            maxULP: maxInitULP,
            laneCount: lanes
        )
        let accParity = SIMDBenchParity.verifyAccumulatorParity(
            swiftAcc: swiftAccumulator.zeroPaddedToSIMD8(),
            refAcc: baselineAccumulator.zeroPaddedToSIMD8(),
            laneCount: lanes
        )
        return SIMDBenchParity.ParityResult(
            passed: initParity.passed && accParity.passed,
            maxInitULP: initParity.maxObservedULP,
            maxAccRelDiff: accParity.maxRelDiff
        )
    }

    package func verifyScalingParity(
        against refInitial: Self,
        simdAccumulator: Self,
        scalarAccumulator: Double,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let lanes = Self.benchWidth.laneCount
        let initParity = SIMDBenchParity.verifyVectorParity(
            swift: zeroPaddedToSIMD8(),
            ref: refInitial.zeroPaddedToSIMD8(),
            maxULP: maxInitULP,
            laneCount: lanes
        )
        let accParity = SIMDBenchParity.verifyAccumulatorParity(
            swiftAcc: SIMD8(repeating: simdAccumulator.sum()),
            refAcc: SIMD8(repeating: scalarAccumulator),
            laneCount: 1
        )
        return SIMDBenchParity.ParityResult(
            passed: initParity.passed && accParity.passed,
            maxInitULP: initParity.maxObservedULP,
            maxAccRelDiff: accParity.maxRelDiff
        )
    }
}

extension Double: SIMDBenchOutput {
    package static var laneCount: Int { 1 }

    package func checksumSum() -> Double { self }

    package func verifyParity(
        against baselineInitial: Double,
        swiftAccumulator: Double,
        baselineAccumulator: Double,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let initParity = SIMDBenchParity.verifyVectorParity(
            swift: SIMD8(repeating: self),
            ref: SIMD8(repeating: baselineInitial),
            maxULP: maxInitULP,
            laneCount: 1
        )
        let accParity = SIMDBenchParity.verifyAccumulatorParity(
            swiftAcc: SIMD8(repeating: swiftAccumulator),
            refAcc: SIMD8(repeating: baselineAccumulator),
            laneCount: 1
        )
        return SIMDBenchParity.ParityResult(
            passed: initParity.passed && accParity.passed,
            maxInitULP: initParity.maxObservedULP,
            maxAccRelDiff: accParity.maxRelDiff
        )
    }
}

extension SIMD2: SIMDBenchOutput where Scalar == Double {}
extension SIMD2: SIMDBenchScalableOutput where Scalar == Double {}

extension SIMD2: SIMDBenchDoubleVector where Scalar == Double {
    package static var benchWidth: SIMDVectorWidth { .lanes2 }
    package static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self] {
        eightLaneTable.map(\.lowHalf.lowHalf)
    }
    package func zeroPaddedToSIMD8() -> SIMD8<Double> {
        SIMD8(lowHalf: SIMD4(lowHalf: self, highHalf: .zero), highHalf: .zero)
    }
    @inline(__always) package static func applyUnary<K: SIMDBenchUnaryKernel>(_ k: K.Type, to x: Self) -> Self {
        k.apply(x)
    }
    @inline(__always)
    package static func applyBinary<K: SIMDBenchBinaryKernel>(_ k: K.Type, to a: Self, _ b: Self) -> Self {
        k.apply(a, b)
    }
    @inline(__always)
    package static func applyTernary<K: SIMDBenchTernaryKernel>(_ k: K.Type, to a: Self, _ b: Self, _ c: Self) -> Self {
        k.apply(a, b, c)
    }
    @inline(__always)
    package static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_ k: K.Type, to x: Self) -> (
        first: Self, second: Self
    ) {
        k.apply(x)
    }
}

extension SIMD4: SIMDBenchOutput where Scalar == Double {}
extension SIMD4: SIMDBenchScalableOutput where Scalar == Double {}

extension SIMD4: SIMDBenchDoubleVector where Scalar == Double {
    package static var benchWidth: SIMDVectorWidth { .lanes4 }
    package static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self] { eightLaneTable.map(\.lowHalf) }
    package func zeroPaddedToSIMD8() -> SIMD8<Double> { SIMD8(lowHalf: self, highHalf: .zero) }
    @inline(__always) package static func applyUnary<K: SIMDBenchUnaryKernel>(_ k: K.Type, to x: Self) -> Self {
        k.apply(x)
    }
    @inline(__always)
    package static func applyBinary<K: SIMDBenchBinaryKernel>(_ k: K.Type, to a: Self, _ b: Self) -> Self {
        k.apply(a, b)
    }
    @inline(__always)
    package static func applyTernary<K: SIMDBenchTernaryKernel>(_ k: K.Type, to a: Self, _ b: Self, _ c: Self) -> Self {
        k.apply(a, b, c)
    }
    @inline(__always)
    package static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_ k: K.Type, to x: Self) -> (
        first: Self, second: Self
    ) {
        k.apply(x)
    }
}

extension SIMD8: SIMDBenchOutput where Scalar == Double {}
extension SIMD8: SIMDBenchScalableOutput where Scalar == Double {}

extension SIMD8: SIMDBenchDoubleVector where Scalar == Double {
    package static var benchWidth: SIMDVectorWidth { .lanes8 }
    package static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self] { eightLaneTable }
    package func zeroPaddedToSIMD8() -> SIMD8<Double> { self }
    @inline(__always) package static func applyUnary<K: SIMDBenchUnaryKernel>(_ k: K.Type, to x: Self) -> Self {
        k.apply(x)
    }
    @inline(__always)
    package static func applyBinary<K: SIMDBenchBinaryKernel>(_ k: K.Type, to a: Self, _ b: Self) -> Self {
        k.apply(a, b)
    }
    @inline(__always)
    package static func applyTernary<K: SIMDBenchTernaryKernel>(_ k: K.Type, to a: Self, _ b: Self, _ c: Self) -> Self {
        k.apply(a, b, c)
    }
    @inline(__always)
    package static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_ k: K.Type, to x: Self) -> (
        first: Self, second: Self
    ) {
        k.apply(x)
    }
}
