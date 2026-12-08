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
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let a0 = V.from8(aInit)
            let b0 = V.from8(bInit)
            let swiftInit = swift(a0, b0)
            let refInit = apple(a0, b0)
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthBinaryCoherent(iters: n, a0: a0, b0: b0, body: swift)
                let (ra, rs) = measureWidthBinaryCoherent(iters: n, a0: a0, b0: b0, body: apple)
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
        static func runWidthBinaryDivergent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            swift: (V, V) -> V,
            apple: (V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let aBuf = V.tableFrom8(aTable)
            let bBuf = V.tableFrom8(bTable)
            let swiftInit = swift(aBuf[0], bBuf[0])
            let refInit = apple(aBuf[0], bBuf[0])
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthBinaryBuf(iters: n, aTable: aBuf, bTable: bBuf, body: swift)
                let (ra, rs) = measureWidthBinaryBuf(iters: n, aTable: aBuf, bTable: bBuf, body: apple)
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
            let b0 = V.from8(inputs.bInit)
            let c0 = V.from8(inputs.cInit)
            return runWidthUnaryCoherent(
                spec, initV: inputs.aInit,
                swift: { swift($0, b0, c0) },
                apple: { apple($0, b0, c0) }
            )
        }

        @inline(__always)
        static func runWidthTernaryDivergent<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
            swift: (V, V, V) -> V,
            apple: (V, V, V) -> V
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            let aBuf = V.tableFrom8(tables.aTable)
            let bBuf = V.tableFrom8(tables.bTable)
            let cBuf = V.tableFrom8(tables.cTable)
            let swiftInit = swift(aBuf[0], bBuf[0], cBuf[0])
            let refInit = apple(aBuf[0], bBuf[0], cBuf[0])
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let n = trial == 0 ? warmup : effective
                let (sa, ss) = measureWidthTernaryBuf(iters: n, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: swift)
                let (ra, rs) = measureWidthTernaryBuf(iters: n, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: apple)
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
    #endif
}
