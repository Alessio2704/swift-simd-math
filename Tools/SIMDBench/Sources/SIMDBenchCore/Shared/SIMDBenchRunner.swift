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
            spec.mode == .divergent
                ? runLinuxUnaryDivergent(spec, baseline: baseline, table: table, swift: swift, cBufLoop: cBufLoop)
                : runLinuxUnaryCoherent(spec, baseline: baseline, initV: initV, swift: swift, cLoop: cLoop)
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
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let v0 = V.from8(initV)
            let delta = V.broadcastDelta(coherentDelta2())
            let swiftInit = swift(v0)
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthUnaryCoherent(iters: iters, initV: v0, delta: delta, body: swift)
                if trial == 0 {
                    let (bi, rp) = probeCLoop(lanes: lanes, probe: probe, initV: v0, cLoop: cLoop)
                    baseInit = bi
                    iters = calibrateIterations(
                        probeIters: probe, probeSec: Swift.max(ss, rp),
                        probeChecksum: sa.sum(), isQuick: spec.isQuick
                    )
                } else {
                    swiftAcc += sa
                    swiftSamples.append(ss)
                }
            }
            let (baseAcc, baseSamples) = runCLoopTrials(
                lanes: lanes, iters: iters, trials: trials, initV: v0, cLoop: cLoop
            )
            return finalizeLinuxOutcome(
                spec, baseline: baseline, iters: iters,
                swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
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
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let buf = V.tableFrom8(table)
            let flat = V.flatten(buf)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let swiftInit = swift(buf[0])
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthUnaryBuf(iters: iters, table: buf, body: swift)
                if trial == 0 {
                    let (bi, rp) = probeCLoopBuf(
                        lanes: lanes, probe: probe, mask: mask, flat: flat, cLoop: cBufLoop, as: V.self)
                    baseInit = bi
                    iters = calibrateIterations(
                        probeIters: probe, probeSec: Swift.max(ss, rp),
                        probeChecksum: sa.sum(), isQuick: spec.isQuick
                    )
                } else {
                    swiftAcc += sa
                    swiftSamples.append(ss)
                }
            }
            let (baseAcc, baseSamples) = runCLoopBufTrials(
                lanes: lanes, iters: iters, trials: trials, mask: mask, flat: flat, cLoop: cBufLoop, as: V.self
            )
            return finalizeLinuxOutcome(
                spec, baseline: baseline, iters: iters,
                swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
            )
        }

        @inline(never)
        static func finalizeLinuxOutcome<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind,
            iters: Int,
            swift: (initial: V, acc: V, samples: [Double]),
            base: (initial: V, acc: V, samples: [Double])
        ) -> SIMDBenchmarkOutcome {
            SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: baseline, iters: iters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swift.initial.toPadded8(), refInit: base.initial.toPadded8(),
                    swiftAcc: swift.acc.toPadded8(), refAcc: base.acc.toPadded8()
                ),
                timings: medianTimingPair(Array(zip(swift.samples, base.samples))),
                maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: V.benchWidth.laneCount
            )
        }

        @inline(never)
        private static func probeCLoop<V: SIMDBenchDoubleVector>(
            lanes: Int, probe: Int, initV: V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (V, Double) {
            (
                measureC(lanes: lanes, iters: 1, initV: initV, cLoop: cLoop).0,
                measureC(lanes: lanes, iters: probe, initV: initV, cLoop: cLoop).1
            )
        }

        @inline(never)
        private static func runCLoopTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, trials: Int, initV: V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (V, [Double]) {
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureC(lanes: lanes, iters: iters, initV: initV, cLoop: cLoop)
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseAcc, baseSamples)
        }

        private static func measureC<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, initV: V,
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
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }
    #endif
}
