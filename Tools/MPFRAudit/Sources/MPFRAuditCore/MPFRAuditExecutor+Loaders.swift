import SwiftSIMDMathTestSupport

// MARK: - Zero-Allocation SIMD8 Slice Loaders

extension MPFRAuditExecutor {
    @inline(__always)
    static func loadSIMD8(_ inputs: ArraySlice<Double>, at base: Int) -> SIMD8<Double> {
        if base + 8 <= inputs.endIndex {
            return SIMD8(
                inputs[base], inputs[base + 1], inputs[base + 2], inputs[base + 3],
                inputs[base + 4], inputs[base + 5], inputs[base + 6], inputs[base + 7]
            )
        }
        let start = inputs.startIndex
        let count = inputs.count
        let rel = base - start
        return SIMD8(
            inputs[start + rel % count], inputs[start + (rel + 1) % count],
            inputs[start + (rel + 2) % count], inputs[start + (rel + 3) % count],
            inputs[start + (rel + 4) % count], inputs[start + (rel + 5) % count],
            inputs[start + (rel + 6) % count], inputs[start + (rel + 7) % count]
        )
    }

    @inline(__always)
    static func loadBinarySIMD8(
        _ pairs: ArraySlice<(Double, Double)>,
        at base: Int
    ) -> (SIMD8<Double>, SIMD8<Double>) {
        if base + 8 <= pairs.endIndex {
            let va = SIMD8(
                pairs[base].0, pairs[base + 1].0, pairs[base + 2].0, pairs[base + 3].0,
                pairs[base + 4].0, pairs[base + 5].0, pairs[base + 6].0, pairs[base + 7].0
            )
            let vb = SIMD8(
                pairs[base].1, pairs[base + 1].1, pairs[base + 2].1, pairs[base + 3].1,
                pairs[base + 4].1, pairs[base + 5].1, pairs[base + 6].1, pairs[base + 7].1
            )
            return (va, vb)
        }
        let start = pairs.startIndex
        let count = pairs.count
        let rel = base - start
        let va = SIMD8(
            pairs[start + rel % count].0, pairs[start + (rel + 1) % count].0,
            pairs[start + (rel + 2) % count].0, pairs[start + (rel + 3) % count].0,
            pairs[start + (rel + 4) % count].0, pairs[start + (rel + 5) % count].0,
            pairs[start + (rel + 6) % count].0, pairs[start + (rel + 7) % count].0
        )
        let vb = SIMD8(
            pairs[start + rel % count].1, pairs[start + (rel + 1) % count].1,
            pairs[start + (rel + 2) % count].1, pairs[start + (rel + 3) % count].1,
            pairs[start + (rel + 4) % count].1, pairs[start + (rel + 5) % count].1,
            pairs[start + (rel + 6) % count].1, pairs[start + (rel + 7) % count].1
        )
        return (va, vb)
    }

    @inline(__always)
    static func loadTernarySIMD8(
        _ triplets: ArraySlice<(Double, Double, Double)>,
        at base: Int
    ) -> (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) {
        if base + 8 <= triplets.endIndex {
            let vx = SIMD8(
                triplets[base].0, triplets[base + 1].0, triplets[base + 2].0, triplets[base + 3].0,
                triplets[base + 4].0, triplets[base + 5].0, triplets[base + 6].0, triplets[base + 7].0
            )
            let vl = SIMD8(
                triplets[base].1, triplets[base + 1].1, triplets[base + 2].1, triplets[base + 3].1,
                triplets[base + 4].1, triplets[base + 5].1, triplets[base + 6].1, triplets[base + 7].1
            )
            let vu = SIMD8(
                triplets[base].2, triplets[base + 1].2, triplets[base + 2].2, triplets[base + 3].2,
                triplets[base + 4].2, triplets[base + 5].2, triplets[base + 6].2, triplets[base + 7].2
            )
            return (vx, vl, vu)
        }
        let start = triplets.startIndex
        let count = triplets.count
        let rel = base - start
        let vx = SIMD8(
            triplets[start + rel % count].0, triplets[start + (rel + 1) % count].0,
            triplets[start + (rel + 2) % count].0, triplets[start + (rel + 3) % count].0,
            triplets[start + (rel + 4) % count].0, triplets[start + (rel + 5) % count].0,
            triplets[start + (rel + 6) % count].0, triplets[start + (rel + 7) % count].0
        )
        let vl = SIMD8(
            triplets[start + rel % count].1, triplets[start + (rel + 1) % count].1,
            triplets[start + (rel + 2) % count].1, triplets[start + (rel + 3) % count].1,
            triplets[start + (rel + 4) % count].1, triplets[start + (rel + 5) % count].1,
            triplets[start + (rel + 6) % count].1, triplets[start + (rel + 7) % count].1
        )
        let vu = SIMD8(
            triplets[start + rel % count].2, triplets[start + (rel + 1) % count].2,
            triplets[start + (rel + 2) % count].2, triplets[start + (rel + 3) % count].2,
            triplets[start + (rel + 4) % count].2, triplets[start + (rel + 5) % count].2,
            triplets[start + (rel + 6) % count].2, triplets[start + (rel + 7) % count].2
        )
        return (vx, vl, vu)
    }
}
