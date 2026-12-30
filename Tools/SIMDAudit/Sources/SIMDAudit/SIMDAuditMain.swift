import CMPFRBridge
import Dispatch
import Foundation
import SIMDAuditCore
import SwiftSIMDMathTestSupport

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(ucrt)
    import ucrt
#endif

// MARK: - Standalone Multi-Baseline Mathematical Certification Entrypoint

@main
enum SIMDAuditMain {
    private struct CLIOptions {
        let modeLabel: String
        let samplesPerOp: Int
        let emitGoldenDir: String?
        let opFilter: Set<String>
    }

    static func main() async throws {
        let options = Self.parseOptions(CommandLine.arguments)
        let mpfrVersion = String(cString: mpfr_ieee754_version())
        let totalOperationCount = SIMDOperationCategory.totalOperationCount
        let startNs = DispatchTime.now().uptimeNanoseconds
        let opsLabel: String
        if options.opFilter.isEmpty {
            opsLabel = "\(totalOperationCount)"
        } else {
            let names = options.opFilter.sorted().joined(separator: ", ")
            opsLabel = "\(options.opFilter.count)/\(totalOperationCount) (filter: \(names))"
        }
        print("=== SwiftSIMDMath Accuracy Certification (GNU MPFR \(mpfrVersion)) ===")
        print("Mode: \(options.modeLabel) | Samples/op: \(options.samplesPerOp) | Operations: \(opsLabel)")

        // Parallel certification across every SIMDOperationCategory
        var allPassed = true
        var orderedCards: [SIMDAuditOperationScorecard] = []
        orderedCards.reserveCapacity(options.opFilter.isEmpty ? totalOperationCount : options.opFilter.count)
        for category in SIMDOperationCategory.allCases {
            let categoryCards = await SIMDAuditExecutor.auditCategory(
                category, samplesPerOp: options.samplesPerOp, operationFilter: options.opFilter)
            orderedCards.append(contentsOf: categoryCards)
        }

        print("\n--- SwiftSIMDMath \(orderedCards.count)-Operation Accuracy Certification Scorecard ---")
        var totalEvaluations = 0
        for card in orderedCards {
            totalEvaluations += card.totalEvaluations
            if !card.passed { allPassed = false }
            Self.printScorecard(card)
        }

        if let outDir = options.emitGoldenDir {
            if try SIMDAuditGoldenCorpusEmitter.emitGoldenCorpusIfCertified(to: outDir, scorecards: orderedCards) {
                print("\nEmitted certified golden vectors to \(outDir)")
            } else {
                print("\nSkipped emitting golden vectors to \(outDir) because certification failed.")
            }
        }

        let elapsedSec = Double(DispatchTime.now().uptimeNanoseconds - startNs) / 1.0e9
        let summaryState = allPassed ? "ALL CERTIFIED PASS" : "CERTIFICATION FAILED"
        print(
            "\nSummary: \(summaryState) | Total evaluations: \(totalEvaluations)"
                + " across \(orderedCards.count) ops"
                + " in \(String(format: "%.2f", elapsedSec)) s"
        )
        if !allPassed { Self.exitFailure() }
    }

    private static func parseOptions(_ args: [String]) -> CLIOptions {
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
        let requestedOps = Self.parseOpArguments(args)
        let (opFilter, unknownOps) = SIMDAuditExecutor.resolveOperationFilter(requestedOps)
        if !unknownOps.isEmpty {
            print("Error: unknown --op operation(s): \(unknownOps.joined(separator: ", "))")
            Self.exitFailure()
        }
        if !opFilter.isEmpty, emitGoldenDir != nil {
            print("Error: --emit-golden cannot be combined with --op; full catalog certification is required.")
            Self.exitFailure()
        }
        let modeLabel = isExhaustive ? "exhaustive" : (isDeep ? "deep" : (isQuick ? "quick" : "full"))
        return CLIOptions(
            modeLabel: modeLabel,
            samplesPerOp: samplesPerOp,
            emitGoldenDir: emitGoldenDir,
            opFilter: opFilter
        )
    }

    private static func parseOpArguments(_ args: [String]) -> [String] {
        var requested: [String] = []
        var idx = 1
        while idx < args.count {
            if args[idx] == "--op" {
                guard idx + 1 < args.count, !args[idx + 1].hasPrefix("--") else {
                    print("Error: --op requires a non-empty operation name (or comma-separated list).")
                    Self.exitFailure()
                }
                let parts = args[idx + 1]
                    .split(separator: ",", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                guard !parts.isEmpty else {
                    print("Error: --op requires a non-empty operation name (or comma-separated list).")
                    Self.exitFailure()
                }
                requested.append(contentsOf: parts)
                idx += 2
            } else {
                idx += 1
            }
        }
        return requested
    }

    private static func printScorecard(_ card: SIMDAuditOperationScorecard) {
        let status = card.passed ? "PASS" : "FAIL"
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
        if !card.passed, !card.failingRegimes.isEmpty {
            print("  top failing regimes (\(card.failingRegimes.count)):")
            for (idx, regime) in card.failingRegimes.enumerated() {
                print("    #\(idx + 1) ULP: \(Self.padLeft("\(regime.ulp)", to: 6)) | \(regime.inputDescription)")
            }
        }
    }

    private static func exitFailure() -> Never {
        #if canImport(Darwin)
            Darwin.exit(1)
        #elseif canImport(Glibc)
            Glibc.exit(1)
        #elseif canImport(ucrt)
            ucrt.exit(1)
        #endif
    }

    private static func padRight(_ text: String, to width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }

    private static func padLeft(_ text: String, to width: Int) -> String {
        text.count >= width ? text : String(repeating: " ", count: width - text.count) + text
    }
}
