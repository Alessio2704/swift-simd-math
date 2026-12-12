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
}

struct SIMDBenchDualPair<V: SIMDBenchDoubleVector> {
    var first: V
    var second: V
}

struct SIMDBenchRefPlan<V: SIMDBenchDoubleVector> {
    let baseline: SIMDBaselineKind
    let refInit: V
    let measureRef: (Int) -> (V, Double)
}

struct SIMDBenchDualRefPlan<V: SIMDBenchDoubleVector> {
    let baseline: SIMDBaselineKind
    let refInit: SIMDBenchDualPair<V>
    let measureRef: (Int) -> (SIMDBenchDualPair<V>, Double)
}

protocol SIMDBenchDoubleVector: SIMD where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { get }
    static func from8(_ v: SIMD8<Double>) -> Self
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self]
    func toPadded8() -> SIMD8<Double>
    static func + (lhs: Self, rhs: Self) -> Self
    static func += (lhs: inout Self, rhs: Self)
    static func applyUnary<K: SIMDBenchUnaryKernel>(_: K.Type, _ x: Self) -> Self
    static func applyBinary<K: SIMDBenchBinaryKernel>(_: K.Type, _ a: Self, _ b: Self) -> Self
    static func applyTernary<K: SIMDBenchTernaryKernel>(_: K.Type, _ a: Self, _ b: Self, _ c: Self) -> Self
    static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_: K.Type, _ x: Self) -> (first: Self, second: Self)
}

struct WidthBenchSpec {
    let label: String
    let mode: SIMDBenchMode
    let isQuick: Bool

    init(
        _ label: String,
        mode: SIMDBenchMode,
        isQuick: Bool
    ) {
        self.label = label
        self.mode = mode
        self.isQuick = isQuick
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

    @inline(never)
    static func runTrials<V: SIMDBenchDoubleVector>(
        _ spec: WidthBenchSpec,
        swiftInit: V,
        ref: SIMDBenchRefPlan<V>,
        measureSwift: (Int) -> (V, Double)
    ) -> SIMDBenchmarkOutcome {
        let probe = spec.isQuick ? 5000 : Self.calibrationProbeIters
        let trials = spec.isQuick ? 1 : 5
        var iters = probe
        var swiftAcc = V.zero
        var refAcc = V.zero
        var samples: [(Double, Double)] = []
        samples.reserveCapacity(trials)
        for trial in 0...trials {
            let (sa, ss) = measureSwift(iters)
            let (ra, rs) = ref.measureRef(iters)
            if trial == 0 {
                iters = Self.calibrateIterations(
                    probeIters: probe, probeSec: Swift.max(ss, rs),
                    probeChecksum: sa.sum() + ra.sum(), isQuick: spec.isQuick
                )
            } else {
                swiftAcc += sa
                refAcc += ra
                samples.append((ss, rs))
            }
        }
        return SIMDBenchParity.buildOutcome(
            label: spec.label, baseline: ref.baseline, iters: iters,
            vectors: SIMDBenchParity.ParityVectors(
                swiftInit: swiftInit.toPadded8(), refInit: ref.refInit.toPadded8(),
                swiftAcc: swiftAcc.toPadded8(), refAcc: refAcc.toPadded8()
            ),
            timings: Self.medianTimingPair(samples), maxInitULP: 16,
            laneCount: V.benchWidth.laneCount
        )
    }

    @inline(never)
    static func runDualTrials<V: SIMDBenchDoubleVector>(
        _ spec: WidthBenchSpec,
        swiftInit: SIMDBenchDualPair<V>,
        ref: SIMDBenchDualRefPlan<V>,
        measureSwift: (Int) -> (SIMDBenchDualPair<V>, Double)
    ) -> SIMDBenchmarkOutcome {
        let probe = spec.isQuick ? 5000 : Self.calibrationProbeIters
        let trials = spec.isQuick ? 1 : 5
        var iters = probe
        var swiftAcc = SIMDBenchDualPair<V>(first: .zero, second: .zero)
        var refAcc = SIMDBenchDualPair<V>(first: .zero, second: .zero)
        var samples: [(Double, Double)] = []
        samples.reserveCapacity(trials)
        for trial in 0...trials {
            let (sa, ss) = measureSwift(iters)
            let (ra, rs) = ref.measureRef(iters)
            if trial == 0 {
                iters = Self.calibrateIterations(
                    probeIters: probe, probeSec: Swift.max(ss, rs),
                    probeChecksum: sa.first.sum() + sa.second.sum() + ra.first.sum() + ra.second.sum(),
                    isQuick: spec.isQuick
                )
            } else {
                swiftAcc.first += sa.first
                swiftAcc.second += sa.second
                refAcc.first += ra.first
                refAcc.second += ra.second
                samples.append((ss, rs))
            }
        }
        return SIMDBenchParity.buildDualOutcome(
            label: spec.label, baseline: ref.baseline, iters: iters,
            vectors: SIMDBenchParity.DualParityVectors(
                swiftInitFirst: swiftInit.first.toPadded8(),
                swiftInitSecond: swiftInit.second.toPadded8(),
                refInitFirst: ref.refInit.first.toPadded8(),
                refInitSecond: ref.refInit.second.toPadded8(),
                swiftAccFirst: swiftAcc.first.toPadded8(),
                swiftAccSecond: swiftAcc.second.toPadded8(),
                refAccFirst: refAcc.first.toPadded8(),
                refAccSecond: refAcc.second.toPadded8()
            ),
            timings: Self.medianTimingPair(samples), maxInitULP: 16,
            laneCount: V.benchWidth.laneCount
        )
    }

    private static let widthMeasureMask = SIMDBenchDivergentTables.tableMask

    @inline(never)
    static func measureUnaryBuf<V: SIMDBenchDoubleVector, K: SIMDBenchUnaryKernel>(
        _: K.Type, iters: Int, table: [V]
    ) -> (V, Double) {
        table.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return (.zero, 1.0e-9) }
            var accum = V.zero
            let start = Self.threadCPUTimeNanoseconds()
            for idx in 0..<iters { accum += V.applyUnary(K.self, base[idx & Self.widthMeasureMask]) }
            let end = Self.threadCPUTimeNanoseconds()
            return (accum, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }
    }

    @inline(never)
    static func measureDualUnaryBuf<V: SIMDBenchDoubleVector, K: SIMDBenchDualUnaryKernel>(
        _: K.Type, iters: Int, table: [V]
    ) -> (SIMDBenchDualPair<V>, Double) {
        table.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else {
                return (SIMDBenchDualPair(first: .zero, second: .zero), 1.0e-9)
            }
            var accFirst = V.zero
            var accSecond = V.zero
            let start = Self.threadCPUTimeNanoseconds()
            for idx in 0..<iters {
                let pair = V.applyDualUnary(K.self, base[idx & Self.widthMeasureMask])
                accFirst += pair.first
                accSecond += pair.second
            }
            let end = Self.threadCPUTimeNanoseconds()
            return (
                SIMDBenchDualPair(first: accFirst, second: accSecond),
                end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            )
        }
    }

    @inline(never)
    static func measureBinaryBuf<V: SIMDBenchDoubleVector, K: SIMDBenchBinaryKernel>(
        _: K.Type, iters: Int, aTable: [V], bTable: [V]
    ) -> (V, Double) {
        aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress else { return (.zero, 1.0e-9) }
                var accum = V.zero
                let start = Self.threadCPUTimeNanoseconds()
                for idx in 0..<iters {
                    let slot = idx & Self.widthMeasureMask
                    accum += V.applyBinary(K.self, aBase[slot], bBase[slot])
                }
                let end = Self.threadCPUTimeNanoseconds()
                return (accum, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
            }
        }
    }

    @inline(never)
    static func measureTernaryBuf<V: SIMDBenchDoubleVector, K: SIMDBenchTernaryKernel>(
        _: K.Type, iters: Int, aTable: [V], bTable: [V], cTable: [V]
    ) -> (V, Double) {
        aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                cTable.withUnsafeBufferPointer { cBuf in
                    guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress, let cBase = cBuf.baseAddress
                    else { return (.zero, 1.0e-9) }
                    var accum = V.zero
                    let start = Self.threadCPUTimeNanoseconds()
                    for idx in 0..<iters {
                        let slot = idx & Self.widthMeasureMask
                        accum += V.applyTernary(K.self, aBase[slot], bBase[slot], cBase[slot])
                    }
                    let end = Self.threadCPUTimeNanoseconds()
                    return (accum, end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
                }
            }
        }
    }
}

extension SIMDBenchDoubleVector {
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self] { t.map { from8($0) } }
}

extension SIMD2: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes2 }
    static func from8(_ v: SIMD8<Double>) -> Self { v.lowHalf.lowHalf }
    func toPadded8() -> SIMD8<Double> { SIMD8(lowHalf: SIMD4(lowHalf: self, highHalf: .zero), highHalf: .zero) }
    @inline(__always) static func applyUnary<K: SIMDBenchUnaryKernel>(_: K.Type, _ x: Self) -> Self { K.apply(x) }
    @inline(__always)
    static func applyBinary<K: SIMDBenchBinaryKernel>(_: K.Type, _ a: Self, _ b: Self) -> Self { K.apply(a, b) }
    @inline(__always)
    static func applyTernary<K: SIMDBenchTernaryKernel>(
        _: K.Type, _ a: Self, _ b: Self, _ c: Self
    ) -> Self { K.apply(a, b, c) }
    @inline(__always)
    static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_: K.Type, _ x: Self) -> (first: Self, second: Self) {
        K.apply(x)
    }
}

extension SIMD4: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes4 }
    static func from8(_ v: SIMD8<Double>) -> Self { v.lowHalf }
    func toPadded8() -> SIMD8<Double> { SIMD8(lowHalf: self, highHalf: .zero) }
    @inline(__always) static func applyUnary<K: SIMDBenchUnaryKernel>(_: K.Type, _ x: Self) -> Self { K.apply(x) }
    @inline(__always)
    static func applyBinary<K: SIMDBenchBinaryKernel>(_: K.Type, _ a: Self, _ b: Self) -> Self { K.apply(a, b) }
    @inline(__always)
    static func applyTernary<K: SIMDBenchTernaryKernel>(
        _: K.Type, _ a: Self, _ b: Self, _ c: Self
    ) -> Self { K.apply(a, b, c) }
    @inline(__always)
    static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_: K.Type, _ x: Self) -> (first: Self, second: Self) {
        K.apply(x)
    }
}

extension SIMD8: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes8 }
    static func from8(_ v: SIMD8<Double>) -> Self { v }
    static func tableFrom8(_ t: [SIMD8<Double>]) -> [Self] { t }
    func toPadded8() -> SIMD8<Double> { self }
    @inline(__always) static func applyUnary<K: SIMDBenchUnaryKernel>(_: K.Type, _ x: Self) -> Self { K.apply(x) }
    @inline(__always)
    static func applyBinary<K: SIMDBenchBinaryKernel>(_: K.Type, _ a: Self, _ b: Self) -> Self { K.apply(a, b) }
    @inline(__always)
    static func applyTernary<K: SIMDBenchTernaryKernel>(
        _: K.Type, _ a: Self, _ b: Self, _ c: Self
    ) -> Self { K.apply(a, b, c) }
    @inline(__always)
    static func applyDualUnary<K: SIMDBenchDualUnaryKernel>(_: K.Type, _ x: Self) -> (first: Self, second: Self) {
        K.apply(x)
    }
}
