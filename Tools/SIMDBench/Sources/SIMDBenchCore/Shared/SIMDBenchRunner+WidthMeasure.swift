import Foundation
import SwiftSIMDMathTestSupport

protocol SIMDBenchDoubleVector: SIMD where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { get }
    static func from8(_ v: SIMD8<Double>) -> Self
    static func broadcastDelta(_ d2: SIMD2<Double>) -> Self
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self]
    static func flatten(_ t: [Self]) -> [Double]
    static func fromArray(_ arr: [Double]) -> Self
    func toArray() -> [Double]
    func toPadded8() -> SIMD8<Double>
    static func + (lhs: Self, rhs: Self) -> Self
    static func += (lhs: inout Self, rhs: Self)
}

extension SIMDBenchDoubleVector {
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self] { t.map { from8($0) } }

    static func flatten(_ t: [Self]) -> [Double] {
        let lanes = benchWidth.laneCount
        var flat: [Double] = []
        flat.reserveCapacity(t.count * lanes)
        for v in t {
            for lane in 0..<lanes { flat.append(v[lane]) }
        }
        return flat
    }

    func toArray() -> [Double] { (0..<Self.benchWidth.laneCount).map { self[$0] } }

    static func fromArray(_ arr: [Double]) -> Self {
        var out = Self.zero
        for lane in 0..<benchWidth.laneCount { out[lane] = arr[lane] }
        return out
    }
}

extension SIMD2: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes2 }
    static func from8(_ v: SIMD8<Double>) -> Self { v.lowHalf.lowHalf }
    static func broadcastDelta(_ d2: SIMD2<Double>) -> Self { d2 }
    func toPadded8() -> SIMD8<Double> { SIMD8(lowHalf: SIMD4(lowHalf: self, highHalf: .zero), highHalf: .zero) }
}

extension SIMD4: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes4 }
    static func from8(_ v: SIMD8<Double>) -> Self { v.lowHalf }
    static func broadcastDelta(_ d2: SIMD2<Double>) -> Self { SIMD4(lowHalf: d2, highHalf: d2) }
    func toPadded8() -> SIMD8<Double> { SIMD8(lowHalf: self, highHalf: .zero) }
}

extension SIMD8: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes8 }
    static func from8(_ v: SIMD8<Double>) -> Self { v }
    static func broadcastDelta(_ d2: SIMD2<Double>) -> Self {
        let d4 = SIMD4(lowHalf: d2, highHalf: d2)
        return SIMD8(lowHalf: d4, highHalf: d4)
    }
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self] { t }
    func toPadded8() -> SIMD8<Double> { self }
}

struct WidthBenchSpec {
    let label: String
    let mode: SIMDBenchMode
    let isQuick: Bool
    let maxInitAbsTol: Double

    init(
        _ label: String,
        mode: SIMDBenchMode,
        isQuick: Bool,
        maxInitAbsTol: Double = 0.0
    ) {
        self.label = label
        self.mode = mode
        self.isQuick = isQuick
        self.maxInitAbsTol = maxInitAbsTol
    }
}

extension SIMDBenchRunner {
    private static let widthMeasureMask = SIMDBenchDivergentTables.tableMask

    @inline(never)
    static func coherentDelta2() -> SIMD2<Double> {
        SIMD2<Double>(repeating: 1.0e-9)
    }

    @inline(__always)
    static func measureWidthUnaryCoherent<V: SIMDBenchDoubleVector>(
        iters: Int, initV: V, delta: V, body: (V) -> V
    ) -> (V, Double) {
        var cur = initV
        var accum = V.zero
        let start = threadCPUTimeNanoseconds()
        for _ in 0..<iters {
            accum += body(cur)
            cur += delta
        }
        let end = threadCPUTimeNanoseconds()
        return (accum, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
    }

    @inline(__always)
    static func measureWidthUnaryBuf<V: SIMDBenchDoubleVector>(
        iters: Int, table: [V], body: (V) -> V
    ) -> (V, Double) {
        var accum = V.zero
        let elapsed: Double = table.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return 1.0e-9 }
            let start = threadCPUTimeNanoseconds()
            for idx in 0..<iters { accum += body(base[idx & widthMeasureMask]) }
            let end = threadCPUTimeNanoseconds()
            return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
        }
        return (accum, elapsed)
    }

    @inline(__always)
    static func measureWidthBinaryCoherent<V: SIMDBenchDoubleVector>(
        iters: Int, a0: V, b0: V, delta: V, body: (V, V) -> V
    ) -> (V, Double) {
        var cur = a0
        var accum = V.zero
        let start = threadCPUTimeNanoseconds()
        for _ in 0..<iters {
            accum += body(cur, b0)
            cur += delta
        }
        let end = threadCPUTimeNanoseconds()
        return (accum, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
    }

    @inline(__always)
    static func measureWidthBinaryBuf<V: SIMDBenchDoubleVector>(
        iters: Int, aTable: [V], bTable: [V], body: (V, V) -> V
    ) -> (V, Double) {
        var accum = V.zero
        let elapsed: Double = aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress else { return 1.0e-9 }
                let start = threadCPUTimeNanoseconds()
                for idx in 0..<iters {
                    let slot = idx & widthMeasureMask
                    accum += body(aBase[slot], bBase[slot])
                }
                let end = threadCPUTimeNanoseconds()
                return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            }
        }
        return (accum, elapsed)
    }

    @inline(__always)
    static func measureWidthTernaryCoherent<V: SIMDBenchDoubleVector>(
        iters: Int, a0: V, b0: V, c0: V, delta: V, body: (V, V, V) -> V
    ) -> (V, Double) {
        var cur = a0
        var accum = V.zero
        let start = threadCPUTimeNanoseconds()
        for _ in 0..<iters {
            accum += body(cur, b0, c0)
            cur += delta
        }
        let end = threadCPUTimeNanoseconds()
        return (accum, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
    }

    @inline(__always)
    static func measureWidthTernaryBuf<V: SIMDBenchDoubleVector>(
        iters: Int, aTable: [V], bTable: [V], cTable: [V], body: (V, V, V) -> V
    ) -> (V, Double) {
        var accum = V.zero
        let elapsed: Double = aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                cTable.withUnsafeBufferPointer { cBuf in
                    guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress, let cBase = cBuf.baseAddress
                    else { return 1.0e-9 }
                    let start = threadCPUTimeNanoseconds()
                    for idx in 0..<iters {
                        let slot = idx & widthMeasureMask
                        accum += body(aBase[slot], bBase[slot], cBase[slot])
                    }
                    let end = threadCPUTimeNanoseconds()
                    return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
                }
            }
        }
        return (accum, elapsed)
    }
}
