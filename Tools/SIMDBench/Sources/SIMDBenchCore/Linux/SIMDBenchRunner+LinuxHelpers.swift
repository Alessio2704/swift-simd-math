#if os(Linux)
    import Foundation

    extension SIMDBenchRunner {
        @inline(never)
        static func runCLoopBufTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, effectiveIters: Int, warmup: Int, trials: Int, table: [V],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (V, V, [Double]) {
            let flat = V.flatten(table)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let baseInit = measureCBuf(lanes: lanes, iters: 1, mask: mask, flat: flat, cLoop: cLoop, as: V.self).0
            _ = measureCBuf(lanes: lanes, iters: warmup, mask: mask, flat: flat, cLoop: cLoop, as: V.self)
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBuf(
                    lanes: lanes, iters: effectiveIters, mask: mask, flat: flat, cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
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
        static func runCLoopBinaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, effectiveIters: Int, warmup: Int, trials: Int, a0: V, b0: V,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (V, V, [Double]) {
            let aArr = a0.toArray()
            let bArr = b0.toArray()
            let baseInit = measureCBinary(lanes: lanes, iters: 1, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self).0
            _ = measureCBinary(lanes: lanes, iters: warmup, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self)
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBinary(
                    lanes: lanes, iters: effectiveIters, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
        }

        private static func measureCBinary<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, aArr: [Double], bArr: [Double],
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = threadCPUTimeNanoseconds()
            aArr.withUnsafeBufferPointer { aPtr in
                bArr.withUnsafeBufferPointer { bPtr in
                    outArr.withUnsafeMutableBufferPointer { outPtr in
                        guard let ab = aPtr.baseAddress, let bb = bPtr.baseAddress, let ob = outPtr.baseAddress
                        else { return }
                        cLoop(Int64(lanes), Int64(iters), ab, bb, ob)
                    }
                }
            }
            let end = threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }

        @inline(never)
        static func runCLoopBufBinaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, effectiveIters: Int, warmup: Int, trials: Int, aTable: [V], bTable: [V],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) ->
                Void
        ) -> (V, V, [Double]) {
            let aFlat = V.flatten(aTable)
            let bFlat = V.flatten(bTable)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let baseInit = measureCBufBinary(
                lanes: lanes, iters: 1, mask: mask, aFlat: aFlat, bFlat: bFlat, cLoop: cLoop, as: V.self
            ).0
            _ = measureCBufBinary(
                lanes: lanes, iters: warmup, mask: mask, aFlat: aFlat, bFlat: bFlat, cLoop: cLoop, as: V.self
            )
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBufBinary(
                    lanes: lanes, iters: effectiveIters, mask: mask, aFlat: aFlat, bFlat: bFlat,
                    cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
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
    }
#endif
