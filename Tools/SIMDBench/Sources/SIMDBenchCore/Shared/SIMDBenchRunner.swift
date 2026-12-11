import Foundation
import SwiftSIMDMath
public import SwiftSIMDMathTestSupport

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#else
    import Dispatch
#endif

public enum SIMDBenchRunner: Sendable {
    static let expInput = SIMD8<Double>(-8.5, -3.2, -0.7, 0.1, 0.9, 2.4, 5.1, 11.3)
    static let logInput = SIMD8<Double>(0.01, 0.3, 0.9, 1.3, 1.7, 4.2, 18.5, 250.0)
    static let trigInput = SIMD8<Double>(-3.0, -1.2, -0.3, 0.4, 1.1, 2.3, 3.8, 5.5)
    static let unitTurns = SIMD8<Double>(0.05, 0.18, 0.31, 0.44, 0.57, 0.69, 0.82, 0.94)
    static let powBase = SIMD8<Double>(0.25, 0.7, 1.3, 2.1, 3.5, 5.0, 8.2, 14.0)
    static let powExp = SIMD8<Double>(-2.3, -0.5, 0.25, 0.5, 1.5, 2.0, 2.5, 3.0)
    static let minMaxB = SIMD8<Double>(-4.0, 1.0, -1.0, 0.5, -0.5, 3.0, -2.0, 8.0)
    static let unitSigned = SIMD8<Double>(-0.92, -0.63, -0.31, -0.08, 0.12, 0.37, 0.68, 0.91)
    static let acoshInput = SIMD8<Double>(1.05, 1.3, 1.8, 2.7, 4.5, 9.2, 24.0, 110.0)
    static let erfInput = SIMD8<Double>(-2.6, -1.3, -0.5, -0.1, 0.2, 0.6, 1.4, 2.9)
    static let gammaInput = SIMD8<Double>(0.7, 1.2, 1.8, 2.6, 3.9, 5.4, 7.2, 12.5)

    @inline(never)
    private static func medianTimingPair(_ samples: [(Double, Double)]) -> (Double, Double) {
        let ordered = samples.sorted { ($0.1 / $0.0) < ($1.1 / $1.0) }
        return ordered[ordered.count / 2]
    }

    @inline(__always)
    static func threadCPUTimeNanoseconds() -> UInt64 {
        #if canImport(Darwin)
            return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        #elseif canImport(Glibc)
            var ts = timespec()
            _ = clock_gettime(clockid_t(CLOCK_THREAD_CPUTIME_ID), &ts)
            return UInt64(ts.tv_sec) &* 1_000_000_000 &+ UInt64(ts.tv_nsec)
        #else
            return DispatchTime.now().uptimeNanoseconds
        #endif
    }

    #if os(Linux)
        @inline(__always)
        static func runLinuxUnary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind = .sleef,
            initV: SIMD8<Double>,
            table: [SIMD8<Double>],
            swift: (V) -> V,
            cBufLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
        ) -> SIMDBenchmarkOutcome {
            let lanes = V.benchWidth.laneCount
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let srcTable = spec.mode == .divergent ? table : SIMDBenchDivergentTables.coherentTable(from: initV)
            let buf = V.tableFrom8(srcTable)
            let flat = V.flatten(buf)
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let swiftInit = swift(buf[0])
            var iters = probe
            var baseInit = V.zero
            var swiftAcc = V.zero
            var swiftSamples: [Double] = []
            swiftSamples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthUnaryBuf(iters: iters, table: buf, body: swift)
                if trial == 0 {
                    let (bi, rp) = probeCLoopBuf(
                        lanes: lanes, probe: probe, mask: mask, flat: flat, cLoop: cBufLoop, as: V.self)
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
            let (baseAcc, baseSamples) = runCLoopBufTrials(
                lanes: lanes, iters: iters, trials: trials, mask: mask, flat: flat, cLoop: cBufLoop, as: V.self
            )
            return finalizeLinuxOutcome(
                spec, baseline: baseline, iters: iters,
                swift: (swiftInit, swiftAcc, swiftSamples), base: (baseInit, baseAcc, baseSamples)
            )
        }

        @inline(never)
        static func finalizeLinuxOutcome<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            baseline: SIMDBaselineKind,
            iters: Int,
            swift: (initial: V, acc: V, samples: [Double]),
            base: (initial: V, acc: V, samples: [Double])
        ) -> SIMDBenchmarkOutcome {
            SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: baseline, iters: iters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swift.initial.toPadded8(), refInit: base.initial.toPadded8(),
                    swiftAcc: swift.acc.toPadded8(), refAcc: base.acc.toPadded8()
                ),
                timings: medianTimingPair(Array(zip(swift.samples, base.samples))),
                maxInitULP: 16, maxInitAbsTol: spec.maxInitAbsTol, laneCount: V.benchWidth.laneCount
            )
        }
    #endif
}
protocol SIMDBenchDoubleVector: SIMD where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { get }
    static func from8(_ v: SIMD8<Double>) -> Self
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self]
    static func flatten(_ t: [Self]) -> [Double]
    static func fromArray(_ arr: [Double]) -> Self
    func toPadded8() -> SIMD8<Double>
    static func + (lhs: Self, rhs: Self) -> Self
    static func += (lhs: inout Self, rhs: Self)
}
struct WidthBenchSpec {
    let label: String
    let mode: SIMDBenchMode
    let isQuick: Bool
    let maxInitAbsTol: Double

    init(
        _ label: String,
        mode: SIMDBenchMode,
        isQuick: Bool,
        maxInitAbsTol: Double = 0.0
    ) {
        self.label = label
        self.mode = mode
        self.isQuick = isQuick
        self.maxInitAbsTol = maxInitAbsTol
    }
}

extension SIMDBenchRunner {
    public static func runAll(
        mode: SIMDBenchMode = .coherent,
        width: SIMDVectorWidth = .lanes8,
        isQuick: Bool = false,
        retryBelowRatio: Double = 0.0
    ) -> [SIMDBenchmarkOutcome] {
        var outcomes: [SIMDBenchmarkOutcome] = []
        outcomes.reserveCapacity(SIMDOperationCategory.totalOperationCount)
        for category in SIMDOperationCategory.allCases {
            switch category {
            case .unary:
                for op in SIMDUnaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runWidthUnaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }

            case .binary:
                for op in SIMDBinaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runWidthBinaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }

            case .ternary:
                for op in SIMDTernaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runWidthTernaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }

            case .dualUnary:
                for op in SIMDDualUnaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            runWidthDualUnaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }
            }
        }
        return outcomes
    }

    private static func withRetry(
        retryBelowRatio: Double,
        isQuick: Bool,
        run: () -> SIMDBenchmarkOutcome
    ) -> SIMDBenchmarkOutcome {
        let first = run()
        if !isQuick, retryBelowRatio > 0.0, first.ratio < retryBelowRatio {
            return run()
        }
        return first
    }

    public static func benchmarkedOperationNames(for category: SIMDOperationCategory) -> [String] {
        switch category {
        case .unary:
            let _: (SIMDUnaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runUnaryBenchmark
            let _: (SIMDUnaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runDivergentUnaryBenchmark
            return SIMDUnaryOperation.allCases.map(\.rawValue)

        case .binary:
            let _: (SIMDBinaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runBinaryBenchmark
            let _: (SIMDBinaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runDivergentBinaryBenchmark
            return SIMDBinaryOperation.allCases.map(\.rawValue)

        case .ternary:
            let _: (SIMDTernaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runTernaryBenchmark
            let _: (SIMDTernaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runDivergentTernaryBenchmark
            return SIMDTernaryOperation.allCases.map(\.rawValue)

        case .dualUnary:
            let _: (SIMDDualUnaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runDualUnaryBenchmark
            let _: (SIMDDualUnaryOperation, Bool) -> SIMDBenchmarkOutcome = Self.runDivergentDualUnaryBenchmark
            return SIMDDualUnaryOperation.allCases.map(\.rawValue)
        }
    }

    static let calibrationProbeIters = 10_000
    private static let targetTrialSeconds = 0.020
    private static let minCalibratedIters = 50_000
    private static let maxCalibratedIters = 20_000_000
    private static let quickIters = 50_000

    @inline(never)
    static func calibrateIterations(
        probeIters: Int, probeSec: Double, probeChecksum: Double, isQuick: Bool
    ) -> Int {
        let guardBit = probeChecksum.bitPattern == 0xDEAD_BEEF_CAFE_BABE ? 1 : 0
        if isQuick { return quickIters + guardBit }
        let safeSec = Swift.max(probeSec, 1.0e-6)
        let scaled = Int(Double(probeIters) * (targetTrialSeconds / safeSec)) + guardBit
        return Swift.min(Swift.max(scaled, minCalibratedIters), maxCalibratedIters)
    }

    #if canImport(simd)
        @inline(__always)
        static func runWidthUnary<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            initV: SIMD8<Double>,
            table: [SIMD8<Double>],
            swift: (V) -> V,
            apple: (V) -> V
        ) -> SIMDBenchmarkOutcome {
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let srcTable = spec.mode == .divergent ? table : SIMDBenchDivergentTables.coherentTable(from: initV)
            let buf = V.tableFrom8(srcTable)
            let swiftInit = swift(buf[0])
            let refInit = apple(buf[0])
            var iters = probe
            var swiftAcc = V.zero
            var refAcc = V.zero
            var samples: [(Double, Double)] = []
            samples.reserveCapacity(trials)
            for trial in 0...trials {
                let (sa, ss) = measureWidthUnaryBuf(iters: iters, table: buf, body: swift)
                let (ra, rs) = measureWidthUnaryBuf(iters: iters, table: buf, body: apple)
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

        @inline(never)
        private static func finalizeWidthOutcome<V: SIMDBenchDoubleVector>(
            _ spec: WidthBenchSpec,
            iters: Int,
            swiftInit: V,
            refInit: V,
            swiftAcc: V,
            refAcc: V,
            samples: [(Double, Double)]
        ) -> SIMDBenchmarkOutcome {
            SIMDBenchParity.buildOutcome(
                label: spec.label, baseline: .appleSIMD, iters: iters,
                vectors: SIMDBenchParity.ParityVectors(
                    swiftInit: swiftInit.toPadded8(), refInit: refInit.toPadded8(),
                    swiftAcc: swiftAcc.toPadded8(), refAcc: refAcc.toPadded8()
                ),
                timings: medianTimingPair(samples), maxInitULP: 16,
                maxInitAbsTol: spec.maxInitAbsTol, laneCount: V.benchWidth.laneCount
            )
        }
    #endif

    private static let widthMeasureMask = SIMDBenchDivergentTables.tableMask

    @inline(__always)
    private static func measureWidthUnaryBuf<V: SIMDBenchDoubleVector>(
        iters: Int, table: [V], body: (V) -> V
    ) -> (V, Double) {
        var accum = V.zero
        let elapsed: Double = table.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return 1.0e-9 }
            let start = threadCPUTimeNanoseconds()
            for idx in 0..<iters { accum += body(base[idx & widthMeasureMask]) }
            let end = threadCPUTimeNanoseconds()
            return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
        }
        return (accum, elapsed)
    }

    @inline(__always)
    static func measureWidthBinaryBuf<V: SIMDBenchDoubleVector>(
        iters: Int, aTable: [V], bTable: [V], body: (V, V) -> V
    ) -> (V, Double) {
        var accum = V.zero
        let elapsed: Double = aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress else { return 1.0e-9 }
                let start = threadCPUTimeNanoseconds()
                for idx in 0..<iters {
                    let slot = idx & widthMeasureMask
                    accum += body(aBase[slot], bBase[slot])
                }
                let end = threadCPUTimeNanoseconds()
                return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            }
        }
        return (accum, elapsed)
    }

    @inline(__always)
    static func measureWidthTernaryBuf<V: SIMDBenchDoubleVector>(
        iters: Int, aTable: [V], bTable: [V], cTable: [V], body: (V, V, V) -> V
    ) -> (V, Double) {
        var accum = V.zero
        let elapsed: Double = aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                cTable.withUnsafeBufferPointer { cBuf in
                    guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress, let cBase = cBuf.baseAddress
                    else { return 1.0e-9 }
                    let start = threadCPUTimeNanoseconds()
                    for idx in 0..<iters {
                        let slot = idx & widthMeasureMask
                        accum += body(aBase[slot], bBase[slot], cBase[slot])
                    }
                    let end = threadCPUTimeNanoseconds()
                    return end > start ? Double(end - start) / 1.0e9 : 1.0e-9
                }
            }
        }
        return (accum, elapsed)
    }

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
            let probe = spec.isQuick ? 5000 : calibrationProbeIters
            let trials = spec.isQuick ? 1 : 5
            let srcA = spec.mode == .divergent ? aTable : SIMDBenchDivergentTables.coherentTable(from: aInit)
            let srcB = spec.mode == .divergent ? bTable : SIMDBenchDivergentTables.constantTable(from: bInit)
            let aBuf = V.tableFrom8(srcA)
            let bBuf = V.tableFrom8(srcB)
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

extension SIMDBenchDoubleVector {
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self] { t.map { from8($0) } }

    static func flatten(_ t: [Self]) -> [Double] {
        let lanes = benchWidth.laneCount
        var flat: [Double] = []
        flat.reserveCapacity(t.count * lanes)
        for v in t {
            for lane in 0..<lanes { flat.append(v[lane]) }
        }
        return flat
    }

    static func fromArray(_ arr: [Double]) -> Self {
        var out = Self.zero
        for lane in 0..<benchWidth.laneCount { out[lane] = arr[lane] }
        return out
    }
}

extension SIMD2: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes2 }
    static func from8(_ v: SIMD8<Double>) -> Self { v.lowHalf.lowHalf }
    func toPadded8() -> SIMD8<Double> { SIMD8(lowHalf: SIMD4(lowHalf: self, highHalf: .zero), highHalf: .zero) }
}

extension SIMD4: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes4 }
    static func from8(_ v: SIMD8<Double>) -> Self { v.lowHalf }
    func toPadded8() -> SIMD8<Double> { SIMD8(lowHalf: self, highHalf: .zero) }
}

extension SIMD8: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes8 }
    static func from8(_ v: SIMD8<Double>) -> Self { v }
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self] { t }
    func toPadded8() -> SIMD8<Double> { self }
}
