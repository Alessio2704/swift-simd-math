import CMPFRBridge
import Dispatch
import Foundation
import MPFRAuditCore
import SwiftSIMDMathTestSupport

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(ucrt)
    import ucrt
#endif

// MARK: - Standalone GNU MPFR Mathematical Certification Entrypoint

@main
enum MPFRAuditMain {
    static func main() async throws {
        let args = CommandLine.arguments
        let isQuick = args.contains("--quick")
        let isDeep = args.contains("--deep")
        let isExhaustive = args.contains("--exhaustive")
        var samplesPerOp = isExhaustive ? 10_000_000 : (isDeep ? 1_000_000 : (isQuick ? 10_000 : 100_000))
        if let idx = args.firstIndex(of: "--samples"), idx + 1 < args.count, let parsed = Int(args[idx + 1]) {
            samplesPerOp = Swift.max(64, parsed)
        }
        var emitGoldenDir: String?
        if let idx = args.firstIndex(of: "--emit-golden"), idx + 1 < args.count {
            emitGoldenDir = args[idx + 1]
        }

        let mpfrVersion = String(cString: mpfr_ieee754_version())
        let totalOperationCount = SIMDOperationCategory.totalOperationCount
        let startNs = DispatchTime.now().uptimeNanoseconds
        let modeLabel = isExhaustive ? "exhaustive" : (isDeep ? "deep" : (isQuick ? "quick" : "full"))
        print("=== SwiftSIMDMath GNU MPFR \(mpfrVersion) IEEE-754 Binary64 Certification ===")
        print("Mode: \(modeLabel) | Samples/op: \(samplesPerOp) | Operations: \(totalOperationCount)")

        // Parallel certification across every SIMDOperationCategory
        var allPassed = true
        var orderedCards: [MPFRAuditOperationScorecard] = []
        orderedCards.reserveCapacity(totalOperationCount)
        for category in SIMDOperationCategory.allCases {
            let categoryCards = await MPFRAuditExecutor.auditCategory(category, samplesPerOp: samplesPerOp)
            orderedCards.append(contentsOf: categoryCards)
        }

        print("\n--- SwiftSIMDMath \(orderedCards.count)-Operation GNU MPFR ULP Certification Scorecard ---")
        var totalEvaluations = 0
        for card in orderedCards {
            totalEvaluations += card.totalEvaluations
            let status = card.passed ? "PASS" : "FAIL"
            if !card.passed { allPassed = false }
            let pct = String(format: "%6.2f%%", card.exactRoundedPercent)
            let oracleTag = Self.padRight(card.qualityBaseline.displayTag, to: 5)
            print(
                "[\(status)] \(Self.padRight(card.operationName, to: 26))"
                    + " | \(oracleTag)"
                    + " | evals: \(Self.padLeft("\(card.totalEvaluations)", to: 7))"
                    + " | maxULP: \(Self.padLeft("\(card.observedMaxULP)", to: 4))"
                    + " (<= \(Self.padLeft("\(card.contractMaxULP)", to: 4)))"
                    + " | 0-ULP: \(pct) | wErr: \(card.crossWidthMismatchCount)"
                    + " | spErr: \(card.specialValueMismatchCount) | worst: \(card.worstInputDescription)"
            )
        }

        if let outDir = emitGoldenDir {
            if try MPFRGoldenCorpusEmitter.emitGoldenCorpusIfCertified(to: outDir, scorecards: orderedCards) {
                print("\nEmitted MPFR-certified golden vectors to \(outDir)")
            } else {
                print("\nSkipped emitting golden vectors to \(outDir) because certification failed.")
            }
        }

        let elapsedSec = Double(DispatchTime.now().uptimeNanoseconds - startNs) / 1.0e9
        let summaryState = allPassed ? "ALL CERTIFIED PASS" : "CERTIFICATION FAILED"
        print(
            "\nSummary: \(summaryState) | Total MPFR evaluations: \(totalEvaluations)"
                + " across \(orderedCards.count) ops"
                + " in \(String(format: "%.2f", elapsedSec)) s"
        )
        if !allPassed {
            #if canImport(Darwin)
                Darwin.exit(1)
            #elseif canImport(Glibc)
                Glibc.exit(1)
            #elseif canImport(ucrt)
                ucrt.exit(1)
            #endif
        }
    }

    private static func padRight(_ text: String, to width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }

    private static func padLeft(_ text: String, to width: Int) -> String {
        text.count >= width ? text : String(repeating: " ", count: width - text.count) + text
    }
}
