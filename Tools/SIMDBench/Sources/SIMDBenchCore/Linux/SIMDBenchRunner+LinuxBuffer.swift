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
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            if spec.mode == .divergent {
                let aBuf = V.tableFrom8(aTable)
                let bBuf = V.tableFrom8(bTable)
                let aFlat = V.flatten(aBuf)
                let bFlat = V.flatten(bBuf)
                let mask = Int64(SIMDBenchDivergentTables.tableMask)
                let swiftInit = swift(aBuf[0], bBuf[0])
                var iters = probe
                var baseInit = V.zero
                var swiftAcc = V.zero
                for trial in 0...trials {
                    let (sa, ss) = measureWidthBinaryBuf(iters: iters, aTable: aBuf, bTable: bBuf, body: swift)
                    if trial == 0 {
                        let (bi, rp) = probeCLoopBufBinary(
                            lanes: lanes, probe: probe, mask: mask,
                            aFlat: aFlat, bFlat: bFlat, cLoop: cBufLoop, as: V.self
                        )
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
                let (baseAcc, baseSamples) = runCLoopBufBinaryTrials(
                    lanes: lanes, iters: iters, trials: trials, mask: mask,
                    aFlat: aFlat, bFlat: bFlat, cLoop: cBufLoop, as: V.self
                )
                return finalizeLinuxOutcome(
                    spec, baseline: baseline, iters: iters,
                    swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
                )
            }
            let a0 = V.from8(aInit)
            let b0 = V.from8(bInit)
            let aArr = a0.toArray()
            let bArr = b0.toArray()
            let delta = V.broadcastDelta(coherentDelta2())
            let swiftInit = swift(a0, b0)
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            for trial in 0...trials {
                let (sa, ss) = measureWidthBinaryCoherent(iters: iters, a0: a0, b0: b0, delta: delta, body: swift)
                if trial == 0 {
                    let (bi, rp) = probeCLoopBinary(
                        lanes: lanes, probe: probe, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self
                    )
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
            let (baseAcc, baseSamples) = runCLoopBinaryTrials(
                lanes: lanes, iters: iters, trials: trials, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self
            )
            return finalizeLinuxOutcome(
                spec, baseline: baseline, iters: iters,
                swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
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
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            if spec.mode == .divergent {
                let aBuf = V.tableFrom8(tables.aTable)
                let bBuf = V.tableFrom8(tables.bTable)
                let cBuf = V.tableFrom8(tables.cTable)
                let aFlat = V.flatten(aBuf)
                let bFlat = V.flatten(bBuf)
                let cFlat = V.flatten(cBuf)
                let mask = Int64(SIMDBenchDivergentTables.tableMask)
                let swiftInit = swift(aBuf[0], bBuf[0], cBuf[0])
                var iters = probe
                var baseInit = V.zero
                var swiftAcc = V.zero
                for trial in 0...trials {
                    let (sa, ss) = measureWidthTernaryBuf(
                        iters: iters, aTable: aBuf, bTable: bBuf, cTable: cBuf, body: swift
                    )
                    if trial == 0 {
                        let (bi, rp) = probeCLoopBufTernary(
                            lanes: lanes, probe: probe, mask: mask,
                            flats: (aFlat, bFlat, cFlat), cLoop: cBufLoop, as: V.self
                        )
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
                let (baseAcc, baseSamples) = runCLoopBufTernaryTrials(
                    lanes: lanes, iters: iters, trials: trials, mask: mask,
                    flats: (aFlat, bFlat, cFlat), cLoop: cBufLoop, as: V.self
                )
                return finalizeLinuxOutcome(
                    spec, baseline: baseline, iters: iters,
                    swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
                )
            }
            let a0 = V.from8(inputs.aInit)
            let b0 = V.from8(inputs.bInit)
            let c0 = V.from8(inputs.cInit)
            let aArr = a0.toArray()
            let bArr = b0.toArray()
            let cArr = c0.toArray()
            let delta = V.broadcastDelta(coherentDelta2())
            let swiftInit = swift(a0, b0, c0)
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            for trial in 0...trials {
                let (sa, ss) = measureWidthTernaryCoherent(
                    iters: iters, a0: a0, b0: b0, c0: c0, delta: delta, body: swift
                )
                if trial == 0 {
                    let (bi, rp) = probeCLoopTernary(
                        lanes: lanes, probe: probe, aArr: aArr, bArr: bArr, cArr: cArr, cLoop: cLoop, as: V.self
                    )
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
            let (baseAcc, baseSamples) = runCLoopTernaryTrials(
                lanes: lanes, iters: iters, trials: trials, aArr: aArr, bArr: bArr, cArr: cArr, cLoop: cLoop, as: V.self
            )
            return finalizeLinuxOutcome(
                spec, baseline: baseline, iters: iters,
                swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
            )
        }
    }
#endif
