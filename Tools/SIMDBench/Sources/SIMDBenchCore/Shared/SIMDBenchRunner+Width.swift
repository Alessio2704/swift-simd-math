import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport

extension SIMDBenchRunner {
    static let calibrationProbeIters = 10_000
    static let targetTrialSeconds = 0.020
    static let minCalibratedIters = 50_000
    static let maxCalibratedIters = 20_000_000
    static let quickIters = 50_000

    @inline(never)
    static func calibrateIterations(
        probeIters: Int, probeSec: Double, probeChecksum: Double, isQuick: Bool
    ) -> Int {
        let guardBit = probeChecksum.bitPattern == 0xDEAD_BEEF_CAFE_BABE ? 1 : 0
        if isQuick { return quickIters + guardBit }
        let safeSec = Swift.max(probeSec, 1.0e-6)
        let scaled = Int(Double(probeIters) * (targetTrialSeconds / safeSec)) + guardBit
        return Swift.min(Swift.max(scaled, minCalibratedIters), maxCalibratedIters)
    }

    #if canImport(simd)
        @inline(__always)
        static func runWidthUnary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            initV: SIMD8<Double>,
            table: [SIMD8<Double>],
            swift: (V) -> V,
            apple: (V) -> V
        ) -> SIMDBenchmarkOutcome {
            if spec.mode == .divergent {
                return runWidthUnaryDivergent(spec, table: table, swift: swift, apple: apple)
            }
            return runWidthUnaryCoherent(spec, initV: initV, swift: swift, apple: apple)
        }

        @inline(__always)
        static func runWidthUnaryCoherent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            initV: SIMD8<Double>,
            swift: (V) -> V,
            apple: (V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let v0 = V.from8(initV)
            let delta = V.broadcastDelta(coherentDelta2())
            let swiftInit = swift(v0)
            let refInit = apple(v0)
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthUnaryCoherent(iters: iters, initV: v0, delta: delta, body: swift)
                let (ra, rs) = measureWidthUnaryCoherent(iters: iters, initV: v0, delta: delta, body: apple)
                if trial == 0 {
                    iters = calibrateIterations(
                        probeIters: probe, probeSec: Swift.max(ss, rs),
                        probeChecksum: sa.sum() + ra.sum(), isQuick: spec.isQuick
                    )
                } else {
                    swiftAcc += sa
                    refAcc += ra
                    samples.append((ss, rs))
                }
            }
            return finalizeWidthOutcome(
                spec, iters: iters,
                swiftInit: swiftInit, refInit: refInit, swiftAcc: swiftAcc, refAcc: refAcc, samples: samples
            )
        }

        @inline(__always)
        static func runWidthUnaryDivergent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            table: [SIMD8<Double>],
            swift: (V) -> V,
            apple: (V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let buf = V.tableFrom8(table)
            let swiftInit = swift(buf[0])
            let refInit = apple(buf[0])
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthUnaryBuf(iters: iters, table: buf, body: swift)
                let (ra, rs) = measureWidthUnaryBuf(iters: iters, table: buf, body: apple)
                if trial == 0 {
                    iters = calibrateIterations(
                        probeIters: probe, probeSec: Swift.max(ss, rs),
                        probeChecksum: sa.sum() + ra.sum(), isQuick: spec.isQuick
                    )
                } else {
                    swiftAcc += sa
                    refAcc += ra
                    samples.append((ss, rs))
                }
            }
            return finalizeWidthOutcome(
                spec, iters: iters,
                swiftInit: swiftInit, refInit: refInit, swiftAcc: swiftAcc, refAcc: refAcc, samples: samples
            )
        }

        @inline(never)
        static func finalizeWidthOutcome<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            iters: Int,
            swiftInit: V,
            refInit: V,
            swiftAcc: V,
            refAcc: V,
            samples: [(Double, Double)]
        ) -> SIMDBenchmarkOutcome {
            SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: .appleSIMD, iters: iters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit.toPadded8(), refInit: refInit.toPadded8(),
                    swiftAcc: swiftAcc.toPadded8(), refAcc: refAcc.toPadded8()
                ),
                timings: medianTimingPair(samples), maxInitULP: 16,
                maxInitAbsTol: spec.maxInitAbsTol, laneCount: V.benchWidth.laneCount
            )
        }
    #endif
}
