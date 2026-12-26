import Dispatch
import Foundation
import SIMDBenchCore
import SwiftSIMDMathTestSupport
import _SIMDTesting

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(ucrt)
    import ucrt
#endif

@main
enum SIMDBenchMain {
    static func main() {
        let args = CommandLine.arguments
        let benchMode: SIMDBenchMode = args.contains("--divergent") ? .divergent : .coherent
        var minRatio = SIMDBenchRunner.defaultMinRatio
        if let idx = args.firstIndex(of: "--min-ratio"), idx + 1 < args.count, let parsed = Double(args[idx + 1]) {
            minRatio = parsed
        }
        var trivialMinRatio = SIMDBenchRunner.defaultTrivialMinRatio
        if let idx = args.firstIndex(of: "--trivial-min-ratio"),
            idx + 1 < args.count,
            let parsed = Double(args[idx + 1])
        {
            trivialMinRatio = parsed
        }
        var warnRatio = SIMDBenchRunner.defaultWarnRatio
        if let idx = args.firstIndex(of: "--warn-ratio"), idx + 1 < args.count, let parsed = Double(args[idx + 1]) {
            warnRatio = parsed
        }

        let startNs = DispatchTime.now().uptimeNanoseconds
        Self.printBanner(mode: benchMode, minRatio: minRatio, trivialMinRatio: trivialMinRatio)

        let retryPolicy = SIMDBenchDeferredRetryPolicy(
            minRatio: minRatio, trivialMinRatio: trivialMinRatio, warnRatio: warnRatio
        )
        var entries = Self.runInitialSweep(mode: benchMode, policy: retryPolicy)
        let retrySummary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: retryPolicy,
            rerun: { width, operation in SIMDBenchRunner.runBenchmark(operation, width: width, mode: benchMode) },
            onEvent: { event in Self.handleRetryEvent(event) }
        )
        let elapsedSec = Double(DispatchTime.now().uptimeNanoseconds - startNs) / 1.0e9
        let failed = Self.printSummary(
            entries: entries,
            minRatio: minRatio,
            trivialMinRatio: trivialMinRatio,
            warnRatio: warnRatio,
            retrySummary: retrySummary,
            elapsedSec: elapsedSec
        )

        if failed {
            #if canImport(Darwin)
                Darwin.exit(1)
            #elseif canImport(Glibc)
                Glibc.exit(1)
            #elseif canImport(ucrt)
                ucrt.exit(1)
            #endif
        }
    }

    private static func printBanner(mode: SIMDBenchMode, minRatio: Double, trivialMinRatio: Double) {
        #if canImport(Darwin)
            let targetDesc = "Apple <simd/simd.h>"
        #elseif arch(x86_64)
            let targetDesc = "SLEEF / AVX2"
        #else
            let targetDesc = "SLEEF / NEON"
        #endif
        let widthCount = SIMDVectorWidth.allCases.count
        let widthList = SIMDVectorWidth.allCases.map { "\($0.laneCount)" }.joined(separator: ", ")
        let totalExpected = SIMDOperationCategory.totalOperationCount * widthCount
        let effectiveTrivial = Swift.min(minRatio, trivialMinRatio)
        print("=== SwiftSIMDMath vs \(targetDesc) Head-to-Head Throughput Benchmark ===")
        print(
            "Mode: \(mode.rawValue) | Widths: \(widthList)"
                + " | Threshold: >= \(String(format: "%.2fx", minRatio))"
                + " (trivial >= \(String(format: "%.2fx", effectiveTrivial)))"
                + " | Evals: \(totalExpected) (\(SIMDOperationCategory.totalOperationCount) ops x \(widthCount))"
        )
    }

    private static func runInitialSweep(
        mode: SIMDBenchMode,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> [SIMDBenchSweepEntry] {
        var entries: [SIMDBenchSweepEntry] = []
        entries.reserveCapacity(SIMDOperationCategory.totalOperationCount * SIMDVectorWidth.allCases.count)
        let trivialMinRatio = policy.trivialMinRatio ?? SIMDBenchRunner.defaultTrivialMinRatio

        for width in SIMDVectorWidth.allCases {
            print("\n--- Width: \(width.swiftTypeName) ---")
            let outcomes = SIMDBenchRunner.runAll(mode: mode, width: width)
            var widthPass = 0
            var widthQueued = 0

            for (operation, item) in zip(SIMDOperation.allCases, outcomes) {
                entries.append(SIMDBenchSweepEntry(width: width, operation: operation, outcome: item))
                let opMinRatio = SIMDBenchParity.effectiveMinRatio(
                    for: operation, minRatio: policy.minRatio, trivialMinRatio: trivialMinRatio
                )
                let passed = SIMDBenchParity.evaluateOutcome(item, minRatio: opMinRatio)
                let isWarn =
                    if let warnRatio = policy.warnRatio {
                        SIMDBenchParity.isLowHeadroom(
                            item, operation: operation, minRatio: opMinRatio, warnRatio: warnRatio
                        )
                    } else {
                        false
                    }
                let queuedForRetry = SIMDBenchDeferredRetry.shouldRetry(item, operation: operation, policy: policy)
                if passed {
                    widthPass += 1
                }
                if queuedForRetry {
                    widthQueued += 1
                }

                let status = passed ? (isWarn ? "WARN" : "PASS") : (queuedForRetry ? "RETRY" : "FAIL")
                let label = Self.padRight(item.label, to: 10)
                let baseTag = Self.padRight(item.baseline.rawValue, to: 5)
                let swiftStr = String(format: "%8.2f", item.swiftMOps)
                let baseStr = String(format: "%8.2f", item.baselineMOps)
                let ratioStr = String(format: "%.2fx", item.ratio)
                let ulpStr = Self.padRight("\(item.maxInitULP)", to: 2)
                print(
                    "BENCHMARK [\(label)] | Base: \(baseTag) | Swift: \(swiftStr) M ops/s"
                        + " | Ref: \(baseStr) M ops/s | Ratio: \(ratioStr) | ULP: \(ulpStr) | [\(status)]"
                )
            }

            let queuedNote = widthQueued > 0 ? " (\(widthQueued) queued for deferred retry)" : ""
            print("Width \(width.swiftTypeName): \(widthPass)/\(outcomes.count) passed\(queuedNote)")
        }

        return entries
    }

    private static func handleRetryEvent(_ event: SIMDBenchDeferredRetryEvent) {
        switch event {
        case let .passStarted(pass, maxPasses, pendingCount, cooldownMilliseconds):
            let opNoun = pendingCount == 1 ? "op" : "ops"
            print(
                "\n--- Deferred Retry Pass \(pass)/\(maxPasses)"
                    + " (\(pendingCount) \(opNoun) queued,"
                    + " after \(cooldownMilliseconds) ms cooldown) ---"
            )

        case let .attemptFinished(attempt):
            let target = Self.padRight("\(attempt.width.swiftTypeName):\(attempt.operation.rawValue)", to: 30)
            let baseTag = Self.padRight(attempt.candidate.baseline.rawValue, to: 5)
            let swiftStr = String(format: "%8.2f", attempt.candidate.swiftMOps)
            let baseStr = String(format: "%8.2f", attempt.candidate.baselineMOps)
            let prevStr = String(format: "%.2fx", attempt.previous.ratio)
            let candStr = String(format: "%.2fx", attempt.candidate.ratio)
            let medianStr = String(format: "%.2fx", attempt.updated.ratio)
            let ulpStr = Self.padRight("\(attempt.candidate.maxInitULP)", to: 2)
            print(
                "RETRY [\(target)] | Base: \(baseTag) | Swift: \(swiftStr) M ops/s"
                    + " | Ref: \(baseStr) M ops/s | Ratio: \(prevStr) -> \(candStr) (median: \(medianStr))"
                    + " | ULP: \(ulpStr) | [\(attempt.status.rawValue)]"
            )

        case let .passFinished(pass, maxPasses, recoveredCount, attemptedCount):
            print("Deferred retry pass \(pass)/\(maxPasses): \(recoveredCount)/\(attemptedCount) recovered")
        }
    }

    private static func padRight(_ text: String, to width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }
}

extension SIMDBenchMain {
    private static func printSummary(
        entries: [SIMDBenchSweepEntry],
        minRatio: Double,
        trivialMinRatio: Double,
        warnRatio: Double,
        retrySummary: SIMDBenchDeferredRetrySummary,
        elapsedSec: Double
    ) -> Bool {
        var totalPass = 0
        var failLabels: [String] = []
        var warnLabels: [String] = []
        var minObserved = Double.infinity
        var maxObserved = 0.0
        var logSum = 0.0

        for entry in entries {
            let item = entry.outcome
            let opMinRatio = SIMDBenchParity.effectiveMinRatio(
                for: entry.operation, minRatio: minRatio, trivialMinRatio: trivialMinRatio
            )
            if SIMDBenchParity.evaluateOutcome(item, minRatio: opMinRatio) {
                totalPass += 1
                if SIMDBenchParity.isLowHeadroom(
                    item, operation: entry.operation, minRatio: opMinRatio, warnRatio: warnRatio
                ) {
                    warnLabels.append(
                        "\(entry.width.swiftTypeName):\(item.label) (\(String(format: "%.2fx", item.ratio)))"
                    )
                }
            } else {
                failLabels.append("\(entry.width.swiftTypeName):\(item.label) (\(Self.failureReason(for: item)))")
            }
            minObserved = Swift.min(minObserved, item.ratio)
            maxObserved = Swift.max(maxObserved, item.ratio)
            logSum += Foundation.log(Swift.max(item.ratio, 1.0e-9))
        }

        let geomean = Foundation.exp(logSum / Double(Swift.max(entries.count, 1)))
        var retryParts: [String] = []
        if retrySummary.retriedCount > 0 {
            retryParts.append("retried: \(retrySummary.retriedCount) (\(retrySummary.recoveredCount) recovered)")
        }
        if retrySummary.warnRetriedCount > 0 {
            retryParts.append(
                "warn-retried: \(retrySummary.warnRetriedCount) (\(retrySummary.warnClearedCount) cleared)"
            )
        }
        let retryNote = retryParts.isEmpty ? "" : " | " + retryParts.joined(separator: " | ")
        print(
            "\nSummary: \(totalPass)/\(entries.count) passed"
                + " | min: \(String(format: "%.2fx", minObserved))"
                + " | geomean: \(String(format: "%.2fx", geomean))"
                + " | max: \(String(format: "%.2fx", maxObserved))"
                + retryNote
                + " | elapsed: \(String(format: "%.2f", elapsedSec)) s"
        )
        if !warnLabels.isEmpty {
            print(
                "Low headroom (< \(String(format: "%.2fx", warnRatio)), non-trivial): "
                    + warnLabels.joined(separator: ", ")
            )
        }
        if !failLabels.isEmpty {
            print("Below threshold: \(failLabels.joined(separator: ", "))")
            return true
        }
        return false
    }

    private static func failureReason(for item: SIMDBenchmarkOutcome) -> String {
        if !item.parityPassed { return "PARITY_FAIL" }
        if !item.hasValidTimings { return "INVALID_TIMING" }
        return String(format: "%.2fx", item.ratio)
    }
}
