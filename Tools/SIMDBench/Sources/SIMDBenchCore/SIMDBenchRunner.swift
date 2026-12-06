import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#else
    import Dispatch
#endif

#if os(Linux)
    import CSLEEFBridge
#endif

public enum SIMDBenchRunner: Sendable {
    static let minBenchmarkIterations = 100_000
    static let expInput = SIMD8<Double>(-8.5, -3.2, -0.7, 0.1, 0.9, 2.4, 5.1, 11.3)
    static let logInput = SIMD8<Double>(0.01, 0.3, 0.9, 1.3, 1.7, 4.2, 18.5, 250.0)
    static let trigInput = SIMD8<Double>(-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5)
    static let unitTurns = SIMD8<Double>(0.05, 0.18, 0.31, 0.44, 0.57, 0.69, 0.82, 0.94)
    static let powBase = SIMD8<Double>(0.25, 0.7, 1.3, 2.1, 3.5, 5.0, 8.2, 14.0)
    static let powExp = SIMD8<Double>(-2.3, -0.5, 0.25, 0.5, 1.5, 2.0, 2.5, 3.0)
    static let minMaxB = SIMD8<Double>(-4.0, 1.0, -1.0, 0.5, -0.5, 3.0, -2.0, 8.0)
    static let unitSigned = SIMD8<Double>(-0.92, -0.63, -0.31, -0.08, 0.12, 0.37, 0.68, 0.91)
    static let acoshInput = SIMD8<Double>(1.05, 1.3, 1.8, 2.7, 4.5, 9.2, 24.0, 110.0)
    static let erfInput = SIMD8<Double>(-2.6, -1.3, -0.5, -0.1, 0.2, 0.6, 1.4, 2.9)
    static let gammaInput = SIMD8<Double>(0.7, 1.2, 1.8, 2.6, 3.9, 5.4, 7.2, 12.5)

    @inline(never)
    static func medianTimingPair(_ samples: [(Double, Double)]) -> (Double, Double) {
        let ordered = samples.sorted { ($0.1 / $0.0) < ($1.1 / $1.0) }
        return ordered[ordered.count / 2]
    }

    @inline(__always)
    static func threadCPUTimeNanoseconds() -> UInt64 {
        #if canImport(Darwin)
            return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        #elseif canImport(Glibc)
            var ts = timespec()
            _ = clock_gettime(clockid_t(CLOCK_THREAD_CPUTIME_ID), &ts)
            return UInt64(ts.tv_sec) &* 1_000_000_000 &+ UInt64(ts.tv_nsec)
        #else
            return DispatchTime.now().uptimeNanoseconds
        #endif
    }

    @inline(__always)
    static func measureSwift(
        iters: Int,
        initV: SIMD8<Double>,
        body: (SIMD8<Double>) -> SIMD8<Double>
    ) -> (SIMD8<Double>, SIMD8<Double>, Double) {
        let initResult = body(initV)
        let delta = SIMD8<Double>(repeating: 1.0e-9)
        var cur = initV
        var accum = SIMD8<Double>.zero
        let start = threadCPUTimeNanoseconds()
        for _ in 0..<iters {
            accum += body(cur)
            cur += delta
        }
        let end = threadCPUTimeNanoseconds()
        let elapsed = end > start ? Double(end - start) / 1.0e9 : 1.0e-9
        return (initResult, accum, elapsed)
    }

    #if canImport(simd)
        @inline(__always)
        static func runComparison(
            label: String,
            baseline: SIMDBaselineKind = .appleSIMD,
            iters: Int,
            isQuick: Bool,
            initV: SIMD8<Double>,
            maxInitULP: UInt64 = 16,
            maxInitAbsTol: Double = 0.0,
            swift: (SIMD8<Double>) -> SIMD8<Double>,
            apple: (SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5

            let (swiftInit, _, _) = measureSwift(iters: warmup, initV: initV, body: swift)
            let (appleInit, _, _) = measureSwift(iters: warmup, initV: initV, body: apple)

            var pairedSamples: [(Double, Double)] = []
            pairedSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            var appleAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwift(iters: effectiveIters, initV: initV, body: swift)
                let (_, aa, appleS) = measureSwift(iters: effectiveIters, initV: initV, body: apple)
                swiftAcc += sa
                appleAcc += aa
                pairedSamples.append((ss, appleS))
            }

            return SIMDBenchParity.buildOutcome(
                label: label,
                baseline: baseline,
                iters: iters,
                effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit,
                    refInit: appleInit,
                    swiftAcc: swiftAcc,
                    refAcc: appleAcc
                ),
                timings: medianTimingPair(pairedSamples),
                maxInitULP: maxInitULP,
                maxInitAbsTol: maxInitAbsTol
            )
        }
    #endif

    #if os(Linux)
        @inline(__always)
        static func runComparison(
            label: String,
            baseline: SIMDBaselineKind,
            iters: Int,
            isQuick: Bool,
            initV: SIMD8<Double>,
            maxInitULP: UInt64 = 16,
            maxInitAbsTol: Double = 0.0,
            swift: (SIMD8<Double>) -> SIMD8<Double>,
            cLoop: (Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5

            let (swiftInit, _, _) = measureSwift(iters: warmup, initV: initV, body: swift)
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwift(iters: effectiveIters, initV: initV, body: swift)
                swiftAcc += sa
                swiftSamples.append(ss)
            }

            let (baseInit, baseAcc, baseSamples) = runCLoopTrials(
                effectiveIters: effectiveIters, warmup: warmup, trials: trials, initV: initV, cLoop: cLoop
            )
            let pairedSamples = Array(zip(swiftSamples, baseSamples))

            return SIMDBenchParity.buildOutcome(
                label: label,
                baseline: baseline,
                iters: iters,
                effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit,
                    refInit: baseInit,
                    swiftAcc: swiftAcc,
                    refAcc: baseAcc
                ),
                timings: medianTimingPair(pairedSamples),
                maxInitULP: maxInitULP,
                maxInitAbsTol: maxInitAbsTol
            )
        }

        @inline(never)
        private static func runCLoopTrials(
            effectiveIters: Int,
            warmup: Int,
            trials: Int,
            initV: SIMD8<Double>,
            cLoop: (Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (SIMD8<Double>, SIMD8<Double>, [Double]) {
            let baseInit = measureC(iters: 1, initV: initV, cLoop: cLoop).0
            _ = measureC(iters: warmup, initV: initV, cLoop: cLoop)
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (ba, bs) = measureC(iters: effectiveIters, initV: initV, cLoop: cLoop)
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
        }

        private static func measureC(
            iters: Int,
            initV: SIMD8<Double>,
            cLoop: (Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (SIMD8<Double>, Double) {
            let inArr = simdToArray(initV)
            var outArr = [Double](repeating: 0.0, count: 8)
            let start = threadCPUTimeNanoseconds()
            inArr.withUnsafeBufferPointer { inPtr in
                outArr.withUnsafeMutableBufferPointer { outPtr in
                    guard let inBase = inPtr.baseAddress, let outBase = outPtr.baseAddress else { return }
                    cLoop(Int64(iters), inBase, outBase)
                }
            }
            let end = threadCPUTimeNanoseconds()
            let elapsed = end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            let acc = SIMD8<Double>(
                outArr[0], outArr[1], outArr[2], outArr[3],
                outArr[4], outArr[5], outArr[6], outArr[7]
            )
            return (acc, elapsed)
        }

        static func simdToArray(_ v: SIMD8<Double>) -> [Double] {
            [v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7]]
        }
    #endif
}
