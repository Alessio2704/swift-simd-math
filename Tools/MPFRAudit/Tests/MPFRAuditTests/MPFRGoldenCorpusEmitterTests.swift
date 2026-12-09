import Foundation
import MPFRAuditCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("MPFRGoldenCorpusEmitter: Completeness, Single-File Layout & Formatting")
struct MPFRGoldenCorpusEmitterTests {
    @Test("All operation categories are emitted 1-to-1 into a single file with zero drops or duplicates")
    func verifyAllCategoriesEmittedCompletely() async {
        var scorecardsByName: [String: MPFRAuditOperationScorecard] = [:]
        for category in SIMDOperationCategory.allCases {
            let cards = await MPFRAuditExecutor.auditCategory(category, samplesPerOp: 128)
            for card in cards { scorecardsByName[card.operationName] = card }
        }

        let contents = MPFRGoldenCorpusEmitter.renderGoldenFile(scorecardsByOperationName: scorecardsByName)
        #expect(contents.hasPrefix("// swiftlint:disable file_length\n"))

        let codeLines = contents.split(separator: "\n").filter { line in
            !line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
        }
        #expect(
            !codeLines.contains { $0.contains("default:") },
            "Emitted golden file must never contain a default: branch"
        )

        let allExpectedNames = SIMDOperationCategory.allCases.flatMap(\.operationNames)
        #expect(allExpectedNames.count == SIMDOperationCategory.totalOperationCount)

        for opName in allExpectedNames {
            #expect(
                contents.contains("case .\(opName): Self.\(opName)GoldenVectors"),
                "Golden file missing dispatch case .\(opName)"
            )
            let declToken = "private static let \(opName)GoldenVectors:"
            let definitionCount = contents.components(separatedBy: declToken).count - 1
            #expect(
                definitionCount == 1,
                "Expected exactly 1 golden vector definition for '\(opName)', found \(definitionCount)"
            )
            #expect(
                !contents.contains("\(declToken) [\n    ]"),
                "Emitted golden vector array for '\(opName)' must not be empty"
            )
        }
    }

    @Test("Hex formatting and bit-pattern deduplication preserve signed zeros and 64-bit alignment")
    func verifyHexFormattingAndSignedZeroDeduplication() {
        #expect(MPFRGoldenCorpusEmitter.swiftHex(0x0000_0000_0000_0000) == "0x0000_0000_0000_0000")
        #expect(MPFRGoldenCorpusEmitter.swiftHex(0x0000_0000_0000_0001) == "0x0000_0000_0000_0001")
        #expect(MPFRGoldenCorpusEmitter.swiftHex(0x8000_0000_0000_0000) == "0x8000_0000_0000_0000")
        #expect(MPFRGoldenCorpusEmitter.swiftHex(0x3FF0_0000_0000_0000) == "0x3FF0_0000_0000_0000")

        let deduped = MPFRGoldenCorpusEmitter.deduplicateDoubles([0.0, -0.0, 0.0, 1.0, -0.0, 1.0])
        #expect(deduped.map(\.bitPattern) == [(0.0).bitPattern, (-0.0).bitPattern, (1.0).bitPattern])
    }

    @Test("Disk round-trip emitGoldenCorpus writes single golden file and cleans legacy slices")
    func verifyDiskEmissionRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("mpfr-audit-emitter-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let staleFile = tempDir.appendingPathComponent("SIMDMPFRGoldenVectors+StaleLegacy.swift")
        try "// stale\n".write(to: staleFile, atomically: true, encoding: .utf8)

        try MPFRGoldenCorpusEmitter.emitGoldenCorpus(to: tempDir.path, scorecardsByOperationName: [:])

        let written = try FileManager.default.contentsOfDirectory(atPath: tempDir.path).sorted()
        #expect(written == [MPFRGoldenCorpusEmitter.goldenFileName])
        let content = try String(
            contentsOf: tempDir.appendingPathComponent(MPFRGoldenCorpusEmitter.goldenFileName),
            encoding: .utf8
        )
        #expect(!content.isEmpty)
    }

    @Test("MPFRRegimeWorstTracker captures top-K distinct regimes, upgrades within regime, and prunes below threshold")
    func verifyRegimeWorstTrackerDistinctRegimesAndThreshold() {
        var tracker = MPFRRegimeWorstTracker(capacity: 4, arity: 1)
        let inputs: [(Double, UInt64)] = [
            (0.0625, 1),  // exp -4
            (0.078125, 2),  // same regime bucket as 0.0625 -> should upgrade to ULP 2
            (1.0, 1),  // exp 0
            (16.0, 3),  // exp 4
            (-16.0, 1),  // neg exp 4 (distinct sign!)
            (256.0, 2),  // exp 8 -> should evict one of the ULP-1 regimes
            (4096.0, 4),  // exp 12 -> should evict the remaining ULP-1 regime
            (65_536.0, 1)  // below minThreshold (now 3) -> ignored
        ]
        for (val, ulp) in inputs {
            let bits = val.bitPattern
            tracker.record(ulp: ulp, regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits), b0: bits)
        }
        #expect(tracker.entries.count == 4)
        #expect(tracker.minThreshold == 3)
        let top = tracker.topBitPatterns(includingPrimary: [(4096.0).bitPattern])
        #expect(top.count == 4)
        #expect(top[0] == [(4096.0).bitPattern])
        #expect(top[1] == [(16.0).bitPattern])
        #expect(top.contains([(0.078125).bitPattern]))
        #expect(top.contains([(256.0).bitPattern]))
        #expect(!top.contains([(0.0625).bitPattern]))
    }
}
