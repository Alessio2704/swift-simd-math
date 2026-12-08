import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport

extension SIMDBenchRunner {
    #if canImport(simd)
        @inline(__always)
        static func runWidthBinary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            aInit: SIMD8<Double>,
            bInit: SIMD8<Double>,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            swift: (V, V) -> V,
            apple: (V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            if spec.mode == .divergent {
                return runWidthBinaryDivergent(spec, aTable: aTable, bTable: bTable, swift: swift, apple: apple)
            }
            return runWidthBinaryCoherent(
                spec, aInit: aInit, bInit: bInit, swift: swift, apple: apple
            )
        }

        @inline(__always)
        static func runWidthBinaryCoherent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            aInit: SIMD8<Double>,
            bInit: SIMD8<Double>,
            swift: (V, V) -> V,
            apple: (V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let a0 = V.from8(aInit)
            let b0 = V.from8(bInit)
            let delta = V.broadcastDelta(coherentDelta2())
            let swiftInit = swift(a0, b0)
            let refInit = apple(a0, b0)
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthBinaryCoherent(iters: iters, a0: a0, b0: b0, delta: delta, body: swift)
                let (ra, rs) = measureWidthBinaryCoherent(iters: iters, a0: a0, b0: b0, delta: delta, body: apple)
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
        static func runWidthBinaryDivergent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            swift: (V, V) -> V,
            apple: (V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let aBuf = V.tableFrom8(aTable)
            let bBuf = V.tableFrom8(bTable)
            let swiftInit = swift(aBuf[0], bBuf[0])
            let refInit = apple(aBuf[0], bBuf[0])
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthBinaryBuf(iters: iters, aTable: aBuf, bTable: bBuf, body: swift)
                let (ra, rs) = measureWidthBinaryBuf(iters: iters, aTable: aBuf, bTable: bBuf, body: apple)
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
        static func runWidthTernary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            inputs: (aInit: SIMD8<Double>, bInit: SIMD8<Double>, cInit: SIMD8<Double>),
            tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
            swift: (V, V, V) -> V,
            apple: (V, V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            if spec.mode == .divergent {
                return runWidthTernaryDivergent(spec, tables: tables, swift: swift, apple: apple)
            }
            return runWidthTernaryCoherent(spec, inputs: inputs, swift: swift, apple: apple)
        }

        @inline(__always)
        static func runWidthTernaryCoherent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            inputs: (aInit: SIMD8<Double>, bInit: SIMD8<Double>, cInit: SIMD8<Double>),
            swift: (V, V, V) -> V,
            apple: (V, V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let a0 = V.from8(inputs.aInit)
            let b0 = V.from8(inputs.bInit)
            let c0 = V.from8(inputs.cInit)
            let delta = V.broadcastDelta(coherentDelta2())
            let swiftInit = swift(a0, b0, c0)
            let refInit = apple(a0, b0, c0)
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthTernaryCoherent(
                    iters: iters, a0: a0, b0: b0, c0: c0, delta: delta, body: swift
                )
                let (ra, rs) = measureWidthTernaryCoherent(
                    iters: iters, a0: a0, b0: b0, c0: c0, delta: delta, body: apple
                )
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
        static func runWidthTernaryDivergent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
            swift: (V, V, V) -> V,
            apple: (V, V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let aBuf = V.tableFrom8(tables.aTable)
            let bBuf = V.tableFrom8(tables.bTable)
            let cBuf = V.tableFrom8(tables.cTable)
            let swiftInit = swift(aBuf[0], bBuf[0], cBuf[0])
            let refInit = apple(aBuf[0], bBuf[0], cBuf[0])
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthTernaryBuf(
                    iters: iters, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: swift)
                let (ra, rs) = measureWidthTernaryBuf(
                    iters: iters, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: apple)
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
    #endif
}
