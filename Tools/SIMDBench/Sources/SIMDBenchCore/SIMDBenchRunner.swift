public import SwiftSIMDMathTestSupport
public import _SIMDTesting

public enum SIMDBenchRunner: Sendable {
    private static let calibrationProbeIters = 10_000
    private static let targetTrialSeconds = 0.020
    private static let minCalibratedIters = 50_000
    private static let maxCalibratedIters = 20_000_000

    public static let defaultMinRatio = 0.90
    public static let defaultTrivialMinRatio = 0.75
    public static let defaultScalingMinRatio = 1.00
    public static let defaultWarnRatio = 1.10

    @inline(never)
    private static func medianTimingPair(
        _ samples: [(swiftSeconds: Double, baselineSeconds: Double)]
    ) -> (swiftSeconds: Double, baselineSeconds: Double) {
        let ordered = samples.sorted { lhs, rhs in
            (lhs.baselineSeconds / lhs.swiftSeconds) < (rhs.baselineSeconds / rhs.swiftSeconds)
        }
        return ordered[ordered.count / 2]
    }
}

package struct SIMDBenchRunConfig {
    package let operationName: String
    package let mode: SIMDBenchMode
    package let maxInitULP: UInt64
    package let isScalarOnlyBaseline: Bool
    package let resolvedBaseline: SIMDPerformanceBaseline

    package init(
        operationName: String,
        mode: SIMDBenchMode,
        maxInitULP: UInt64 = 16,
        isScalarOnlyBaseline: Bool = false,
        resolvedBaseline: SIMDPerformanceBaseline = .boostMath
    ) {
        self.operationName = operationName
        self.mode = mode
        self.maxInitULP = maxInitULP
        self.isScalarOnlyBaseline = isScalarOnlyBaseline
        self.resolvedBaseline = resolvedBaseline
    }
}

extension SIMDBenchRunner {
    public static func runAll(
        mode: SIMDBenchMode = .coherent,
        width: SIMDVectorWidth = .lanes8
    ) -> [SIMDBenchmarkOutcome] {
        SIMDOperation.allCases.map { Self.runBenchmark($0, width: .vector(width), mode: mode) }
    }

    public static func scalarOnlyOperations() -> [SIMDOperation] {
        SIMDOperation.allCases.filter { operation in
            operation.specMetadata.resolvedPerformanceBaseline.vectorization == .scalarOnly
        }
    }

    public static func runScalarBaselines(
        mode: SIMDBenchMode = .coherent
    ) -> [SIMDBenchmarkOutcome] {
        Self.scalarOnlyOperations().map { Self.runBenchmark($0, width: .scalar, mode: mode) }
    }

    public static func runBenchmark(
        _ op: SIMDOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent
    ) -> SIMDBenchmarkOutcome {
        Self.runBenchmark(op, width: .vector(width), mode: mode)
    }

    public static func runBenchmark(
        _ op: SIMDOperation,
        width: SIMDEvaluationWidth,
        mode: SIMDBenchMode = .coherent
    ) -> SIMDBenchmarkOutcome {
        let meta = op.specMetadata
        let resolved = meta.resolvedPerformanceBaseline
        let config = SIMDBenchRunConfig(
            operationName: op.rawValue,
            mode: mode,
            maxInitULP: Swift.max(16, meta.maxULP),
            isScalarOnlyBaseline: resolved.vectorization == .scalarOnly,
            resolvedBaseline: resolved
        )
        return switch width {
        case .scalar: Self.runScalarOperation(op, config: config)
        case .vector(.lanes2): Self.runOperation(op, config: config, vectorType: SIMD2<Double>.self)
        case .vector(.lanes4): Self.runOperation(op, config: config, vectorType: SIMD4<Double>.self)
        case .vector(.lanes8): Self.runOperation(op, config: config, vectorType: SIMD8<Double>.self)
        }
    }

    private static func runOperation<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        switch op {
        case let .unary(unaryOp): Self.runUnary(unaryOp, config: config, vectorType: Vector.self)
        case let .binary(binaryOp): Self.runBinary(binaryOp, config: config, vectorType: Vector.self)
        case let .ternary(ternaryOp): Self.runTernary(ternaryOp, config: config, vectorType: Vector.self)
        case let .dualUnary(dualOp): Self.runDualUnary(dualOp, config: config, vectorType: Vector.self)
        }
    }

    @inline(never)
    private static func calibrateIterations(
        probeIterations: Int,
        minIters: Int,
        slowestProbeSeconds: Double,
        probeChecksum: Double
    ) -> Int {
        let guardBit = probeChecksum.bitPattern == 0xDEAD_BEEF_CAFE_BABE ? 1 : 0
        let safeSeconds = Swift.max(slowestProbeSeconds, 1.0e-6)
        let scaledIterations = Int(Double(probeIterations) * (targetTrialSeconds / safeSeconds)) + guardBit
        return Swift.min(Swift.max(scaledIterations, minIters), maxCalibratedIters)
    }

    @inline(never)
    package static func runTrials<Output: SIMDBenchOutput>(
        _ config: SIMDBenchRunConfig,
        swiftInitialOutput: Output,
        baseline: SIMDBenchBaseline<Output>,
        measureSwift: (_ iterations: Int) -> (accumulator: Output, seconds: Double)
    ) -> SIMDBenchmarkOutcome {
        let probeIterations = config.isScalarOnlyBaseline ? 1000 : Self.calibrationProbeIters
        let minIters = config.isScalarOnlyBaseline ? 1000 : Self.minCalibratedIters
        let measuredTrials = 5
        var iterations = probeIterations
        var swiftAccumulator = Output.zero
        var baselineAccumulator = Output.zero
        var samples: [(swiftSeconds: Double, baselineSeconds: Double)] = []
        samples.reserveCapacity(measuredTrials)
        for trial in 0...measuredTrials {
            let swiftTrialAccumulator: Output
            let swiftSeconds: Double
            let baselineTrialAccumulator: Output
            let baselineSeconds: Double
            if trial.isMultiple(of: 2) {
                (swiftTrialAccumulator, swiftSeconds) = measureSwift(iterations)
                (baselineTrialAccumulator, baselineSeconds) = baseline.measure(iterations)
            } else {
                (baselineTrialAccumulator, baselineSeconds) = baseline.measure(iterations)
                (swiftTrialAccumulator, swiftSeconds) = measureSwift(iterations)
            }
            if trial == 0 {
                iterations = Self.calibrateIterations(
                    probeIterations: probeIterations,
                    minIters: minIters,
                    slowestProbeSeconds: Swift.max(swiftSeconds, baselineSeconds),
                    probeChecksum: swiftTrialAccumulator.checksumSum() + baselineTrialAccumulator.checksumSum()
                )
            } else {
                swiftAccumulator += swiftTrialAccumulator
                baselineAccumulator += baselineTrialAccumulator
                samples.append((swiftSeconds: swiftSeconds, baselineSeconds: baselineSeconds))
            }
        }
        let parity = swiftInitialOutput.verifyParity(
            against: baseline.initialOutput,
            swiftAccumulator: swiftAccumulator,
            baselineAccumulator: baselineAccumulator,
            maxInitULP: config.maxInitULP
        )
        return SIMDBenchParity.buildOutcome(
            label: config.operationName,
            baseline: baseline.kind,
            iterations: iterations,
            parity: parity,
            timings: Self.medianTimingPair(samples),
            laneCount: Output.laneCount
        )
    }

    @inline(never)
    package static func runScalingTrials<Output: SIMDBenchScalableOutput>(
        _ config: SIMDBenchRunConfig,
        swiftInitialOutput: Output,
        refInitialOutput: Output,
        measureSIMD: (_ iterations: Int) -> (accumulator: Output, seconds: Double),
        measureScalar: (_ scalarIterations: Int) -> (accumulator: Output.ScalarReduction, seconds: Double)
    ) -> SIMDBenchmarkOutcome {
        let lanes = Output.laneCount
        let probeIterations = config.isScalarOnlyBaseline ? 1000 : Self.calibrationProbeIters
        let minIters = config.isScalarOnlyBaseline ? 1000 : Self.minCalibratedIters
        let measuredTrials = 5
        var iterations = probeIterations
        var simdAcc = Output.zero
        var scalarAcc = Output.ScalarReduction.zero
        var samples: [(swiftSeconds: Double, baselineSeconds: Double)] = []
        samples.reserveCapacity(measuredTrials)
        for trial in 0...measuredTrials {
            let simdTrialAcc: Output
            let simdSeconds: Double
            let scalarTrialAcc: Output.ScalarReduction
            let scalarSeconds: Double
            if trial.isMultiple(of: 2) {
                (simdTrialAcc, simdSeconds) = measureSIMD(iterations)
                (scalarTrialAcc, scalarSeconds) = measureScalar(iterations * lanes)
            } else {
                (scalarTrialAcc, scalarSeconds) = measureScalar(iterations * lanes)
                (simdTrialAcc, simdSeconds) = measureSIMD(iterations)
            }
            if trial == 0 {
                iterations = Self.calibrateIterations(
                    probeIterations: probeIterations,
                    minIters: minIters,
                    slowestProbeSeconds: Swift.max(simdSeconds, scalarSeconds),
                    probeChecksum: simdTrialAcc.checksumSum() + scalarTrialAcc.checksumSum()
                )
            } else {
                simdAcc += simdTrialAcc
                scalarAcc += scalarTrialAcc
                samples.append((swiftSeconds: simdSeconds, baselineSeconds: scalarSeconds))
            }
        }
        let parity = swiftInitialOutput.verifyScalingParity(
            against: refInitialOutput,
            simdAccumulator: simdAcc,
            scalarAccumulator: scalarAcc,
            maxInitULP: config.maxInitULP
        )
        return SIMDBenchParity.buildOutcome(
            label: config.operationName,
            baseline: config.resolvedBaseline,
            comparisonKind: .scalarScaling,
            iterations: iterations,
            parity: parity,
            timings: Self.medianTimingPair(samples),
            laneCount: lanes
        )
    }

    @inline(never)
    private static func measureUnary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchUnaryKernel>(
        kernel _: Kernel.Type, iterations: Int, inputs: [Vector]
    ) -> (accumulator: Vector, seconds: Double) {
        inputs.withUnsafeBufferPointer { inputBuffer in
            guard let inputBase = inputBuffer.baseAddress else { return (.zero, 1.0e-9) }
            let measured = SIMDBenchClock.measureSeconds {
                var accumulator = Vector.zero
                for iteration in 0..<iterations {
                    accumulator += Vector.applyUnary(
                        Kernel.self, to: inputBase[iteration & SIMDBenchInputTables.tableMask])
                }
                return accumulator
            }
            return (accumulator: measured.result, seconds: measured.seconds)
        }
    }

    @inline(never)
    private static func measureDualUnary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchDualUnaryKernel>(
        kernel _: Kernel.Type, iterations: Int, inputs: [Vector]
    ) -> (accumulator: SIMDBenchDualOutput<Vector>, seconds: Double) {
        inputs.withUnsafeBufferPointer { inputBuffer in
            guard let inputBase = inputBuffer.baseAddress else {
                return (SIMDBenchDualOutput(first: .zero, second: .zero), 1.0e-9)
            }
            let measured = SIMDBenchClock.measureSeconds {
                var firstAccumulator = Vector.zero
                var secondAccumulator = Vector.zero
                for iteration in 0..<iterations {
                    let pair = Vector.applyDualUnary(
                        Kernel.self, to: inputBase[iteration & SIMDBenchInputTables.tableMask])
                    firstAccumulator += pair.first
                    secondAccumulator += pair.second
                }
                return SIMDBenchDualOutput(first: firstAccumulator, second: secondAccumulator)
            }
            return (accumulator: measured.result, seconds: measured.seconds)
        }
    }

    @inline(never)
    private static func measureBinary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchBinaryKernel>(
        kernel _: Kernel.Type, iterations: Int, lhsInputs: [Vector], rhsInputs: [Vector]
    ) -> (accumulator: Vector, seconds: Double) {
        lhsInputs.withUnsafeBufferPointer { lhsBuffer in
            rhsInputs.withUnsafeBufferPointer { rhsBuffer in
                guard let lhsBase = lhsBuffer.baseAddress, let rhsBase = rhsBuffer.baseAddress else {
                    return (.zero, 1.0e-9)
                }
                let measured = SIMDBenchClock.measureSeconds {
                    var accumulator = Vector.zero
                    for iteration in 0..<iterations {
                        let slot = iteration & SIMDBenchInputTables.tableMask
                        accumulator += Vector.applyBinary(Kernel.self, to: lhsBase[slot], rhsBase[slot])
                    }
                    return accumulator
                }
                return (accumulator: measured.result, seconds: measured.seconds)
            }
        }
    }

    @inline(never)
    private static func measureTernary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchTernaryKernel>(
        kernel _: Kernel.Type, iterations: Int, firstInputs: [Vector], secondInputs: [Vector], thirdInputs: [Vector]
    ) -> (accumulator: Vector, seconds: Double) {
        firstInputs.withUnsafeBufferPointer { firstBuffer in
            secondInputs.withUnsafeBufferPointer { secondBuffer in
                thirdInputs.withUnsafeBufferPointer { thirdBuffer in
                    guard let firstBase = firstBuffer.baseAddress,
                        let secondBase = secondBuffer.baseAddress,
                        let thirdBase = thirdBuffer.baseAddress
                    else { return (.zero, 1.0e-9) }
                    let measured = SIMDBenchClock.measureSeconds {
                        var accumulator = Vector.zero
                        for iteration in 0..<iterations {
                            let slot = iteration & SIMDBenchInputTables.tableMask
                            accumulator += Vector.applyTernary(
                                Kernel.self, to: firstBase[slot], secondBase[slot], thirdBase[slot]
                            )
                        }
                        return accumulator
                    }
                    return (accumulator: measured.result, seconds: measured.seconds)
                }
            }
        }
    }
}

extension SIMDBenchRunner {
    // MARK: - Kernel Dispatch Helpers

    protocol UnaryKernelAction {
        func run<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type) -> SIMDBenchmarkOutcome
    }

    private struct UnaryVectorAction<Vector: SIMDBenchDoubleVector>: UnaryKernelAction {
        let op: SIMDUnaryOperation
        let config: SIMDBenchRunConfig
        let inputs: [Vector]

        func run<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type) -> SIMDBenchmarkOutcome {
            if config.isScalarOnlyBaseline {
                let flatInputs = SIMDBenchRunner.flattenTable(inputs)
                let refInitial = Vector.fromScalars(
                    (0..<Vector.benchWidth.laneCount).map { Kernel.apply(inputs[0][$0]) }
                )
                return SIMDBenchRunner.runScalingTrials(
                    config,
                    swiftInitialOutput: Vector.applyUnary(kernel, to: inputs[0]),
                    refInitialOutput: refInitial,
                    measureSIMD: { iterations in
                        SIMDBenchRunner.measureUnary(kernel: kernel, iterations: iterations, inputs: inputs)
                    },
                    measureScalar: { iterations in
                        SIMDBenchRunner.measureScalarUnary(kernel: kernel, iterations: iterations, inputs: flatInputs)
                    }
                )
            }
            let baseline = SIMDBenchRunner.unaryBaseline(for: op, inputs: inputs)
            return SIMDBenchRunner.runTrials(
                config,
                swiftInitialOutput: Vector.applyUnary(kernel, to: inputs[0]),
                baseline: baseline
            ) { iterations in
                SIMDBenchRunner.measureUnary(kernel: kernel, iterations: iterations, inputs: inputs)
            }
        }
    }

    static func dispatchUnary<Action: UnaryKernelAction>(
        _ op: SIMDUnaryOperation, _ action: Action
    ) -> SIMDBenchmarkOutcome {
        switch op {
        case .exp: action.run(SwiftBenchExp.self)
        case .exp2: action.run(SwiftBenchExp2.self)
        case .exp10: action.run(SwiftBenchExp10.self)
        case .expm1: action.run(SwiftBenchExpm1.self)
        case .log: action.run(SwiftBenchLog.self)
        case .log2: action.run(SwiftBenchLog2.self)
        case .log10: action.run(SwiftBenchLog10.self)
        case .log1p: action.run(SwiftBenchLog1p.self)
        case .sin: action.run(SwiftBenchSin.self)
        case .cos: action.run(SwiftBenchCos.self)
        case .tan: action.run(SwiftBenchTan.self)
        case .asin: action.run(SwiftBenchAsin.self)
        case .acos: action.run(SwiftBenchAcos.self)
        case .atan: action.run(SwiftBenchAtan.self)
        case .sinpi: action.run(SwiftBenchSinpi.self)
        case .cospi: action.run(SwiftBenchCospi.self)
        case .tanpi: action.run(SwiftBenchTanpi.self)
        case .abs: action.run(SwiftBenchAbs.self)
        case .cbrt: action.run(SwiftBenchCbrt.self)
        case .rsqrt: action.run(SwiftBenchRsqrt.self)
        case .sign: action.run(SwiftBenchSign.self)
        case .fract: action.run(SwiftBenchFract.self)
        case .sinh: action.run(SwiftBenchSinh.self)
        case .cosh: action.run(SwiftBenchCosh.self)
        case .tanh: action.run(SwiftBenchTanh.self)
        case .asinh: action.run(SwiftBenchAsinh.self)
        case .acosh: action.run(SwiftBenchAcosh.self)
        case .atanh: action.run(SwiftBenchAtanh.self)
        case .erf: action.run(SwiftBenchErf.self)
        case .erfc: action.run(SwiftBenchErfc.self)
        case .erfinv: action.run(SwiftBenchErfinv.self)
        case .erfcinv: action.run(SwiftBenchErfcinv.self)
        case .tgamma: action.run(SwiftBenchTgamma.self)
        case .lgamma: action.run(SwiftBenchLgamma.self)
        }
    }

    // MARK: - Unary Benchmarks

    @inline(never)
    private static func runUnary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDUnaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneInputs =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentUnaryTable(for: op)
            : SIMDBenchInputTables.coherentUnaryTable(for: op)
        let inputs = Vector.sliceTable(eightLaneInputs)
        return Self.dispatchUnary(op, UnaryVectorAction(op: op, config: config, inputs: inputs))
    }

    // MARK: - Binary Benchmarks

    @inline(never)
    private static func runBinary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDBinaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneTables =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentBinaryTables(for: op)
            : SIMDBenchInputTables.coherentBinaryTables(for: op)
        let (lhsInputs, rhsInputs) = (Vector.sliceTable(eightLaneTables.a), Vector.sliceTable(eightLaneTables.b))
        func run<K: SIMDBenchBinaryKernel>(_ kernel: K.Type) -> SIMDBenchmarkOutcome {
            let swiftInit = Vector.applyBinary(kernel, to: lhsInputs[0], rhsInputs[0])
            if config.isScalarOnlyBaseline {
                let (flatLhs, flatRhs) = (Self.flattenTable(lhsInputs), Self.flattenTable(rhsInputs))
                let refInit = Vector.fromScalars(
                    (0..<Vector.benchWidth.laneCount).map { K.apply(lhsInputs[0][$0], rhsInputs[0][$0]) }
                )
                return Self.runScalingTrials(
                    config, swiftInitialOutput: swiftInit, refInitialOutput: refInit,
                    measureSIMD: { iters in
                        Self.measureBinary(
                            kernel: kernel, iterations: iters, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
                    },
                    measureScalar: { iters in
                        Self.measureScalarBinary(
                            kernel: kernel, iterations: iters, lhsInputs: flatLhs, rhsInputs: flatRhs
                        )
                    }
                )
            }
            let baseline = Self.binaryBaseline(for: op, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
            return Self.runTrials(config, swiftInitialOutput: swiftInit, baseline: baseline) { iters in
                Self.measureBinary(kernel: kernel, iterations: iters, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
            }
        }
        return switch op {
        case .pow: run(SwiftBenchPow.self)
        case .atan2: run(SwiftBenchAtan2.self)
        case .hypot: run(SwiftBenchHypot.self)
        case .min: run(SwiftBenchMin.self)
        case .max: run(SwiftBenchMax.self)
        case .step: run(SwiftBenchStep.self)
        case .lbeta: run(SwiftBenchLbeta.self)
        case .regularizedLowerGamma: run(SwiftBenchRegularizedLowerGamma.self)
        case .regularizedUpperGamma: run(SwiftBenchRegularizedUpperGamma.self)
        case .regularizedLowerGammaInv: run(SwiftBenchRegularizedLowerGammaInv.self)
        case .regularizedUpperGammaInv: run(SwiftBenchRegularizedUpperGammaInv.self)
        }
    }

    // MARK: - Dual-Unary Benchmarks

    @inline(never)
    private static func runDualUnary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDDualUnaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneInputs =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentDualUnaryTable(for: op)
            : SIMDBenchInputTables.coherentDualUnaryTable(for: op)
        let inputs = Vector.sliceTable(eightLaneInputs)
        func run<SwiftKernel: SIMDBenchDualUnaryKernel>(_ kernel: SwiftKernel.Type) -> SIMDBenchmarkOutcome {
            let initialPair = Vector.applyDualUnary(kernel, to: inputs[0])
            let swiftInitial = SIMDBenchDualOutput(first: initialPair.first, second: initialPair.second)
            if config.isScalarOnlyBaseline {
                let flatInputs = Self.flattenTable(inputs)
                let refPairs = (0..<Vector.benchWidth.laneCount).map { SwiftKernel.apply(inputs[0][$0]) }
                let refInitial = SIMDBenchDualOutput(
                    first: Vector.fromScalars(refPairs.map(\.first)),
                    second: Vector.fromScalars(refPairs.map(\.second))
                )
                return Self.runScalingTrials(
                    config,
                    swiftInitialOutput: swiftInitial,
                    refInitialOutput: refInitial,
                    measureSIMD: { iterations in
                        Self.measureDualUnary(kernel: kernel, iterations: iterations, inputs: inputs)
                    },
                    measureScalar: { iterations in
                        Self.measureScalarDualUnary(kernel: kernel, iterations: iterations, inputs: flatInputs)
                    }
                )
            }
            let baseline = Self.dualUnaryBaseline(for: op, inputs: inputs)
            return Self.runTrials(
                config,
                swiftInitialOutput: swiftInitial,
                baseline: baseline
            ) { iterations in
                Self.measureDualUnary(kernel: kernel, iterations: iterations, inputs: inputs)
            }
        }
        return switch op {
        case .sincos: run(SwiftBenchSincos.self)
        case .sincospi: run(SwiftBenchSincospi.self)
        }
    }

    // MARK: - Ternary Benchmarks

    @inline(never)
    private static func runTernary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDTernaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneTables =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentTernaryTables(for: op)
            : SIMDBenchInputTables.coherentTernaryTables(for: op)
        let (firstInputs, secondInputs, thirdInputs) = (
            Vector.sliceTable(eightLaneTables.a),
            Vector.sliceTable(eightLaneTables.b),
            Vector.sliceTable(eightLaneTables.c)
        )
        func run<K: SIMDBenchTernaryKernel>(_ kernel: K.Type) -> SIMDBenchmarkOutcome {
            let swiftInit = Vector.applyTernary(kernel, to: firstInputs[0], secondInputs[0], thirdInputs[0])
            if config.isScalarOnlyBaseline {
                let (flatFirst, flatSecond, flatThird) = (
                    Self.flattenTable(firstInputs), Self.flattenTable(secondInputs), Self.flattenTable(thirdInputs)
                )
                let refInit = Vector.fromScalars(
                    (0..<Vector.benchWidth.laneCount).map { lane in
                        K.apply(firstInputs[0][lane], secondInputs[0][lane], thirdInputs[0][lane])
                    }
                )
                return Self.runScalingTrials(
                    config, swiftInitialOutput: swiftInit, refInitialOutput: refInit,
                    measureSIMD: { iters in
                        Self.measureTernary(
                            kernel: kernel, iterations: iters,
                            firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
                        )
                    },
                    measureScalar: { iters in
                        Self.measureScalarTernary(
                            kernel: kernel, iterations: iters,
                            firstInputs: flatFirst, secondInputs: flatSecond, thirdInputs: flatThird
                        )
                    }
                )
            }
            let baseline = Self.ternaryBaseline(
                for: op, firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
            )
            return Self.runTrials(config, swiftInitialOutput: swiftInit, baseline: baseline) { iters in
                Self.measureTernary(
                    kernel: kernel, iterations: iters,
                    firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
                )
            }
        }
        return switch op {
        case .clamp: run(SwiftBenchClamp.self)
        case .mix: run(SwiftBenchMix.self)
        case .smoothstep: run(SwiftBenchSmoothstep.self)
        case .regularizedIncompleteBeta: run(SwiftBenchRegularizedIncompleteBeta.self)
        case .regularizedIncompleteBetaInv: run(SwiftBenchRegularizedIncompleteBetaInv.self)
        }
    }
}
