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

    #if os(Linux)
        @inline(__always)
        static func runLinuxUnary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .sleef,
            initV: SIMD8<Double>,
            table: [SIMD8<Double>],
            swift: (V) -> V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            cBufLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            if spec.mode == .divergent {
                return runLinuxUnaryDivergent(
                    spec, baseline: baseline, table: table, swift: swift, cBufLoop: cBufLoop
                )
            }
            return runLinuxUnaryCoherent(spec, baseline: baseline, initV: initV, swift: swift, cLoop: cLoop)
        }

        @inline(__always)
        static func runLinuxUnaryCoherent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .sleef,
            initV: SIMD8<Double>,
            swift: (V) -> V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let v0 = V.from8(initV)
            let swiftInit = swift(v0)
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthUnaryCoherent(iters: n, initV: v0, body: swift)
                if trial > 0 {
                    swiftAcc += sa
                    swiftSamples.append(ss)
                }
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopTrials(
                lanes: lanes, effectiveIters: effective, warmup: warmup, trials: trials, initV: v0, cLoop: cLoop
            )
            return finalizeLinuxOutcome(
                spec,
                baseline: baseline,
                swift: (swiftInit, swiftAcc, swiftSamples),
                base: (baseInit, baseAcc, baseSamples)
            )
        }

        @inline(__always)
        static func runLinuxUnaryDivergent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .sleef,
            table: [SIMD8<Double>],
            swift: (V) -> V,
            cBufLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let buf = V.tableFrom8(table)
            let swiftInit = swift(buf[0])
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthUnaryBuf(iters: n, table: buf, body: swift)
                if trial > 0 {
                    swiftAcc += sa
                    swiftSamples.append(ss)
                }
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopBufTrials(
                lanes: lanes, effectiveIters: effective, warmup: warmup, trials: trials, table: buf, cLoop: cBufLoop
            )
            return finalizeLinuxOutcome(
                spec,
                baseline: baseline,
                swift: (swiftInit, swiftAcc, swiftSamples),
                base: (baseInit, baseAcc, baseSamples)
            )
        }

        @inline(never)
        static func finalizeLinuxOutcome<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind,
            swift: (initial: V, acc: V, samples: [Double]),
            base: (initial: V, acc: V, samples: [Double])
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            return SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: baseline, iters: scaled, effectiveIters: effective,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swift.initial.toPadded8(), refInit: base.initial.toPadded8(),
                    swiftAcc: swift.acc.toPadded8(), refAcc: base.acc.toPadded8()
                ),
                timings: medianTimingPair(Array(zip(swift.samples, base.samples))),
                maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: lanes
            )
        }

        @inline(never)
        private static func runCLoopTrials<V: SIMDBenchDoubleVector>(
            lanes: Int,
            effectiveIters: Int,
            warmup: Int,
            trials: Int,
            initV: V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (V, V, [Double]) {
            let baseInit = measureC(lanes: lanes, iters: 1, initV: initV, cLoop: cLoop).0
            _ = measureC(lanes: lanes, iters: warmup, initV: initV, cLoop: cLoop)
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureC(lanes: lanes, iters: effectiveIters, initV: initV, cLoop: cLoop)
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
        }

        private static func measureC<V: SIMDBenchDoubleVector>(
            lanes: Int,
            iters: Int,
            initV: V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (V, Double) {
            let inArr = initV.toArray()
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = threadCPUTimeNanoseconds()
            inArr.withUnsafeBufferPointer { inPtr in
                outArr.withUnsafeMutableBufferPointer { outPtr in
                    guard let inBase = inPtr.baseAddress, let outBase = outPtr.baseAddress else { return }
                    cLoop(Int64(lanes), Int64(iters), inBase, outBase)
                }
            }
            let end = threadCPUTimeNanoseconds()
            let elapsed = end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            return (V.fromArray(outArr), elapsed)
        }
    #endif
}
