import Testing
import _SIMDTesting

@Suite("SIMD Vector Lane & Evaluation Width Catalog")
struct SIMDVectorWidthTests {
    @Test("SIMDVectorWidth and SIMDEvaluationWidth metadata catalogs are self-consistent")
    func verifyVectorWidthCatalogInvariants() {
        let laneCounts = SIMDVectorWidth.allCases.map(\.laneCount)
        #expect(Set(laneCounts).count == SIMDVectorWidth.allCases.count)
        for width in SIMDVectorWidth.allCases {
            #expect(width.laneCount > 0)
            #expect(width.swiftTypeName == "SIMD\(width.laneCount)<Double>")
        }
        #expect(SIMDEvaluationWidth.allCases.map(\.laneCount) == [1, 2, 4, 8])
        for width in SIMDEvaluationWidth.allCases {
            let expectedName = width == .scalar ? "Double" : "SIMD\(width.laneCount)<Double>"
            #expect(width.swiftTypeName == expectedName)
        }
    }

    @Test("forEachWrappedBatch and forEachWrappedBatchAllWidths handle empty, exact, and wrapped tails")
    func verifyWrappedBatching() {
        let empty: [Int] = []
        var emptyCalls = 0
        SIMDEvaluationWidth.vector(.lanes4).forEachWrappedBatch(of: empty) { _, _ in emptyCalls += 1 }
        SIMDEvaluationWidth.forEachWrappedBatchAllWidths(of: empty) { _, _, _ in emptyCalls += 1 }
        #expect(emptyCalls == 0)

        let eight = Array(10..<18)
        for width in SIMDEvaluationWidth.allCases {
            var seen: [Int] = []
            width.forEachWrappedBatch(of: eight) { batch, indices in
                #expect(batch.count == width.laneCount)
                #expect(indices.count == width.laneCount)
                for (val, idx) in zip(batch, indices) {
                    #expect(val == eight[idx])
                }
                seen.append(contentsOf: indices)
            }
            #expect(seen == Array(0..<8))
        }

        let five = [100, 101, 102, 103, 104]
        var fourBatches: [[Int]] = []
        SIMDEvaluationWidth.vector(.lanes4).forEachWrappedBatch(of: five) { batch, indices in
            #expect(batch == indices.map { five[$0] })
            fourBatches.append(indices)
        }
        #expect(fourBatches == [[0, 1, 2, 3], [4, 0, 1, 2]])

        var eightBatches: [[Int]] = []
        SIMDEvaluationWidth.vector(.lanes8).forEachWrappedBatch(of: five) { batch, indices in
            #expect(batch == indices.map { five[$0] })
            eightBatches.append(indices)
        }
        #expect(eightBatches == [[0, 1, 2, 3, 4, 0, 1, 2]])

        var singletonBatches: [[Int]] = []
        SIMDEvaluationWidth.vector(.lanes4).forEachWrappedBatch(of: [42]) { batch, indices in
            #expect(batch == [42, 42, 42, 42])
            singletonBatches.append(indices)
        }
        #expect(singletonBatches == [[0, 0, 0, 0]])

        var visitedOrder: [SIMDEvaluationWidth] = []
        SIMDEvaluationWidth.forEachWrappedBatchAllWidths(of: five) { width, batch, indices in
            #expect(batch.count == width.laneCount)
            #expect(indices.count == width.laneCount)
            if visitedOrder.last != width {
                visitedOrder.append(width)
            }
        }
        #expect(visitedOrder == SIMDEvaluationWidth.allCases)
    }
}
