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
        let options = SIMDBenchCLIOptions.parse(arguments: CommandLine.arguments)
        let startNs = DispatchTime.now().uptimeNanoseconds
        Self.printBanner(options: options)

        let retryPolicy = options.makeRetryPolicy()
        var entries = Self.runInitialSweep(mode: options.mode, policy: retryPolicy)
        let retrySummary = SIMDBenchDeferredRetry.execute(
            entries: &entries,
            policy: retryPolicy,
            rerun: { width, operation in SIMDBenchRunner.runBenchmark(operation, width: width, mode: options.mode) },
            onEvent: { event in Self.handleRetryEvent(event) }
        )
        let elapsedSec = Double(DispatchTime.now().uptimeNanoseconds - startNs) / 1.0e9
        let failed = Self.printSummary(
            entries: entries,
            options: options,
            policy: retryPolicy,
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

    private static func printBanner(options: SIMDBenchCLIOptions) {
        #if canImport(Darwin)
            let targetDesc = "Apple <simd/simd.h>"
        #elseif arch(x86_64)
            let targetDesc = "SLEEF / AVX2"
        #else
            let targetDesc = "SLEEF / NEON"
        #endif
        let scalarOpsCount = SIMDBenchRunner.scalarOnlyOperations().count
        let widthCount = SIMDVectorWidth.allCases.count
        let widthList = SIMDVectorWidth.allCases.map { "\($0.laneCount)" }.joined(separator: ", ")
        let totalExpected = scalarOpsCount + SIMDOperationCategory.totalOperationCount * widthCount
        print("=== SwiftSIMDMath vs \(targetDesc) / Scalar-Native Head-to-Head Throughput Benchmark ===")
        print(
            "Mode: \(options.mode.rawValue) | Widths: Double(\(scalarOpsCount)), \(widthList)"
                + " | Threshold: >= \(String(format: "%.2fx", options.minRatio))"
                + " (trivial >= \(String(format: "%.2fx", options.effectiveTrivialMinRatio)),"
                + " scalar-scaling >= \(String(format: "%.2fx", options.scalingMinRatio)))"
                + " | Evals: \(totalExpected)"
        )
    }

    private static func runInitialSweep(
        mode: SIMDBenchMode,
        policy: SIMDBenchDeferredRetryPolicy
    ) -> [SIMDBenchSweepEntry] {
        var entries: [SIMDBenchSweepEntry] = []
        let scalarOps = SIMDBenchRunner.scalarOnlyOperations()
        entries.reserveCapacity(
            scalarOps.count + SIMDOperationCategory.totalOperationCount * SIMDVectorWidth.allCases.count
        )

        if !scalarOps.isEmpty {
            print("\n--- Width: Double (scalar-only baselines) ---")
            let outcomes = SIMDBenchRunner.runScalarBaselines(mode: mode)
            Self.recordSweepSection(
                width: .scalar,
                operations: scalarOps,
                outcomes: outcomes,
                policy: policy,
                entries: &entries
            )
        }

        for width in SIMDVectorWidth.allCases {
            print("\n--- Width: \(width.swiftTypeName) ---")
            let outcomes = SIMDBenchRunner.runAll(mode: mode, width: width)
            Self.recordSweepSection(
                width: .vector(width),
                operations: SIMDOperation.allCases,
                outcomes: outcomes,
                policy: policy,
                entries: &entries
            )
        }

        return entries
    }

    private static func padRight(_ text: String, to width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }
}

extension SIMDBenchMain {
    private static func recordSweepSection(
        width: SIMDEvaluationWidth,
        operations: [SIMDOperation],
        outcomes: [SIMDBenchmarkOutcome],
        policy: SIMDBenchDeferredRetryPolicy,
        entries: inout [SIMDBenchSweepEntry]
    ) {
        var widthPass = 0
        var widthQueued = 0

        for (operation, item) in zip(operations, outcomes) {
            entries.append(SIMDBenchSweepEntry(width: width, operation: operation, outcome: item))
            let status = SIMDBenchParity.initialStatus(for: item, operation: operation, policy: policy)
            let queuedForRetry = SIMDBenchDeferredRetry.shouldRetry(item, operation: operation, policy: policy)
            if status == .passed || status == .warned { widthPass += 1 }
            if queuedForRetry { widthQueued += 1 }

            let label = Self.padRight(item.label, to: 10)
            let baseRaw = item.comparisonKind == .scalarScaling ? "Scale" : item.baseline.rawValue
            let baseTag = Self.padRight(baseRaw, to: 5)
            let swiftStr = String(format: "%8.2f", item.swiftMOps)
            let baseStr = String(format: "%8.2f", item.baselineMOps)
            let ratioStr = String(format: "%.2fx", item.ratio)
            let ulpStr = Self.padRight("\(item.maxInitULP)", to: 2)
            print(
                "BENCHMARK [\(label)] | Base: \(baseTag) | Swift: \(swiftStr) M ops/s"
                    + " | Ref: \(baseStr) M ops/s | Ratio: \(ratioStr) | ULP: \(ulpStr) | [\(status.rawValue)]"
            )
        }

        let queuedNote = widthQueued > 0 ? " (\(widthQueued) queued for deferred retry)" : ""
        print("Width \(width.swiftTypeName): \(widthPass)/\(outcomes.count) passed\(queuedNote)")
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
            let baseRaw =
                attempt.candidate.comparisonKind == .scalarScaling ? "Scale" : attempt.candidate.baseline.rawValue
            let baseTag = Self.padRight(baseRaw, to: 5)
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

    private static func printSummary(
        entries: [SIMDBenchSweepEntry],
        options: SIMDBenchCLIOptions,
        policy: SIMDBenchDeferredRetryPolicy,
        retrySummary: SIMDBenchDeferredRetrySummary,
        elapsedSec: Double
    ) -> Bool {
        let evaluation = SIMDBenchSweepEvaluation.evaluate(entries: entries, policy: policy)
        var failLabels: [String] = []
        var warnLabels: [String] = []

        for (entry, status) in zip(entries, evaluation.statuses) {
            let item = entry.outcome
            switch status {
            case .passed:
                break

            case .warned:
                warnLabels.append(
                    "\(entry.width.swiftTypeName):\(item.label) (\(String(format: "%.2fx", item.ratio)))"
                )

            case .failed, .parityFailed, .retryQueued:
                failLabels.append("\(entry.width.swiftTypeName):\(item.label) (\(Self.failureReason(for: item)))")
            }
        }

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
        let statsNote =
            if let ext = evaluation.externalStats {
                " | min: \(String(format: "%.2fx", ext.minRatio))"
                    + " | geomean: \(String(format: "%.2fx", ext.geomeanRatio))"
                    + " | max: \(String(format: "%.2fx", ext.maxRatio))"
            } else {
                ""
            }
        print(
            "\nSummary: \(evaluation.passedCount)/\(entries.count) passed"
                + statsNote
                + retryNote
                + " | elapsed: \(String(format: "%.2f", elapsedSec)) s"
        )
        if let scaling = evaluation.scalingStats {
            print(
                "Scaling (\(scaling.count) evals): min: \(String(format: "%.2fx", scaling.minRatio))"
                    + " | geomean: \(String(format: "%.2fx", scaling.geomeanRatio))"
                    + " | max: \(String(format: "%.2fx", scaling.maxRatio))"
            )
        }
        if !warnLabels.isEmpty {
            print(
                "Low headroom (< \(String(format: "%.2fx", options.warnRatio)), non-trivial): "
                    + warnLabels.joined(separator: ", ")
            )
        }
        if !failLabels.isEmpty {
            print("Below threshold: \(failLabels.joined(separator: ", "))")
        }
        return evaluation.failed
    }

    private static func failureReason(for item: SIMDBenchmarkOutcome) -> String {
        if !item.parityPassed { return "PARITY_FAIL" }
        if !item.hasValidTimings { return "INVALID_TIMING" }
        return String(format: "%.2fx", item.ratio)
    }
}
