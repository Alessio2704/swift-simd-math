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
            cBufLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
            ) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let srcA = spec.mode == .divergent ? aTable : SIMDBenchDivergentTables.coherentTable(from: aInit)
            let srcB = spec.mode == .divergent ? bTable : SIMDBenchDivergentTables.constantTable(from: bInit)
            let aBuf = V.tableFrom8(srcA)
            let bBuf = V.tableFrom8(srcB)
            let aFlat = V.flatten(aBuf)
            let bFlat = V.flatten(bBuf)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let swiftInit = swift(aBuf[0], bBuf[0])
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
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

        @inline(__always)
        static func runLinuxTernary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .neon,
            inputs: (aInit: SIMD8<Double>, bInit: SIMD8<Double>, cInit: SIMD8<Double>),
            tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
            swift: (V, V, V) -> V,
            cBufLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let srcA =
                spec.mode == .divergent ? tables.aTable : SIMDBenchDivergentTables.coherentTable(from: inputs.aInit)
            let srcB =
                spec.mode == .divergent ? tables.bTable : SIMDBenchDivergentTables.constantTable(from: inputs.bInit)
            let srcC =
                spec.mode == .divergent ? tables.cTable : SIMDBenchDivergentTables.constantTable(from: inputs.cInit)
            let aBuf = V.tableFrom8(srcA)
            let bBuf = V.tableFrom8(srcB)
            let cBuf = V.tableFrom8(srcC)
            let aFlat = V.flatten(aBuf)
            let bFlat = V.flatten(bBuf)
            let cFlat = V.flatten(cBuf)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let swiftInit = swift(aBuf[0], bBuf[0], cBuf[0])
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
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

        @inline(never)
        static func probeCLoopBuf<V: SIMDBenchDoubleVector>(
            lanes: Int, probe: Int, mask: Int64, flat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            let baseInit = measureCBuf(lanes: lanes, iters: 1, mask: mask, flat: flat, cLoop: cLoop, as: V.self).0
            let (_, rp) = measureCBuf(lanes: lanes, iters: probe, mask: mask, flat: flat, cLoop: cLoop, as: V.self)
            return (baseInit, rp)
        }

        @inline(never)
        static func runCLoopBufTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, trials: Int, mask: Int64, flat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, [Double]) {
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBuf(
                    lanes: lanes, iters: iters, mask: mask, flat: flat, cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseAcc, baseSamples)
        }

        private static func measureCBuf<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, flat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = threadCPUTimeNanoseconds()
            flat.withUnsafeBufferPointer { ptr in
                outArr.withUnsafeMutableBufferPointer { outPtr in
                    guard let base = ptr.baseAddress, let outBase = outPtr.baseAddress else { return }
                    cLoop(Int64(lanes), Int64(iters), mask, base, outBase)
                }
            }
            let end = threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }

        @inline(never)
        private static func probeCLoopBufBinary<V: SIMDBenchDoubleVector>(
            lanes: Int, probe: Int, mask: Int64, aFlat: [Double], bFlat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) ->
                Void,
            as _: V.Type
        ) -> (V, Double) {
            let baseInit = measureCBufBinary(
                lanes: lanes, iters: 1, mask: mask, aFlat: aFlat, bFlat: bFlat, cLoop: cLoop, as: V.self
            ).0
            let (_, rp) = measureCBufBinary(
                lanes: lanes, iters: probe, mask: mask, aFlat: aFlat, bFlat: bFlat, cLoop: cLoop, as: V.self
            )
            return (baseInit, rp)
        }

        @inline(never)
        private static func runCLoopBufBinaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, trials: Int, mask: Int64, aFlat: [Double], bFlat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) ->
                Void,
            as _: V.Type
        ) -> (V, [Double]) {
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBufBinary(
                    lanes: lanes, iters: iters, mask: mask, aFlat: aFlat, bFlat: bFlat,
                    cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseAcc, baseSamples)
        }

        private static func measureCBufBinary<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, aFlat: [Double], bFlat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) ->
                Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = threadCPUTimeNanoseconds()
            aFlat.withUnsafeBufferPointer { aPtr in
                bFlat.withUnsafeBufferPointer { bPtr in
                    outArr.withUnsafeMutableBufferPointer { outPtr in
                        guard let ab = aPtr.baseAddress, let bb = bPtr.baseAddress, let ob = outPtr.baseAddress
                        else { return }
                        cLoop(Int64(lanes), Int64(iters), mask, ab, bb, ob)
                    }
                }
            }
            let end = threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }

        @inline(never)
        private static func probeCLoopBufTernary<V: SIMDBenchDoubleVector>(
            lanes: Int, probe: Int, mask: Int64,
            flats: (a: [Double], b: [Double], c: [Double]),
            cLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            let baseInit = measureCBufTernary(
                lanes: lanes, iters: 1, mask: mask,
                aFlat: flats.a, bFlat: flats.b, cFlat: flats.c, cLoop: cLoop, as: V.self
            ).0
            let (_, rp) = measureCBufTernary(
                lanes: lanes, iters: probe, mask: mask,
                aFlat: flats.a, bFlat: flats.b, cFlat: flats.c, cLoop: cLoop, as: V.self
            )
            return (baseInit, rp)
        }

        @inline(never)
        private static func runCLoopBufTernaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, trials: Int, mask: Int64,
            flats: (a: [Double], b: [Double], c: [Double]),
            cLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void,
            as _: V.Type
        ) -> (V, [Double]) {
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBufTernary(
                    lanes: lanes, iters: iters, mask: mask,
                    aFlat: flats.a, bFlat: flats.b, cFlat: flats.c, cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseAcc, baseSamples)
        }

        private static func measureCBufTernary<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, aFlat: [Double], bFlat: [Double], cFlat: [Double],
            cLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = threadCPUTimeNanoseconds()
            aFlat.withUnsafeBufferPointer { aPtr in
                bFlat.withUnsafeBufferPointer { bPtr in
                    cFlat.withUnsafeBufferPointer { cPtr in
                        outArr.withUnsafeMutableBufferPointer { outPtr in
                            guard let ab = aPtr.baseAddress, let bb = bPtr.baseAddress,
                                let cb = cPtr.baseAddress, let ob = outPtr.baseAddress
                            else { return }
                            cLoop(Int64(lanes), Int64(iters), mask, ab, bb, cb, ob)
                        }
                    }
                }
            }
            let end = threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }
    }
#endif
