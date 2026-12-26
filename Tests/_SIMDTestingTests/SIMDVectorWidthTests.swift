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
}
