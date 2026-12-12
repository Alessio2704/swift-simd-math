public import SwiftSIMDMathTestSupport

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#else
    import Dispatch
#endif

public enum SIMDBenchRunner: Sendable {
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
                            Self.runUnaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }

            case .binary:
                for op in SIMDBinaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            Self.runBinaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }

            case .ternary:
                for op in SIMDTernaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            Self.runTernaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
                        })
                }

            case .dualUnary:
                for op in SIMDDualUnaryOperation.allCases {
                    outcomes.append(
                        withRetry(retryBelowRatio: retryBelowRatio, isQuick: isQuick) {
                            Self.runDualUnaryBenchmark(op, width: width, mode: mode, isQuick: isQuick)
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
            let _: (SIMDUnaryOperation, SIMDVectorWidth, SIMDBenchMode, Bool) -> SIMDBenchmarkOutcome =
                Self.runUnaryBenchmark
            return SIMDUnaryOperation.allCases.map(\.rawValue)

        case .binary:
            let _: (SIMDBinaryOperation, SIMDVectorWidth, SIMDBenchMode, Bool) -> SIMDBenchmarkOutcome =
                Self.runBinaryBenchmark
            return SIMDBinaryOperation.allCases.map(\.rawValue)

        case .ternary:
            let _: (SIMDTernaryOperation, SIMDVectorWidth, SIMDBenchMode, Bool) -> SIMDBenchmarkOutcome =
                Self.runTernaryBenchmark
            return SIMDTernaryOperation.allCases.map(\.rawValue)

        case .dualUnary:
            let _: (SIMDDualUnaryOperation, SIMDVectorWidth, SIMDBenchMode, Bool) -> SIMDBenchmarkOutcome =
                Self.runDualUnaryBenchmark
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

    private static let widthMeasureMask = SIMDBenchInputTables.tableMask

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

extension SIMDBenchRunner {
    // MARK: - Unary Benchmarks

    public static func runUnaryBenchmark(
        _ op: SIMDUnaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchUnary(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchUnary(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchUnary(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchUnary<V: SIMDBenchDoubleVector>(
        _ op: SIMDUnaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let boundedT = SIMDBenchInputTables.boundedSignedTable
        let posT = SIMDBenchInputTables.positiveRealTable
        let unitT = SIMDBenchInputTables.openUnitSignedTable
        let trigT = SIMDBenchInputTables.trigPoleSafeTable
        let aboveOneT = SIMDBenchInputTables.aboveOneTable
        let erfT = SIMDBenchInputTables.erfTable
        let gammaT = SIMDBenchInputTables.gammaPoleSafeTable
        func run<S: SIMDBenchUnaryKernel>(
            _ v: SIMD8<Double>, _ t: [SIMD8<Double>], _ s: S.Type
        ) -> SIMDBenchmarkOutcome {
            Self.runUnaryOp(op, spec: spec, initV: v, table: t, as: V.self, swift: s)
        }
        return switch op {
        case .exp: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchExp.self)
        case .exp2: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchExp2.self)
        case .exp10: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchExp10.self)
        case .expm1: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchExpm1.self)
        case .log: run(SIMDBenchInputTables.positiveRealSeed, posT, SwiftBenchLog.self)
        case .log2: run(SIMDBenchInputTables.positiveRealSeed, posT, SwiftBenchLog2.self)
        case .log10: run(SIMDBenchInputTables.positiveRealSeed, posT, SwiftBenchLog10.self)
        case .log1p: run(SIMDBenchInputTables.openUnitSignedSeed, unitT, SwiftBenchLog1p.self)
        case .sin: run(SIMDBenchInputTables.trigPoleSafeSeed, trigT, SwiftBenchSin.self)
        case .cos: run(SIMDBenchInputTables.trigPoleSafeSeed, trigT, SwiftBenchCos.self)
        case .tan: run(SIMDBenchInputTables.trigPoleSafeSeed, trigT, SwiftBenchTan.self)
        case .asin: run(SIMDBenchInputTables.openUnitSignedSeed, unitT, SwiftBenchAsin.self)
        case .acos: run(SIMDBenchInputTables.openUnitSignedSeed, unitT, SwiftBenchAcos.self)
        case .atan: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchAtan.self)
        case .sinpi: run(SIMDBenchInputTables.trigPoleSafeSeed, trigT, SwiftBenchSinpi.self)
        case .cospi: run(SIMDBenchInputTables.trigPoleSafeSeed, trigT, SwiftBenchCospi.self)
        case .tanpi: run(SIMDBenchInputTables.trigPoleSafeSeed, trigT, SwiftBenchTanpi.self)
        case .abs: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchAbs.self)
        case .cbrt: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchCbrt.self)
        case .sign: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchSign.self)
        case .fract: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchFract.self)
        case .sinh: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchSinh.self)
        case .cosh: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchCosh.self)
        case .tanh: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchTanh.self)
        case .asinh: run(SIMDBenchInputTables.boundedSignedSeed, boundedT, SwiftBenchAsinh.self)
        case .acosh: run(SIMDBenchInputTables.aboveOneSeed, aboveOneT, SwiftBenchAcosh.self)
        case .atanh: run(SIMDBenchInputTables.openUnitSignedSeed, unitT, SwiftBenchAtanh.self)
        case .erf: run(SIMDBenchInputTables.erfSeed, erfT, SwiftBenchErf.self)
        case .erfc: run(SIMDBenchInputTables.erfSeed, erfT, SwiftBenchErfc.self)
        case .tgamma: run(SIMDBenchInputTables.gammaPoleSafeSeed, gammaT, SwiftBenchTgamma.self)
        case .lgamma: run(SIMDBenchInputTables.gammaPoleSafeSeed, gammaT, SwiftBenchLgamma.self)
        }
    }

    @inline(never)
    private static func runUnaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchUnaryKernel>(
        _ op: SIMDUnaryOperation,
        spec: WidthBenchSpec,
        initV: SIMD8<Double>,
        table: [SIMD8<Double>],
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcTable = spec.mode == .divergent ? table : SIMDBenchInputTables.coherentTable(from: initV)
        let buf = V.tableFrom8(srcTable)
        let ref = Self.makeUnaryRefPlan(op, table: buf)
        return Self.runTrials(spec, swiftInit: V.applyUnary(S.self, buf[0]), ref: ref) { iters in
            Self.measureUnaryBuf(S.self, iters: iters, table: buf)
        }
    }

    // MARK: - Binary Benchmarks

    public static func runBinaryBenchmark(
        _ op: SIMDBinaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchBinary(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchBinary(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchBinary(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchBinary<V: SIMDBenchDoubleVector>(
        _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let boundedT = SIMDBenchInputTables.boundedSignedTable
        let rhsT = SIMDBenchInputTables.binaryRhsTable
        func run<S: SIMDBenchBinaryKernel>(
            a: SIMD8<Double> = SIMDBenchInputTables.boundedSignedSeed,
            b: SIMD8<Double> = SIMDBenchInputTables.binaryRhsSeed,
            aT: [SIMD8<Double>] = boundedT, bT: [SIMD8<Double>] = rhsT,
            _ s: S.Type
        ) -> SIMDBenchmarkOutcome {
            Self.runBinaryOp(op, spec: spec, aInit: a, bInit: b, aTable: aT, bTable: bT, as: V.self, swift: s)
        }
        return switch op {
        case .pow:
            run(
                a: SIMDBenchInputTables.powBaseSeed, b: SIMDBenchInputTables.powExpSeed,
                aT: SIMDBenchInputTables.powBaseTable, bT: SIMDBenchInputTables.powExpTable,
                SwiftBenchPow.self
            )

        case .atan2:
            run(
                a: SIMDBenchInputTables.trigPoleSafeSeed, aT: SIMDBenchInputTables.trigPoleSafeTable,
                SwiftBenchAtan2.self)

        case .hypot: run(SwiftBenchHypot.self)
        case .min: run(SwiftBenchMin.self)
        case .max: run(SwiftBenchMax.self)
        case .minimum: run(SwiftBenchMinimum.self)
        case .maximum: run(SwiftBenchMaximum.self)
        case .step: run(SwiftBenchStep.self)
        }
    }

    @inline(never)
    private static func runBinaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchBinaryKernel>(
        _ op: SIMDBinaryOperation,
        spec: WidthBenchSpec,
        aInit: SIMD8<Double>,
        bInit: SIMD8<Double>,
        aTable: [SIMD8<Double>],
        bTable: [SIMD8<Double>],
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcA = spec.mode == .divergent ? aTable : SIMDBenchInputTables.coherentTable(from: aInit)
        let srcB = spec.mode == .divergent ? bTable : SIMDBenchInputTables.constantTable(from: bInit)
        let aBuf = V.tableFrom8(srcA)
        let bBuf = V.tableFrom8(srcB)
        let ref = Self.makeBinaryRefPlan(op, aTable: aBuf, bTable: bBuf)
        return Self.runTrials(spec, swiftInit: V.applyBinary(S.self, aBuf[0], bBuf[0]), ref: ref) { iters in
            Self.measureBinaryBuf(S.self, iters: iters, aTable: aBuf, bTable: bBuf)
        }
    }

    // MARK: - Dual-Unary Benchmarks

    public static func runDualUnaryBenchmark(
        _ op: SIMDDualUnaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchDual(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchDual(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchDual(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchDual<V: SIMDBenchDoubleVector>(
        _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let trigT = SIMDBenchInputTables.trigPoleSafeTable
        return switch op {
        case .sincos: Self.runDualOp(op, spec: spec, table: trigT, as: V.self, swift: SwiftBenchSincos.self)
        case .sincospi: Self.runDualOp(op, spec: spec, table: trigT, as: V.self, swift: SwiftBenchSincospi.self)
        }
    }

    @inline(never)
    private static func runDualOp<V: SIMDBenchDoubleVector, S: SIMDBenchDualUnaryKernel>(
        _ op: SIMDDualUnaryOperation,
        spec: WidthBenchSpec,
        table: [SIMD8<Double>],
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcTable =
            spec.mode == .divergent
            ? table : SIMDBenchInputTables.coherentTable(from: SIMDBenchInputTables.trigPoleSafeSeed)
        let buf = V.tableFrom8(srcTable)
        let ref = Self.makeDualRefPlan(op, table: buf)
        let initPair = V.applyDualUnary(S.self, buf[0])
        return Self.runDualTrials(
            spec,
            swiftInit: SIMDBenchDualPair(first: initPair.first, second: initPair.second),
            ref: ref
        ) { iters in
            Self.measureDualUnaryBuf(S.self, iters: iters, table: buf)
        }
    }

    // MARK: - Ternary Benchmarks

    public static func runTernaryBenchmark(
        _ op: SIMDTernaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchTernary(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchTernary(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchTernary(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchTernary<V: SIMDBenchDoubleVector>(
        _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let boundedT = SIMDBenchInputTables.boundedSignedTable
        let loT = SIMDBenchInputTables.rangeLoTable
        let hiT = SIMDBenchInputTables.rangeHiTable
        let tT = SIMDBenchInputTables.unitIntervalTable
        func run<S: SIMDBenchTernaryKernel>(
            b: SIMD8<Double> = SIMDBenchInputTables.rangeLoSeed,
            c: SIMD8<Double> = SIMDBenchInputTables.rangeHiSeed,
            bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
            _ s: S.Type
        ) -> SIMDBenchmarkOutcome {
            Self.runTernaryOp(
                op, spec: spec, inputs: (SIMDBenchInputTables.boundedSignedSeed, b, c), tables: (boundedT, bT, cT),
                as: V.self, swift: s
            )
        }
        return switch op {
        case .clamp: run(SwiftBenchClamp.self)
        case .clampPropagating: run(SwiftBenchClampPropagating.self)

        case .mix:
            run(
                b: SIMDBenchInputTables.binaryRhsSeed, c: SIMDBenchInputTables.unitIntervalSeed,
                bT: SIMDBenchInputTables.binaryRhsTable, cT: tT,
                SwiftBenchMix.self
            )

        case .smoothstep: run(SwiftBenchSmoothstep.self)
        }
    }

    @inline(never)
    private static func runTernaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchTernaryKernel>(
        _ op: SIMDTernaryOperation,
        spec: WidthBenchSpec,
        inputs: (aInit: SIMD8<Double>, bInit: SIMD8<Double>, cInit: SIMD8<Double>),
        tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcA =
            spec.mode == .divergent ? tables.aTable : SIMDBenchInputTables.coherentTable(from: inputs.aInit)
        let srcB =
            spec.mode == .divergent ? tables.bTable : SIMDBenchInputTables.constantTable(from: inputs.bInit)
        let srcC =
            spec.mode == .divergent ? tables.cTable : SIMDBenchInputTables.constantTable(from: inputs.cInit)
        let aBuf = V.tableFrom8(srcA)
        let bBuf = V.tableFrom8(srcB)
        let cBuf = V.tableFrom8(srcC)
        let ref = Self.makeTernaryRefPlan(op, aTable: aBuf, bTable: bBuf, cTable: cBuf)
        return Self.runTrials(
            spec, swiftInit: V.applyTernary(S.self, aBuf[0], bBuf[0], cBuf[0]), ref: ref
        ) { iters in
            Self.measureTernaryBuf(S.self, iters: iters, aTable: aBuf, bTable: bBuf, cTable: cBuf)
        }
    }
}
