import SIMDBenchCore
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDBench Input Table Cold-Path & Regime Contracts")
struct SIMDBenchInputTableContractTests {
    @Test(
        "Every operation's divergent table triggers all declared coldPathContract regimes across all SIMD widths",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyDivergentTablesCoverColdPaths(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                let table = SIMDBenchInputTables.divergentUnaryTable(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    table.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
                }
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                let tables = SIMDBenchInputTables.divergentBinaryTables(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    zip(tables.a, tables.b).contains { vecA, vecB in
                        (0..<laneCount).contains { lane in predicate.matches((vecA[lane], vecB[lane])) }
                    }
                }
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                let tables = SIMDBenchInputTables.divergentTernaryTables(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    tables.a.indices.contains { idx in
                        (0..<laneCount).contains { lane in
                            predicate.matches((tables.a[idx][lane], tables.b[idx][lane], tables.c[idx][lane]))
                        }
                    }
                }
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                let table = SIMDBenchInputTables.divergentDualUnaryTable(for: op)
                Self.verifyRegimes(op.rawValue, contract: op.spec.coldPathContract) { laneCount, predicate in
                    table.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
                }
            }
        }
    }

    private static func findMissedRegimes<Input>(
        contract: SIMDColdPathContract<Input>,
        hasMatch: (Int, SIMDRegime<Input>) -> Bool
    ) -> [(width: SIMDVectorWidth, regime: String)] {
        var misses: [(width: SIMDVectorWidth, regime: String)] = []
        for predicate in contract.allFiniteRegimes {
            for width in SIMDVectorWidth.allCases where !hasMatch(width.laneCount, predicate) {
                misses.append((width: width, regime: predicate.name))
            }
        }
        return misses
    }

    private static func verifyRegimes<Input>(
        _ opName: String,
        contract: SIMDColdPathContract<Input>,
        hasMatch: (Int, SIMDRegime<Input>) -> Bool
    ) {
        for miss in Self.findMissedRegimes(contract: contract, hasMatch: hasMatch) {
            Issue.record(
                "\(opName) divergent table for \(miss.width.swiftTypeName) missed cold/regime '\(miss.regime)'"
            )
        }
    }

    @Test(
        "Every operation's coherent table stays strictly off all cold paths across all SIMD widths",
        arguments: SIMDOperationCategory.allCases
    )
    func verifyCoherentTablesAvoidColdPaths(category: SIMDOperationCategory) {
        switch category {
        case .unary:
            for op in SIMDUnaryOperation.allCases {
                let table = SIMDBenchInputTables.coherentUnaryTable(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    table.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
                }
            }

        case .binary:
            for op in SIMDBinaryOperation.allCases {
                let tables = SIMDBenchInputTables.coherentBinaryTables(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    zip(tables.a, tables.b).contains { vecA, vecB in
                        (0..<8).contains { lane in predicate.matches((vecA[lane], vecB[lane])) }
                    }
                }
            }

        case .ternary:
            for op in SIMDTernaryOperation.allCases {
                let tables = SIMDBenchInputTables.coherentTernaryTables(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    tables.a.indices.contains { idx in
                        (0..<8).contains { lane in
                            predicate.matches((tables.a[idx][lane], tables.b[idx][lane], tables.c[idx][lane]))
                        }
                    }
                }
            }

        case .dualUnary:
            for op in SIMDDualUnaryOperation.allCases {
                let table = SIMDBenchInputTables.coherentDualUnaryTable(for: op)
                Self.verifyNoColdHits(op.rawValue, contract: op.spec.coldPathContract) { predicate in
                    table.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
                }
            }
        }
    }

    private static func findColdHits<Input>(
        contract: SIMDColdPathContract<Input>,
        hasMatch: (SIMDRegime<Input>) -> Bool
    ) -> [String] {
        contract.coldRegimes.compactMap { predicate in
            hasMatch(predicate) ? predicate.name : nil
        }
    }

    private static func verifyNoColdHits<Input>(
        _ opName: String,
        contract: SIMDColdPathContract<Input>,
        hasMatch: (SIMDRegime<Input>) -> Bool
    ) {
        for hit in Self.findColdHits(contract: contract, hasMatch: hasMatch) {
            Issue.record("\(opName) coherent table unexpectedly hit cold path '\(hit)'")
        }
    }
}

extension SIMDBenchInputTableContractTests {
    private static let syntheticUnaryContract: SIMDColdPathContract<Double> = .finiteRegimes(
        cold: [
            SIMDRegime("coldA", anchors: [-500.0]) { $0 < -100.0 },
            SIMDRegime("coldB", anchors: [500.0]) { $0 > 100.0 }
        ],
        fast: [
            SIMDRegime("fastA", anchors: [0.5]) { $0 >= 0.0 && $0 <= 1.0 },
            SIMDRegime("fastB", anchors: [-2.0]) { $0 > -10.0 && $0 < 0.0 }
        ]
    )

    @Test("verifyRegimes green cases pass when all cold and fast regimes are covered or contract has no finite regimes")
    func verifyRegimesGreenCases() {
        let coveredTable = [
            SIMD8<Double>(-500.0, 500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
            SIMD8<Double>(0.5, -2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        ]
        let misses = Self.findMissedRegimes(contract: Self.syntheticUnaryContract) { laneCount, predicate in
            coveredTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(misses.isEmpty)
        Self.verifyRegimes("synthetic", contract: Self.syntheticUnaryContract) { laneCount, predicate in
            coveredTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }

        for contract in [SIMDColdPathContract<Double>.branchless, .nonFiniteOrOverflowOnly] {
            #expect(Self.findMissedRegimes(contract: contract) { _, _ in false }.isEmpty)
            Self.verifyRegimes("nonFinite", contract: contract) { _, _ in false }
        }
    }

    @Test("verifyRegimes red cases catch missing regimes, width-slicing leaks, and unpaired inputs")
    func verifyRegimesRedCases() {
        let missingColdTable = [
            SIMD8<Double>(-500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
            SIMD8<Double>(0.5, -2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        ]
        let coldMisses = Self.findMissedRegimes(contract: Self.syntheticUnaryContract) { laneCount, predicate in
            missingColdTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(coldMisses.map(\.regime) == ["coldB", "coldB", "coldB"])
        #expect(coldMisses.map(\.width) == [.lanes2, .lanes4, .lanes8])
        withKnownIssue("Expected missed coldB across all widths") {
            Self.verifyRegimes("missingCold", contract: Self.syntheticUnaryContract) { laneCount, predicate in
                missingColdTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
            }
        }

        let missingFastTable = [
            SIMD8<Double>(-500.0, 500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
            SIMD8<Double>(0.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        ]
        let fastMisses = Self.findMissedRegimes(contract: Self.syntheticUnaryContract) { laneCount, predicate in
            missingFastTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(fastMisses.map(\.regime) == ["fastB", "fastB", "fastB"])
        withKnownIssue("Expected missed fastB across all widths") {
            Self.verifyRegimes("missingFast", contract: Self.syntheticUnaryContract) { laneCount, predicate in
                missingFastTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
            }
        }

        let lane5OnlyTable = [
            SIMD8<Double>(-500.0, 0.0, 0.0, 0.0, 0.0, 500.0, 0.0, 0.0),
            SIMD8<Double>(0.5, -2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        ]
        let lane5Misses = Self.findMissedRegimes(contract: Self.syntheticUnaryContract) { laneCount, predicate in
            lane5OnlyTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(lane5Misses.map(\.regime) == ["coldB", "coldB"])
        #expect(lane5Misses.map(\.width) == [.lanes2, .lanes4])
        withKnownIssue("Expected lane 5 value to be missed when sliced to SIMD2/SIMD4") {
            Self.verifyRegimes("lane5Only", contract: Self.syntheticUnaryContract) { laneCount, predicate in
                lane5OnlyTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
            }
        }

        let lane3OnlyTable = [
            SIMD8<Double>(-500.0, 0.0, 0.0, 500.0, 0.0, 0.0, 0.0, 0.0),
            SIMD8<Double>(0.5, -2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        ]
        let lane3Misses = Self.findMissedRegimes(contract: Self.syntheticUnaryContract) { laneCount, predicate in
            lane3OnlyTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(lane3Misses.map(\.regime) == ["coldB"])
        #expect(lane3Misses.map(\.width) == [.lanes2])
        withKnownIssue("Expected lane 3 value to be missed when sliced to SIMD2") {
            Self.verifyRegimes("lane3Only", contract: Self.syntheticUnaryContract) { laneCount, predicate in
                lane3OnlyTable.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
            }
        }

        let binaryContract: SIMDColdPathContract<BinaryInput> = .finiteRegimes(
            cold: [
                SIMDRegime("negBaseLargeExp", anchors: [BinaryInput(a: -2.0, b: 20.0)]) { input in
                    input.a < 0.0 && input.b > 10.0
                }
            ]
        )
        let unpairedA = [SIMD8<Double>(-2.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0)]
        let unpairedB = [SIMD8<Double>(1.0, 20.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0)]
        let unpairedMisses = Self.findMissedRegimes(contract: binaryContract) { laneCount, predicate in
            zip(unpairedA, unpairedB).contains { vecA, vecB in
                (0..<laneCount).contains { lane in predicate.matches(BinaryInput(a: vecA[lane], b: vecB[lane])) }
            }
        }
        #expect(unpairedMisses.count == SIMDVectorWidth.allCases.count)
        let pairedB = [SIMD8<Double>(20.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0)]
        let pairedMisses = Self.findMissedRegimes(contract: binaryContract) { laneCount, predicate in
            zip(unpairedA, pairedB).contains { vecA, vecB in
                (0..<laneCount).contains { lane in predicate.matches(BinaryInput(a: vecA[lane], b: vecB[lane])) }
            }
        }
        #expect(pairedMisses.isEmpty)

        let sinContract = SIMDUnaryOperation.sin.spec.coldPathContract
        let scrubbedSin = SIMDBenchInputTables.divergentUnaryTable(for: .sin).map { vec in
            var copy = vec
            for lane in 0..<8 where sinContract.coldRegimes.contains(where: { $0.matches(copy[lane]) }) {
                copy[lane] = 0.5
            }
            return copy
        }
        let sinMisses = Self.findMissedRegimes(contract: sinContract) { laneCount, predicate in
            scrubbedSin.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(sinMisses.map(\.width) == [.lanes2, .lanes4, .lanes8])
        withKnownIssue("Expected scrubbed sin divergent table to miss its cold regime") {
            Self.verifyRegimes("sin", contract: sinContract) { laneCount, predicate in
                scrubbedSin.contains { vec in (0..<laneCount).contains { lane in predicate.matches(vec[lane]) } }
            }
        }
    }

    @Test("verifyNoColdHits green cases allow fast regimes and non-finite/branchless contracts")
    func verifyNoColdHitsGreenCases() {
        let fastOnlyTable = [
            SIMD8<Double>(0.5, -2.0, 0.25, -1.0, 0.75, -5.0, 0.1, -9.0)
        ]
        let hits = Self.findColdHits(contract: Self.syntheticUnaryContract) { predicate in
            fastOnlyTable.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(hits.isEmpty)
        Self.verifyNoColdHits("fastOnly", contract: Self.syntheticUnaryContract) { predicate in
            fastOnlyTable.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
        }

        for contract in [SIMDColdPathContract<Double>.branchless, .nonFiniteOrOverflowOnly] {
            #expect(Self.findColdHits(contract: contract) { _ in true }.isEmpty)
            Self.verifyNoColdHits("nonFinite", contract: contract) { _ in true }
        }
    }

    @Test("verifyNoColdHits red cases catch single buried cold hits, multiple cold hits, and real-op injection")
    func verifyNoColdHitsRedCases() throws {
        var buriedTable = [SIMD8<Double>](repeating: SIMD8<Double>(repeating: 0.5), count: 1024)
        buriedTable[1023][7] = 500.0
        let buriedHits = Self.findColdHits(contract: Self.syntheticUnaryContract) { predicate in
            buriedTable.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(buriedHits == ["coldB"])
        withKnownIssue("Expected buried coldB hit at [1023][7]") {
            Self.verifyNoColdHits("buried", contract: Self.syntheticUnaryContract) { predicate in
                buriedTable.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
            }
        }

        var multiHitTable = [SIMD8<Double>](repeating: SIMD8<Double>(repeating: 0.5), count: 1024)
        multiHitTable[0][0] = -500.0
        multiHitTable[500][4] = 500.0
        let multiHits = Self.findColdHits(contract: Self.syntheticUnaryContract) { predicate in
            multiHitTable.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(multiHits == ["coldA", "coldB"])
        withKnownIssue("Expected both coldA and coldB hits") {
            Self.verifyNoColdHits("multiHit", contract: Self.syntheticUnaryContract) { predicate in
                multiHitTable.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
            }
        }

        var poisonedSin = SIMDBenchInputTables.coherentUnaryTable(for: .sin)
        let sinContract = SIMDUnaryOperation.sin.spec.coldPathContract
        #expect(
            Self.findColdHits(contract: sinContract) { predicate in
                poisonedSin.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
            }.isEmpty
        )
        let sinColdAnchor = try #require(sinContract.coldRegimes.first?.anchors.first)
        poisonedSin[poisonedSin.count - 1][7] = sinColdAnchor
        let poisonedHits = Self.findColdHits(contract: sinContract) { predicate in
            poisonedSin.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
        }
        #expect(!poisonedHits.isEmpty)
        withKnownIssue("Expected poisoned sin coherent table to hit its cold regime") {
            Self.verifyNoColdHits("sin", contract: sinContract) { predicate in
                poisonedSin.contains { vec in (0..<8).contains { lane in predicate.matches(vec[lane]) } }
            }
        }
    }
}
