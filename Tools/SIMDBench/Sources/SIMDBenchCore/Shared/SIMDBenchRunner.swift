public import SwiftSIMDMathTestSupport

public enum SIMDBenchRunner: Sendable {
    @inline(never)
    private static func medianTimingPair(_ samples: [(Double, Double)]) -> (Double, Double) {
        let ordered = samples.sorted { ($0.1 / $0.0) < ($1.1 / $1.0) }
        return ordered[ordered.count / 2]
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
            return SIMDBenchClock.measureSeconds {
                var accum = V.zero
                for idx in 0..<iters { accum += V.applyUnary(K.self, base[idx & Self.widthMeasureMask]) }
                return accum
            }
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
            return SIMDBenchClock.measureSeconds {
                var accFirst = V.zero
                var accSecond = V.zero
                for idx in 0..<iters {
                    let pair = V.applyDualUnary(K.self, base[idx & Self.widthMeasureMask])
                    accFirst += pair.first
                    accSecond += pair.second
                }
                return SIMDBenchDualPair(first: accFirst, second: accSecond)
            }
        }
    }

    @inline(never)
    static func measureBinaryBuf<V: SIMDBenchDoubleVector, K: SIMDBenchBinaryKernel>(
        _: K.Type, iters: Int, aTable: [V], bTable: [V]
    ) -> (V, Double) {
        aTable.withUnsafeBufferPointer { aBuf in
            bTable.withUnsafeBufferPointer { bBuf in
                guard let aBase = aBuf.baseAddress, let bBase = bBuf.baseAddress else { return (.zero, 1.0e-9) }
                return SIMDBenchClock.measureSeconds {
                    var accum = V.zero
                    for idx in 0..<iters {
                        let slot = idx & Self.widthMeasureMask
                        accum += V.applyBinary(K.self, aBase[slot], bBase[slot])
                    }
                    return accum
                }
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
                    return SIMDBenchClock.measureSeconds {
                        var accum = V.zero
                        for idx in 0..<iters {
                            let slot = idx & Self.widthMeasureMask
                            accum += V.applyTernary(K.self, aBase[slot], bBase[slot], cBase[slot])
                        }
                        return accum
                    }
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
        func run<S: SIMDBenchUnaryKernel>(_ s: S.Type) -> SIMDBenchmarkOutcome {
            Self.runUnaryOp(op, spec: spec, as: V.self, swift: s)
        }
        return switch op {
        case .exp: run(SwiftBenchExp.self)
        case .exp2: run(SwiftBenchExp2.self)
        case .exp10: run(SwiftBenchExp10.self)
        case .expm1: run(SwiftBenchExpm1.self)
        case .log: run(SwiftBenchLog.self)
        case .log2: run(SwiftBenchLog2.self)
        case .log10: run(SwiftBenchLog10.self)
        case .log1p: run(SwiftBenchLog1p.self)
        case .sin: run(SwiftBenchSin.self)
        case .cos: run(SwiftBenchCos.self)
        case .tan: run(SwiftBenchTan.self)
        case .asin: run(SwiftBenchAsin.self)
        case .acos: run(SwiftBenchAcos.self)
        case .atan: run(SwiftBenchAtan.self)
        case .sinpi: run(SwiftBenchSinpi.self)
        case .cospi: run(SwiftBenchCospi.self)
        case .tanpi: run(SwiftBenchTanpi.self)
        case .abs: run(SwiftBenchAbs.self)
        case .cbrt: run(SwiftBenchCbrt.self)
        case .sign: run(SwiftBenchSign.self)
        case .fract: run(SwiftBenchFract.self)
        case .sinh: run(SwiftBenchSinh.self)
        case .cosh: run(SwiftBenchCosh.self)
        case .tanh: run(SwiftBenchTanh.self)
        case .asinh: run(SwiftBenchAsinh.self)
        case .acosh: run(SwiftBenchAcosh.self)
        case .atanh: run(SwiftBenchAtanh.self)
        case .erf: run(SwiftBenchErf.self)
        case .erfc: run(SwiftBenchErfc.self)
        case .tgamma: run(SwiftBenchTgamma.self)
        case .lgamma: run(SwiftBenchLgamma.self)
        }
    }

    @inline(never)
    private static func runUnaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchUnaryKernel>(
        _ op: SIMDUnaryOperation,
        spec: WidthBenchSpec,
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcTable =
            spec.mode == .divergent
            ? SIMDBenchInputTables.divergentUnaryTable(for: op)
            : SIMDBenchInputTables.coherentUnaryTable(for: op)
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
        func run<S: SIMDBenchBinaryKernel>(_ s: S.Type) -> SIMDBenchmarkOutcome {
            Self.runBinaryOp(op, spec: spec, as: V.self, swift: s)
        }
        return switch op {
        case .pow: run(SwiftBenchPow.self)
        case .atan2: run(SwiftBenchAtan2.self)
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
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let src =
            spec.mode == .divergent
            ? SIMDBenchInputTables.divergentBinaryTables(for: op)
            : SIMDBenchInputTables.coherentBinaryTables(for: op)
        let aBuf = V.tableFrom8(src.a)
        let bBuf = V.tableFrom8(src.b)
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
        return switch op {
        case .sincos: Self.runDualOp(op, spec: spec, as: V.self, swift: SwiftBenchSincos.self)
        case .sincospi: Self.runDualOp(op, spec: spec, as: V.self, swift: SwiftBenchSincospi.self)
        }
    }

    @inline(never)
    private static func runDualOp<V: SIMDBenchDoubleVector, S: SIMDBenchDualUnaryKernel>(
        _ op: SIMDDualUnaryOperation,
        spec: WidthBenchSpec,
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcTable =
            spec.mode == .divergent
            ? SIMDBenchInputTables.divergentDualUnaryTable(for: op)
            : SIMDBenchInputTables.coherentDualUnaryTable(for: op)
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
        return switch op {
        case .clamp: Self.runTernaryOp(op, spec: spec, as: V.self, swift: SwiftBenchClamp.self)
        case .clampPropagating: Self.runTernaryOp(op, spec: spec, as: V.self, swift: SwiftBenchClampPropagating.self)
        case .mix: Self.runTernaryOp(op, spec: spec, as: V.self, swift: SwiftBenchMix.self)
        case .smoothstep: Self.runTernaryOp(op, spec: spec, as: V.self, swift: SwiftBenchSmoothstep.self)
        }
    }

    @inline(never)
    private static func runTernaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchTernaryKernel>(
        _ op: SIMDTernaryOperation,
        spec: WidthBenchSpec,
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let src =
            spec.mode == .divergent
            ? SIMDBenchInputTables.divergentTernaryTables(for: op)
            : SIMDBenchInputTables.coherentTernaryTables(for: op)
        let aBuf = V.tableFrom8(src.a)
        let bBuf = V.tableFrom8(src.b)
        let cBuf = V.tableFrom8(src.c)
        let ref = Self.makeTernaryRefPlan(op, aTable: aBuf, bTable: bBuf, cTable: cBuf)
        return Self.runTrials(
            spec, swiftInit: V.applyTernary(S.self, aBuf[0], bBuf[0], cBuf[0]), ref: ref
        ) { iters in
            Self.measureTernaryBuf(S.self, iters: iters, aTable: aBuf, bTable: bBuf, cTable: cBuf)
        }
    }
}
