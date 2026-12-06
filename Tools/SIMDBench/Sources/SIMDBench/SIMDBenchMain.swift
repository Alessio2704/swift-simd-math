import Dispatch
import Foundation
import SIMDBenchCore
import SwiftSIMDMathTestSupport

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#endif

@main
enum SIMDBenchMain {
    static func main() {
        let args = CommandLine.arguments
        let benchMode: SIMDBenchMode = args.contains("--divergent") ? .divergent : .coherent
        let isQuick = args.contains("--quick")
        let enforceThreshold = !args.contains("--no-fail")
        let isCI = ProcessInfo.processInfo.environment["CI"] != nil
        #if os(Linux)
            var minRatio = 0.70
        #else
            var minRatio = isCI ? 0.70 : 0.90
        #endif
        if let idx = args.firstIndex(of: "--min-ratio"), idx + 1 < args.count, let parsed = Double(args[idx + 1]) {
            minRatio = parsed
        }
        var retryBelow = minRatio
        if let idx = args.firstIndex(of: "--retry-below"), idx + 1 < args.count, let parsed = Double(args[idx + 1]) {
            retryBelow = parsed
        }

        let startNs = DispatchTime.now().uptimeNanoseconds
        let depth = isQuick ? "quick" : "full"
        #if canImport(Darwin)
            let targetDesc = "Apple <simd/simd.h>"
        #else
            let targetDesc = "SLEEF / NEON"
        #endif
        print("=== SwiftSIMDMath vs \(targetDesc) Head-to-Head Throughput Benchmark ===")
        print(
            "Mode: \(benchMode.rawValue) (\(depth)) | Threshold: >= \(String(format: "%.2fx", minRatio)) | Ops: \(SIMDOperationCategory.totalOperationCount)"
        )

        let outcomes = SIMDBenchRunner.runAll(mode: benchMode, isQuick: isQuick, retryBelowRatio: retryBelow)
        var passCount = 0
        var failLabels: [String] = []
        var minObserved = Double.infinity
        var maxObserved = 0.0
        var logSum = 0.0

        for item in outcomes {
            let passed = SIMDBenchParity.evaluateOutcome(item, minRatio: minRatio)
            if passed {
                passCount += 1
            } else {
                let reason = item.parityPassed ? String(format: "%.2fx", item.ratio) : "PARITY_FAIL"
                failLabels.append("\(item.label) (\(reason))")
            }
            minObserved = Swift.min(minObserved, item.ratio)
            maxObserved = Swift.max(maxObserved, item.ratio)
            logSum += Foundation.log(Swift.max(item.ratio, 1.0e-9))

            let status = passed ? "PASS" : "FAIL"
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

        let geomean = Foundation.exp(logSum / Double(Swift.max(outcomes.count, 1)))
        let elapsedSec = Double(DispatchTime.now().uptimeNanoseconds - startNs) / 1.0e9
        print(
            "\nSummary: \(passCount)/\(outcomes.count) passed"
                + " | min: \(String(format: "%.2fx", minObserved))"
                + " | geomean: \(String(format: "%.2fx", geomean))"
                + " | max: \(String(format: "%.2fx", maxObserved))"
                + " | elapsed: \(String(format: "%.2f", elapsedSec)) s"
        )
        if !failLabels.isEmpty {
            print("Below threshold: \(failLabels.joined(separator: ", "))")
            if enforceThreshold {
                #if canImport(Darwin)
                    Darwin.exit(1)
                #elseif canImport(Glibc)
                    Glibc.exit(1)
                #endif
            }
        }
    }

    private static func padRight(_ text: String, to width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }
}
