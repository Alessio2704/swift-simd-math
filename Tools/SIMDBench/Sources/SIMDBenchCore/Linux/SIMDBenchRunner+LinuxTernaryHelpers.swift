#if os(Linux)
    import Foundation

    extension SIMDBenchRunner {
        @inline(never)
        static func runCLoopTernaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, effectiveIters: Int, warmup: Int, trials: Int, a0: V, b0: V, c0: V,
            cLoop: (
                Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void
        ) -> (V, V, [Double]) {
            let aArr = a0.toArray()
            let bArr = b0.toArray()
            let cArr = c0.toArray()
            let baseInit = measureCTernary(
                lanes: lanes, iters: 1, aArr: aArr, bArr: bArr, cArr: cArr, cLoop: cLoop, as: V.self
            ).0
            _ = measureCTernary(
                lanes: lanes, iters: warmup, aArr: aArr, bArr: bArr, cArr: cArr, cLoop: cLoop, as: V.self
            )
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCTernary(
                    lanes: lanes, iters: effectiveIters, aArr: aArr, bArr: bArr, cArr: cArr, cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
        }

        private static func measureCTernary<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, aArr: [Double], bArr: [Double], cArr: [Double],
            cLoop: (
                Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = threadCPUTimeNanoseconds()
            aArr.withUnsafeBufferPointer { aPtr in
                bArr.withUnsafeBufferPointer { bPtr in
                    cArr.withUnsafeBufferPointer { cPtr in
                        outArr.withUnsafeMutableBufferPointer { outPtr in
                            guard let ab = aPtr.baseAddress, let bb = bPtr.baseAddress,
                                let cb = cPtr.baseAddress, let ob = outPtr.baseAddress
                            else { return }
                            cLoop(Int64(lanes), Int64(iters), ab, bb, cb, ob)
                        }
                    }
                }
            }
            let end = threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }

        @inline(never)
        static func runCLoopBufTernaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, effectiveIters: Int, warmup: Int, trials: Int, aTable: [V], bTable: [V], cTable: [V],
            cLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void
        ) -> (V, V, [Double]) {
            let aFlat = V.flatten(aTable)
            let bFlat = V.flatten(bTable)
            let cFlat = V.flatten(cTable)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let baseInit = measureCBufTernary(
                lanes: lanes, iters: 1, mask: mask, aFlat: aFlat, bFlat: bFlat, cFlat: cFlat, cLoop: cLoop, as: V.self
            ).0
            _ = measureCBufTernary(
                lanes: lanes, iters: warmup, mask: mask, aFlat: aFlat, bFlat: bFlat, cFlat: cFlat,
                cLoop: cLoop, as: V.self
            )
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBufTernary(
                    lanes: lanes, iters: effectiveIters, mask: mask, aFlat: aFlat, bFlat: bFlat, cFlat: cFlat,
                    cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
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
