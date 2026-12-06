#if os(Linux)
    import Foundation
    import SwiftSIMDMath
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(__always)
        static func runLinuxBufferComparison(
            label: String,
            baseline: SIMDBaselineKind,
            iters: Int,
            isQuick: Bool,
            table: [SIMD8<Double>],
            maxInitULP: UInt64 = 16,
            maxInitAbsTol: Double = 0.0,
            swift: (SIMD8<Double>) -> SIMD8<Double>,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5
            let (swiftInit, _, _) = measureSwiftUnaryBuf(iters: warmup, table: table, body: swift)
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwiftUnaryBuf(iters: effectiveIters, table: table, body: swift)
                swiftAcc += sa
                swiftSamples.append(ss)
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopBufTrials(
                effectiveIters: effectiveIters, warmup: warmup, trials: trials, table: table, cLoop: cLoop
            )
            return SIMDBenchParity.buildOutcome(
                label: label, baseline: baseline, iters: iters, effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit, refInit: baseInit, swiftAcc: swiftAcc, refAcc: baseAcc),
                timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                maxInitULP: maxInitULP, maxInitAbsTol: maxInitAbsTol
            )
        }

        @inline(__always)
        static func runLinuxBufferComparison(
            label: String,
            baseline: SIMDBaselineKind,
            iters: Int,
            isQuick: Bool,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            maxInitULP: UInt64 = 16,
            maxInitAbsTol: Double = 0.0,
            swift: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5
            let (swiftInit, _, _) = measureSwiftBinaryBuf(iters: warmup, aTable: aTable, bTable: bTable, body: swift)
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwiftBinaryBuf(
                    iters: effectiveIters, aTable: aTable, bTable: bTable, body: swift)
                swiftAcc += sa
                swiftSamples.append(ss)
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopBufTrials(
                effectiveIters: effectiveIters, warmup: warmup, trials: trials, table: aTable, cLoop: cLoop
            )
            return SIMDBenchParity.buildOutcome(
                label: label, baseline: baseline, iters: iters, effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit, refInit: baseInit, swiftAcc: swiftAcc, refAcc: baseAcc),
                timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                maxInitULP: maxInitULP, maxInitAbsTol: maxInitAbsTol
            )
        }

        @inline(__always)
        static func runLinuxBufferComparison(
            label: String,
            iters: Int,
            isQuick: Bool,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            cTable: [SIMD8<Double>],
            swift: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5
            let (swiftInit, _, _) = measureSwiftTernaryBuf(
                iters: warmup, aTable: aTable, bTable: bTable, cTable: cTable, body: swift)
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwiftTernaryBuf(
                    iters: effectiveIters, aTable: aTable, bTable: bTable, cTable: cTable, body: swift)
                swiftAcc += sa
                swiftSamples.append(ss)
            }
            let (baseInit, baseAcc, baseSamples) = runCLoopBufTrials(
                effectiveIters: effectiveIters, warmup: warmup, trials: trials, table: aTable, cLoop: cLoop
            )
            return SIMDBenchParity.buildOutcome(
                label: label, baseline: .neon, iters: iters, effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit, refInit: baseInit, swiftAcc: swiftAcc, refAcc: baseAcc),
                timings: medianTimingPair(Array(zip(swiftSamples, baseSamples))),
                maxInitULP: 16, maxInitAbsTol: 0.0
            )
        }

        @inline(never)
        private static func runCLoopBufTrials(
            effectiveIters: Int,
            warmup: Int,
            trials: Int,
            table: [SIMD8<Double>],
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (SIMD8<Double>, SIMD8<Double>, [Double]) {
            let flat = SIMDBenchDivergentTables.flatten(table)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let baseInit = measureCBuf(iters: 1, mask: mask, flat: flat, cLoop: cLoop).0
            _ = measureCBuf(iters: warmup, mask: mask, flat: flat, cLoop: cLoop)
            var baseSamples: [Double] = []
            baseSamples.reserveCapacity(trials)
            var baseAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (ba, bs) = measureCBuf(iters: effectiveIters, mask: mask, flat: flat, cLoop: cLoop)
                baseAcc += ba
                baseSamples.append(bs)
            }
            return (baseInit, baseAcc, baseSamples)
        }

        private static func measureCBuf(
            iters: Int,
            mask: Int64,
            flat: [Double],
            cLoop: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> (SIMD8<Double>, Double) {
            var outArr = [Double](repeating: 0.0, count: 8)
            let start = threadCPUTimeNanoseconds()
            flat.withUnsafeBufferPointer { inPtr in
                outArr.withUnsafeMutableBufferPointer { outPtr in
                    guard let inBase = inPtr.baseAddress, let outBase = outPtr.baseAddress else { return }
                    cLoop(Int64(iters), mask, inBase, outBase)
                }
            }
            let end = threadCPUTimeNanoseconds()
            let elapsed = end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            let acc = SIMD8<Double>(
                outArr[0], outArr[1], outArr[2], outArr[3],
                outArr[4], outArr[5], outArr[6], outArr[7]
            )
            return (acc, elapsed)
        }
    }
#endif
