#if os(Linux)
    import Foundation
    import SwiftSIMDMath
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(__always)
        static func runLinuxBinary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .sleef,
            aInit: SIMD8<Double>,
            bInit: SIMD8<Double>,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            swift: (V, V) -> V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            cBufLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
            ) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            var swiftInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            if spec.mode == .divergent {
                let aBuf = V.tableFrom8(aTable)
                let bBuf = V.tableFrom8(bTable)
                swiftInit = swift(aBuf[0], bBuf[0])
                _ = measureWidthBinaryBuf(iters: warmup, aTable: aBuf, bTable: bBuf, body: swift)
                for _ in 0..<trials {
                    let (sa, ss) = measureWidthBinaryBuf(iters: effective, aTable: aBuf, bTable: bBuf, body: swift)
                    swiftAcc += sa
                    swiftSamples.append(ss)
                }
                let (baseInit, baseAcc, baseSamples) = runCLoopBufBinaryTrials(
                    lanes: lanes, effectiveIters: effective, warmup: warmup, trials: trials,
                    aTable: aBuf, bTable: bBuf, cLoop: cBufLoop
                )
                return SIMDBenchParity.buildOutcome(
                    label: spec.label, baseline: baseline, iters: scaled, effectiveIters: effective,
                    vectors: SIMDBenchParity.ParityVectors(
                        swiftInit: swiftInit.toPadded8(), refInit: baseInit.toPadded8(),
                        swiftAcc: swiftAcc.toPadded8(), refAcc: baseAcc.toPadded8()
                    ),
                    timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                    maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: lanes
                )
            }
            let a0 = V.from8(aInit)
            let b0 = V.from8(bInit)
            swiftInit = swift(a0, b0)
            _ = measureWidthUnaryCoherent(iters: warmup, initV: a0) { swift($0, b0) }
            for _ in 0..<trials {
                let (sa, ss) = measureWidthUnaryCoherent(iters: effective, initV: a0) { swift($0, b0) }
                swiftAcc += sa
                swiftSamples.append(ss)
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopBinaryTrials(
                lanes: lanes, effectiveIters: effective, warmup: warmup, trials: trials,
                a0: a0, b0: b0, cLoop: cLoop
            )
            return SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: baseline, iters: scaled, effectiveIters: effective,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit.toPadded8(), refInit: baseInit.toPadded8(),
                    swiftAcc: swiftAcc.toPadded8(), refAcc: baseAcc.toPadded8()
                ),
                timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: lanes
            )
        }

        @inline(__always)
        static func runLinuxTernary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .neon,
            inputs: (aInit: SIMD8<Double>, bInit: SIMD8<Double>, cInit: SIMD8<Double>),
            tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
            swift: (V, V, V) -> V,
            cLoop: (
                Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void,
            cBufLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let scaled = spec.iters * (8 / lanes)
            let effective = spec.isQuick ? Swift.min(scaled, 50_000) : scaled
            let warmup = spec.isQuick ? 5000 : Swift.max(scaled / 10, 10_000)
            let trials = spec.isQuick ? 1 : 5
            var swiftInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            if spec.mode == .divergent {
                let aBuf = V.tableFrom8(tables.aTable)
                let bBuf = V.tableFrom8(tables.bTable)
                let cBuf = V.tableFrom8(tables.cTable)
                swiftInit = swift(aBuf[0], bBuf[0], cBuf[0])
                _ = measureWidthTernaryBuf(
                    iters: warmup, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: swift
                )
                for _ in 0..<trials {
                    let (sa, ss) = measureWidthTernaryBuf(
                        iters: effective, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: swift
                    )
                    swiftAcc += sa
                    swiftSamples.append(ss)
                }
                let (baseInit, baseAcc, baseSamples) = runCLoopBufTernaryTrials(
                    lanes: lanes, effectiveIters: effective, warmup: warmup, trials: trials,
                    aTable: aBuf, bTable: bBuf, cTable: cBuf, cLoop: cBufLoop
                )
                return SIMDBenchParity.buildOutcome(
                    label: spec.label, baseline: baseline, iters: scaled, effectiveIters: effective,
                    vectors: SIMDBenchParity.ParityVectors(
                        swiftInit: swiftInit.toPadded8(), refInit: baseInit.toPadded8(),
                        swiftAcc: swiftAcc.toPadded8(), refAcc: baseAcc.toPadded8()
                    ),
                    timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                    maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: lanes
                )
            }
            let a0 = V.from8(inputs.aInit)
            let b0 = V.from8(inputs.bInit)
            let c0 = V.from8(inputs.cInit)
            swiftInit = swift(a0, b0, c0)
            _ = measureWidthUnaryCoherent(iters: warmup, initV: a0) { swift($0, b0, c0) }
            for _ in 0..<trials {
                let (sa, ss) = measureWidthUnaryCoherent(iters: effective, initV: a0) { swift($0, b0, c0) }
                swiftAcc += sa
                swiftSamples.append(ss)
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopTernaryTrials(
                lanes: lanes, effectiveIters: effective, warmup: warmup, trials: trials,
                a0: a0, b0: b0, c0: c0, cLoop: cLoop
            )
            return SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: baseline, iters: scaled, effectiveIters: effective,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit.toPadded8(), refInit: baseInit.toPadded8(),
                    swiftAcc: swiftAcc.toPadded8(), refAcc: baseAcc.toPadded8()
                ),
                timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: lanes
            )
        }
    }
#endif
