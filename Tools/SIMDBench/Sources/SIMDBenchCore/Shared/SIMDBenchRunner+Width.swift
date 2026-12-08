import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport

extension SIMDBenchRunner {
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
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let v0 = V.from8(initV)
            let swiftInit = swift(v0)
            let refInit = apple(v0)
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthUnaryCoherent(iters: n, initV: v0, body: swift)
                let (ra, rs) = measureWidthUnaryCoherent(iters: n, initV: v0, body: apple)
                if trial > 0 {
                    swiftAcc += sa
                    refAcc += ra
                    samples.append((ss, rs))
                }
            }
            return finalizeWidthOutcome(
                spec, scaled: scaled, effective: effective,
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
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let buf = V.tableFrom8(table)
            let swiftInit = swift(buf[0])
            let refInit = apple(buf[0])
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthUnaryBuf(iters: n, table: buf, body: swift)
                let (ra, rs) = measureWidthUnaryBuf(iters: n, table: buf, body: apple)
                if trial > 0 {
                    swiftAcc += sa
                    refAcc += ra
                    samples.append((ss, rs))
                }
            }
            return finalizeWidthOutcome(
                spec, scaled: scaled, effective: effective,
                swiftInit: swiftInit, refInit: refInit, swiftAcc: swiftAcc, refAcc: refAcc, samples: samples
            )
        }
        @inline(never)
        static func finalizeWidthOutcome<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            scaled: Int,
            effective: Int,
            swiftInit: V,
            refInit: V,
            swiftAcc: V,
            refAcc: V,
            samples: [(Double, Double)]
        ) -> SIMDBenchmarkOutcome {
            SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: .appleSIMD, iters: scaled, effectiveIters: effective,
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
