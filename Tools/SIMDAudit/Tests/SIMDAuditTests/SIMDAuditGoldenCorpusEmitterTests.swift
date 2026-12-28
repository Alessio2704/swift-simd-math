import Foundation
import SIMDAuditCore
import SwiftSIMDMathTestSupport
import Testing

@Suite("SIMDAuditGoldenCorpusEmitter: Completeness, Single-File Layout & Formatting")
struct SIMDAuditGoldenCorpusEmitterTests {
    @Test("All operation categories are emitted 1-to-1 into a single file with zero drops or duplicates")
    func verifyAllCategoriesEmittedCompletely() async {
        var scorecardsByName: [String: SIMDAuditOperationScorecard] = [:]
        for category in SIMDOperationCategory.allCases {
            let cards = await SIMDAuditExecutor.auditCategory(category, samplesPerOp: 128)
            for card in cards { scorecardsByName[card.operationName] = card }
        }

        let contents = SIMDAuditGoldenCorpusEmitter.renderGoldenFile(scorecardsByOperationName: scorecardsByName)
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
        #expect(SIMDAuditGoldenCorpusEmitter.swiftHex(0x0000_0000_0000_0000) == "0x0000_0000_0000_0000")
        #expect(SIMDAuditGoldenCorpusEmitter.swiftHex(0x0000_0000_0000_0001) == "0x0000_0000_0000_0001")
        #expect(SIMDAuditGoldenCorpusEmitter.swiftHex(0x8000_0000_0000_0000) == "0x8000_0000_0000_0000")
        #expect(SIMDAuditGoldenCorpusEmitter.swiftHex(0x3FF0_0000_0000_0000) == "0x3FF0_0000_0000_0000")

        let deduped = SIMDAuditGoldenCorpusEmitter.deduplicateDoubles([0.0, -0.0, 0.0, 1.0, -0.0, 1.0])
        #expect(deduped.map(\.bitPattern) == [(0.0).bitPattern, (-0.0).bitPattern, (1.0).bitPattern])
    }

    @Test("Disk round-trip emitGoldenCorpus writes single golden file and cleans legacy slices")
    func verifyDiskEmissionRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("simd-audit-emitter-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let staleFile = tempDir.appendingPathComponent("SIMDMPFRGoldenVectors+StaleLegacy.swift")
        try "// stale\n".write(to: staleFile, atomically: true, encoding: .utf8)

        try SIMDAuditGoldenCorpusEmitter.emitGoldenCorpus(to: tempDir.path, scorecardsByOperationName: [:])

        let written = try FileManager.default.contentsOfDirectory(atPath: tempDir.path).sorted()
        #expect(written == [SIMDAuditGoldenCorpusEmitter.goldenFileName])
        let content = try String(
            contentsOf: tempDir.appendingPathComponent(SIMDAuditGoldenCorpusEmitter.goldenFileName),
            encoding: .utf8
        )
        #expect(!content.isEmpty)
    }

    @Test(
        "SIMDAuditRegimeWorstTracker captures top-K distinct regimes, upgrades within regime, and prunes below threshold"
    )
    func verifyRegimeWorstTrackerDistinctRegimesAndThreshold() {
        var tracker = SIMDAuditRegimeWorstTracker(capacity: 4, arity: 1)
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
            tracker.record(ulp: ulp, regimeKey: SIMDAuditRegimeWorstTracker.unaryRegimeKey(bits), b0: bits)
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

    @Test("emitGoldenCorpusIfCertified emits golden vectors when all scorecards pass")
    func verifyCertifiedEmissionWhenAllPass() async throws {
        let passingExp = await Self.makeScorecard(operationName: "exp", ulpDrift: 1, maxULP: 2)
        let passingSin = await Self.makeScorecard(operationName: "sin", ulpDrift: 0, maxULP: 2)
        #expect(passingExp.passed && passingSin.passed)

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("simd-audit-certified-pass-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let emitted = try SIMDAuditGoldenCorpusEmitter.emitGoldenCorpusIfCertified(
            to: tempDir.path,
            scorecards: [passingExp, passingSin]
        )
        #expect(emitted)

        let goldenURL = tempDir.appendingPathComponent(SIMDAuditGoldenCorpusEmitter.goldenFileName)
        #expect(FileManager.default.fileExists(atPath: goldenURL.path))
        let content = try String(contentsOf: goldenURL, encoding: .utf8)
        #expect(content.contains("label: \"worst-0\""))
        #expect(content.contains(SIMDAuditGoldenCorpusEmitter.swiftHex((2.0).bitPattern)))
    }

    @Test("emitGoldenCorpusIfCertified refuses to emit when any scorecard fails or scorecards are empty")
    func verifyCertifiedEmissionSkippedWhenAnyFailsOrEmpty() async throws {
        let passingCard = await Self.makeScorecard(operationName: "exp", ulpDrift: 1, maxULP: 2)
        let failingCard = await Self.makeScorecard(operationName: "sin", ulpDrift: 3, maxULP: 2)
        #expect(passingCard.passed && !failingCard.passed)

        // 1. Empty directory stays empty when a scorecard fails.
        let emptyDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("simd-audit-certified-fail-empty-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: emptyDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: emptyDir) }

        let emittedOnFail = try SIMDAuditGoldenCorpusEmitter.emitGoldenCorpusIfCertified(
            to: emptyDir.path,
            scorecards: [passingCard, failingCard]
        )
        #expect(!emittedOnFail)
        #expect(try FileManager.default.contentsOfDirectory(atPath: emptyDir.path).isEmpty)

        // 2. Existing golden file and legacy slices remain untouched when a scorecard fails.
        let populatedDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("simd-audit-certified-fail-pop-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: populatedDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: populatedDir) }

        let existingGoldenURL = populatedDir.appendingPathComponent(SIMDAuditGoldenCorpusEmitter.goldenFileName)
        let existingSliceURL = populatedDir.appendingPathComponent("SIMDMPFRGoldenVectors+Legacy.swift")
        let sentinelContent = "// existing certified corpus\n"
        let sliceContent = "// legacy slice\n"
        try sentinelContent.write(to: existingGoldenURL, atomically: true, encoding: .utf8)
        try sliceContent.write(to: existingSliceURL, atomically: true, encoding: .utf8)

        let emittedOverExisting = try SIMDAuditGoldenCorpusEmitter.emitGoldenCorpusIfCertified(
            to: populatedDir.path,
            scorecards: [passingCard, failingCard]
        )
        #expect(!emittedOverExisting)
        #expect(try String(contentsOf: existingGoldenURL, encoding: .utf8) == sentinelContent)
        #expect(try String(contentsOf: existingSliceURL, encoding: .utf8) == sliceContent)

        // 3. Empty scorecards list refuses to emit.
        let emittedOnEmpty = try SIMDAuditGoldenCorpusEmitter.emitGoldenCorpusIfCertified(
            to: emptyDir.path,
            scorecards: []
        )
        #expect(!emittedOnEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: emptyDir.path).isEmpty)
    }

    private static func makeScorecard(
        operationName: String,
        ulpDrift: Int,
        maxULP: UInt64
    ) async -> SIMDAuditOperationScorecard {
        let profile = SIMDUnaryAuditProfile(
            maxULP: maxULP,
            referenceEvaluator: { $0 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let perturb: @Sendable (Double) -> Double = { value in
            guard value == 2.0 else { return value }
            var out = value
            for _ in 0..<ulpDrift { out = out.nextUp }
            return out
        }
        return await SIMDAuditExecutor.auditWithEvaluators(
            operationName: operationName,
            items: [1.0, 2.0, 4.0],
            profile: profile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: perturb,
                eval2: { vec in SIMD2(perturb(vec[0]), perturb(vec[1])) },
                eval4: { vec in SIMD4((0..<4).map { perturb(vec[$0]) }) },
                eval8: { vec in SIMD8((0..<8).map { perturb(vec[$0]) }) }
            )
        )
    }
}
