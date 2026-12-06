import Foundation
import SwiftSIMDMath
import SwiftSIMDMathTestSupport

extension SIMDBenchRunner {
    private static let tableMask = SIMDBenchDivergentTables.tableMask

    @inline(__always)
    static func measureSwiftUnaryBuf(
        iters: Int,
        table: [SIMD8<Double>],
        body: (SIMD8<Double>) -> SIMD8<Double>
    ) -> (SIMD8<Double>, SIMD8<Double>, Double) {
        let initResult = body(table[0])
        var accum = SIMD8<Double>.zero
        let elapsed: Double = table.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return 1.0e-9 }
            let start = threadCPUTimeNanoseconds()
            for idx in 0..<iters {
                accum += body(base[idx & tableMask])
            }
            let end = threadCPUTimeNanoseconds()
            return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
        }
        return (initResult, accum, elapsed)
    }

    @inline(__always)
    static func measureSwiftBinaryBuf(
        iters: Int,
        aTable: [SIMD8<Double>],
        bTable: [SIMD8<Double>],
        body: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> (SIMD8<Double>, SIMD8<Double>, Double) {
        let initResult = body(aTable[0], bTable[0])
        var accum = SIMD8<Double>.zero
        let elapsed: Double = aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress else { return 1.0e-9 }
                let start = threadCPUTimeNanoseconds()
                for idx in 0..<iters {
                    let slot = idx & tableMask
                    accum += body(aBase[slot], bBase[slot])
                }
                let end = threadCPUTimeNanoseconds()
                return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            }
        }
        return (initResult, accum, elapsed)
    }

    @inline(__always)
    static func measureSwiftTernaryBuf(
        iters: Int,
        aTable: [SIMD8<Double>],
        bTable: [SIMD8<Double>],
        cTable: [SIMD8<Double>],
        body: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> (SIMD8<Double>, SIMD8<Double>, Double) {
        let initResult = body(aTable[0], bTable[0], cTable[0])
        var accum = SIMD8<Double>.zero
        let elapsed: Double = aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                cTable.withUnsafeBufferPointer { cBuf in
                    guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress, let cBase = cBuf.baseAddress
                    else { return 1.0e-9 }
                    let start = threadCPUTimeNanoseconds()
                    for idx in 0..<iters {
                        let slot = idx & tableMask
                        accum += body(aBase[slot], bBase[slot], cBase[slot])
                    }
                    let end = threadCPUTimeNanoseconds()
                    return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
                }
            }
        }
        return (initResult, accum, elapsed)
    }

    #if canImport(simd)
        @inline(__always)
        static func runBufferComparison(
            label: String,
            baseline: SIMDBaselineKind = .appleSIMD,
            iters: Int,
            isQuick: Bool,
            table: [SIMD8<Double>],
            maxInitULP: UInt64 = 16,
            maxInitAbsTol: Double = 0.0,
            swift: (SIMD8<Double>) -> SIMD8<Double>,
            apple: (SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5
            let (swiftInit, _, _) = measureSwiftUnaryBuf(iters: warmup, table: table, body: swift)
            let (appleInit, _, _) = measureSwiftUnaryBuf(iters: warmup, table: table, body: apple)
            var pairedSamples: [(Double, Double)] = []
            pairedSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            var appleAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwiftUnaryBuf(iters: effectiveIters, table: table, body: swift)
                let (_, aa, appleS) = measureSwiftUnaryBuf(iters: effectiveIters, table: table, body: apple)
                swiftAcc += sa
                appleAcc += aa
                pairedSamples.append((ss, appleS))
            }
            return SIMDBenchParity.buildOutcome(
                label: label, baseline: baseline, iters: iters, effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit, refInit: appleInit, swiftAcc: swiftAcc, refAcc: appleAcc),
                timings: medianTimingPair(pairedSamples), maxInitULP: maxInitULP, maxInitAbsTol: maxInitAbsTol
            )
        }

        @inline(__always)
        static func runBufferComparison(
            label: String,
            baseline: SIMDBaselineKind = .appleSIMD,
            iters: Int,
            isQuick: Bool,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            maxInitULP: UInt64 = 16,
            maxInitAbsTol: Double = 0.0,
            swift: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
            apple: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5
            let (swiftInit, _, _) = measureSwiftBinaryBuf(iters: warmup, aTable: aTable, bTable: bTable, body: swift)
            let (appleInit, _, _) = measureSwiftBinaryBuf(iters: warmup, aTable: aTable, bTable: bTable, body: apple)
            var pairedSamples: [(Double, Double)] = []
            pairedSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            var appleAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwiftBinaryBuf(
                    iters: effectiveIters, aTable: aTable, bTable: bTable, body: swift)
                let (_, aa, appleS) = measureSwiftBinaryBuf(
                    iters: effectiveIters, aTable: aTable, bTable: bTable, body: apple)
                swiftAcc += sa
                appleAcc += aa
                pairedSamples.append((ss, appleS))
            }
            return SIMDBenchParity.buildOutcome(
                label: label, baseline: baseline, iters: iters, effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit, refInit: appleInit, swiftAcc: swiftAcc, refAcc: appleAcc),
                timings: medianTimingPair(pairedSamples), maxInitULP: maxInitULP, maxInitAbsTol: maxInitAbsTol
            )
        }

        @inline(__always)
        static func runBufferComparison(
            label: String,
            iters: Int,
            isQuick: Bool,
            aTable: [SIMD8<Double>],
            bTable: [SIMD8<Double>],
            cTable: [SIMD8<Double>],
            swift: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
            apple: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            let effectiveIters = isQuick ? Swift.min(iters, 50_000) : iters
            let warmup = isQuick ? 5000 : Swift.max(iters / 10, 10_000)
            let trials = isQuick ? 1 : 5
            let (swiftInit, _, _) = measureSwiftTernaryBuf(
                iters: warmup, aTable: aTable, bTable: bTable, cTable: cTable, body: swift)
            let (appleInit, _, _) = measureSwiftTernaryBuf(
                iters: warmup, aTable: aTable, bTable: bTable, cTable: cTable, body: apple)
            var pairedSamples: [(Double, Double)] = []
            pairedSamples.reserveCapacity(trials)
            var swiftAcc = SIMD8<Double>.zero
            var appleAcc = SIMD8<Double>.zero
            for _ in 0..<trials {
                let (_, sa, ss) = measureSwiftTernaryBuf(
                    iters: effectiveIters, aTable: aTable, bTable: bTable, cTable: cTable, body: swift)
                let (_, aa, appleS) = measureSwiftTernaryBuf(
                    iters: effectiveIters, aTable: aTable, bTable: bTable, cTable: cTable, body: apple)
                swiftAcc += sa
                appleAcc += aa
                pairedSamples.append((ss, appleS))
            }
            return SIMDBenchParity.buildOutcome(
                label: label, baseline: .appleSIMD, iters: iters, effectiveIters: effectiveIters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit, refInit: appleInit, swiftAcc: swiftAcc, refAcc: appleAcc),
                timings: medianTimingPair(pairedSamples), maxInitULP: 16, maxInitAbsTol: 0.0
            )
        }
    #endif
}
