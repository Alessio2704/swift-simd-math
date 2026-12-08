#if os(Linux)
    import Foundation

    extension SIMDBenchRunner {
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
        static func probeCLoopBinary<V: SIMDBenchDoubleVector>(
            lanes: Int, probe: Int, aArr: [Double], bArr: [Double],
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            let baseInit = measureCBinary(lanes: lanes, iters: 1, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self).0
            let (_, rp) = measureCBinary(lanes: lanes, iters: probe, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self)
            return (baseInit, rp)
        }

        @inline(never)
        static func runCLoopBinaryTrials<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, trials: Int, aArr: [Double], bArr: [Double],
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, [Double]) {
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = V.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBinary(
                    lanes: lanes, iters: iters, aArr: aArr, bArr: bArr, cLoop: cLoop, as: V.self
                )
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseAcc, baseSamples)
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
        static func probeCLoopBufBinary<V: SIMDBenchDoubleVector>(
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
        static func runCLoopBufBinaryTrials<V: SIMDBenchDoubleVector>(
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
    }
#endif
