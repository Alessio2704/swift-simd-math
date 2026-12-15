public import SwiftSIMDMathTestSupport

public enum SIMDBenchRunner: Sendable {
    private static let calibrationProbeIters = 10_000
    private static let targetTrialSeconds = 0.020
    private static let minCalibratedIters = 50_000
    private static let maxCalibratedIters = 20_000_000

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

protocol SIMDBenchOutput {
    static var zero: Self { get }
    static var laneCount: Int { get }
    static func += (lhs: inout Self, rhs: Self)
    func checksumSum() -> Double
    func verifyParity(
        against baselineInitial: Self,
        swiftAccumulator: Self,
        baselineAccumulator: Self,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult
}

struct SIMDBenchDualOutput<Vector: SIMDBenchDoubleVector>: SIMDBenchOutput {
    var first: Vector
    var second: Vector

    static var zero: Self { Self(first: .zero, second: .zero) }
    static var laneCount: Int { Vector.benchWidth.laneCount }

    static func += (lhs: inout Self, rhs: Self) {
        lhs.first += rhs.first
        lhs.second += rhs.second
    }

    func checksumSum() -> Double {
        first.sum() + second.sum()
    }

    func verifyParity(
        against baselineInitial: Self,
        swiftAccumulator: Self,
        baselineAccumulator: Self,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let firstParity = first.verifyParity(
            against: baselineInitial.first,
            swiftAccumulator: swiftAccumulator.first,
            baselineAccumulator: baselineAccumulator.first,
            maxInitULP: maxInitULP
        )
        let secondParity = second.verifyParity(
            against: baselineInitial.second,
            swiftAccumulator: swiftAccumulator.second,
            baselineAccumulator: baselineAccumulator.second,
            maxInitULP: maxInitULP
        )
        return SIMDBenchParity.ParityResult(
            passed: firstParity.passed && secondParity.passed,
            maxInitULP: Swift.max(firstParity.maxInitULP, secondParity.maxInitULP),
            maxAccRelDiff: Swift.max(firstParity.maxAccRelDiff, secondParity.maxAccRelDiff)
        )
    }
}

struct SIMDBenchBaselinePlan<Output: SIMDBenchOutput> {
    let baseline: SIMDBaselineKind
    let initialOutput: Output
    let measure: (_ iterations: Int) -> (accumulator: Output, seconds: Double)
}

protocol SIMDBenchDoubleVector: SIMD, SIMDBenchOutput where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { get }
    static func fromSIMD8(_ vector: SIMD8<Double>) -> Self
    static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self]
    func zeroPaddedToSIMD8() -> SIMD8<Double>
    static func applyUnary<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type, to input: Self) -> Self
    static func applyBinary<Kernel: SIMDBenchBinaryKernel>(_ kernel: Kernel.Type, to lhs: Self, _ rhs: Self) -> Self
    static func applyTernary<Kernel: SIMDBenchTernaryKernel>(
        _ kernel: Kernel.Type, to first: Self, _ second: Self, _ third: Self
    ) -> Self
    static func applyDualUnary<Kernel: SIMDBenchDualUnaryKernel>(
        _ kernel: Kernel.Type, to input: Self
    ) -> (first: Self, second: Self)
}

extension SIMDBenchDoubleVector {
    static var laneCount: Int { benchWidth.laneCount }

    func checksumSum() -> Double { sum() }

    func verifyParity(
        against baselineInitial: Self,
        swiftAccumulator: Self,
        baselineAccumulator: Self,
        maxInitULP: UInt64
    ) -> SIMDBenchParity.ParityResult {
        let lanes = Self.benchWidth.laneCount
        let initParity = SIMDBenchParity.verifyVectorParity(
            swift: zeroPaddedToSIMD8(),
            ref: baselineInitial.zeroPaddedToSIMD8(),
            maxULP: maxInitULP,
            laneCount: lanes
        )
        let accParity = SIMDBenchParity.verifyAccumulatorParity(
            swiftAcc: swiftAccumulator.zeroPaddedToSIMD8(),
            refAcc: baselineAccumulator.zeroPaddedToSIMD8(),
            laneCount: lanes
        )
        return SIMDBenchParity.ParityResult(
            passed: initParity.passed && accParity.passed,
            maxInitULP: initParity.maxObservedULP,
            maxAccRelDiff: accParity.maxRelDiff
        )
    }
}

struct SIMDBenchRunConfig {
    let operationName: String
    let mode: SIMDBenchMode
    let retryBelowRatio: Double

    init(
        _ operationName: String,
        mode: SIMDBenchMode,
        retryBelowRatio: Double = 0.0
    ) {
        self.operationName = operationName
        self.mode = mode
        self.retryBelowRatio = retryBelowRatio
    }
}

extension SIMDBenchRunner {
    public static func runAll(
        mode: SIMDBenchMode = .coherent,
        width: SIMDVectorWidth = .lanes8,
        retryBelowRatio: Double = 0.0
    ) -> [SIMDBenchmarkOutcome] {
        var outcomes: [SIMDBenchmarkOutcome] = []
        outcomes.reserveCapacity(SIMDOperationCategory.totalOperationCount)
        for category in SIMDOperationCategory.allCases {
            switch category {
            case .unary:
                for op in SIMDUnaryOperation.allCases {
                    outcomes.append(
                        Self.runUnaryBenchmark(
                            op, width: width, mode: mode, retryBelowRatio: retryBelowRatio
                        ))
                }

            case .binary:
                for op in SIMDBinaryOperation.allCases {
                    outcomes.append(
                        Self.runBinaryBenchmark(
                            op, width: width, mode: mode, retryBelowRatio: retryBelowRatio
                        ))
                }

            case .ternary:
                for op in SIMDTernaryOperation.allCases {
                    outcomes.append(
                        Self.runTernaryBenchmark(
                            op, width: width, mode: mode, retryBelowRatio: retryBelowRatio
                        ))
                }

            case .dualUnary:
                for op in SIMDDualUnaryOperation.allCases {
                    outcomes.append(
                        Self.runDualUnaryBenchmark(
                            op, width: width, mode: mode, retryBelowRatio: retryBelowRatio
                        ))
                }
            }
        }
        return outcomes
    }

    @inline(never)
    private static func calibrateIterations(
        probeIterations: Int, slowestProbeSeconds: Double, probeChecksum: Double
    ) -> Int {
        let guardBit = probeChecksum.bitPattern == 0xDEAD_BEEF_CAFE_BABE ? 1 : 0
        let safeSeconds = Swift.max(slowestProbeSeconds, 1.0e-6)
        let scaledIterations = Int(Double(probeIterations) * (targetTrialSeconds / safeSeconds)) + guardBit
        return Swift.min(Swift.max(scaledIterations, minCalibratedIters), maxCalibratedIters)
    }

    @inline(never)
    static func runTrials<Output: SIMDBenchOutput>(
        _ config: SIMDBenchRunConfig,
        swiftInitialOutput: Output,
        baseline: SIMDBenchBaselinePlan<Output>,
        measureSwift: (_ iterations: Int) -> (accumulator: Output, seconds: Double)
    ) -> SIMDBenchmarkOutcome {
        func executeTrials() -> SIMDBenchmarkOutcome {
            let probeIterations = Self.calibrationProbeIters
            let measuredTrials = 5
            var iterations = probeIterations
            var swiftAccumulator = Output.zero
            var baselineAccumulator = Output.zero
            var samples: [(swiftSeconds: Double, baselineSeconds: Double)] = []
            samples.reserveCapacity(measuredTrials)
            for trial in 0...measuredTrials {
                let (swiftTrialAccumulator, swiftSeconds) = measureSwift(iterations)
                let (baselineTrialAccumulator, baselineSeconds) = baseline.measure(iterations)
                if trial == 0 {
                    iterations = Self.calibrateIterations(
                        probeIterations: probeIterations,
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
                maxInitULP: 16
            )
            return SIMDBenchParity.buildOutcome(
                label: config.operationName,
                baseline: baseline.baseline,
                iterations: iterations,
                parity: parity,
                timings: Self.medianTimingPair(samples),
                laneCount: Output.laneCount
            )
        }

        let firstOutcome = executeTrials()
        if config.retryBelowRatio > 0.0, firstOutcome.ratio < config.retryBelowRatio {
            return executeTrials()
        }
        return firstOutcome
    }

    @inline(never)
    static func measureUnary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchUnaryKernel>(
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
    static func measureDualUnary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchDualUnaryKernel>(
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
    static func measureBinary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchBinaryKernel>(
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
    static func measureTernary<Vector: SIMDBenchDoubleVector, Kernel: SIMDBenchTernaryKernel>(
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

extension SIMDBenchDoubleVector {
    static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self] {
        eightLaneTable.map { fromSIMD8($0) }
    }
}

extension SIMD2: SIMDBenchOutput where Scalar == Double {}

extension SIMD2: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes2 }
    static func fromSIMD8(_ vector: SIMD8<Double>) -> Self { vector.lowHalf.lowHalf }
    func zeroPaddedToSIMD8() -> SIMD8<Double> {
        SIMD8(lowHalf: SIMD4(lowHalf: self, highHalf: .zero), highHalf: .zero)
    }
    @inline(__always)
    static func applyUnary<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type, to input: Self) -> Self {
        kernel.apply(input)
    }
    @inline(__always)
    static func applyBinary<Kernel: SIMDBenchBinaryKernel>(_ kernel: Kernel.Type, to lhs: Self, _ rhs: Self) -> Self {
        kernel.apply(lhs, rhs)
    }
    @inline(__always)
    static func applyTernary<Kernel: SIMDBenchTernaryKernel>(
        _ kernel: Kernel.Type, to first: Self, _ second: Self, _ third: Self
    ) -> Self { kernel.apply(first, second, third) }
    @inline(__always)
    static func applyDualUnary<Kernel: SIMDBenchDualUnaryKernel>(
        _ kernel: Kernel.Type, to input: Self
    ) -> (first: Self, second: Self) {
        kernel.apply(input)
    }
}

extension SIMD4: SIMDBenchOutput where Scalar == Double {}

extension SIMD4: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes4 }
    static func fromSIMD8(_ vector: SIMD8<Double>) -> Self { vector.lowHalf }
    func zeroPaddedToSIMD8() -> SIMD8<Double> { SIMD8(lowHalf: self, highHalf: .zero) }
    @inline(__always)
    static func applyUnary<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type, to input: Self) -> Self {
        kernel.apply(input)
    }
    @inline(__always)
    static func applyBinary<Kernel: SIMDBenchBinaryKernel>(_ kernel: Kernel.Type, to lhs: Self, _ rhs: Self) -> Self {
        kernel.apply(lhs, rhs)
    }
    @inline(__always)
    static func applyTernary<Kernel: SIMDBenchTernaryKernel>(
        _ kernel: Kernel.Type, to first: Self, _ second: Self, _ third: Self
    ) -> Self { kernel.apply(first, second, third) }
    @inline(__always)
    static func applyDualUnary<Kernel: SIMDBenchDualUnaryKernel>(
        _ kernel: Kernel.Type, to input: Self
    ) -> (first: Self, second: Self) {
        kernel.apply(input)
    }
}

extension SIMD8: SIMDBenchOutput where Scalar == Double {}

extension SIMD8: SIMDBenchDoubleVector where Scalar == Double {
    static var benchWidth: SIMDVectorWidth { .lanes8 }
    static func fromSIMD8(_ vector: SIMD8<Double>) -> Self { vector }
    static func sliceTable(_ eightLaneTable: [SIMD8<Double>]) -> [Self] { eightLaneTable }
    func zeroPaddedToSIMD8() -> SIMD8<Double> { self }
    @inline(__always)
    static func applyUnary<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type, to input: Self) -> Self {
        kernel.apply(input)
    }
    @inline(__always)
    static func applyBinary<Kernel: SIMDBenchBinaryKernel>(_ kernel: Kernel.Type, to lhs: Self, _ rhs: Self) -> Self {
        kernel.apply(lhs, rhs)
    }
    @inline(__always)
    static func applyTernary<Kernel: SIMDBenchTernaryKernel>(
        _ kernel: Kernel.Type, to first: Self, _ second: Self, _ third: Self
    ) -> Self { kernel.apply(first, second, third) }
    @inline(__always)
    static func applyDualUnary<Kernel: SIMDBenchDualUnaryKernel>(
        _ kernel: Kernel.Type, to input: Self
    ) -> (first: Self, second: Self) {
        kernel.apply(input)
    }
}

extension SIMDBenchRunner {
    // MARK: - Unary Benchmarks

    public static func runUnaryBenchmark(
        _ op: SIMDUnaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        retryBelowRatio: Double = 0.0
    ) -> SIMDBenchmarkOutcome {
        let config = SIMDBenchRunConfig(op.rawValue, mode: mode, retryBelowRatio: retryBelowRatio)
        return switch width {
        case .lanes2: Self.runUnary(op, config: config, vectorType: SIMD2<Double>.self)
        case .lanes4: Self.runUnary(op, config: config, vectorType: SIMD4<Double>.self)
        case .lanes8: Self.runUnary(op, config: config, vectorType: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func runUnary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDUnaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneInputs =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentUnaryTable(for: op)
            : SIMDBenchInputTables.coherentUnaryTable(for: op)
        let inputs = Vector.sliceTable(eightLaneInputs)
        let baselinePlan = Self.makeUnaryBaselinePlan(op, inputs: inputs)
        func run<SwiftKernel: SIMDBenchUnaryKernel>(_ kernel: SwiftKernel.Type) -> SIMDBenchmarkOutcome {
            Self.runTrials(
                config,
                swiftInitialOutput: Vector.applyUnary(kernel, to: inputs[0]),
                baseline: baselinePlan
            ) { iterations in
                Self.measureUnary(kernel: kernel, iterations: iterations, inputs: inputs)
            }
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

    // MARK: - Binary Benchmarks

    public static func runBinaryBenchmark(
        _ op: SIMDBinaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        retryBelowRatio: Double = 0.0
    ) -> SIMDBenchmarkOutcome {
        let config = SIMDBenchRunConfig(op.rawValue, mode: mode, retryBelowRatio: retryBelowRatio)
        return switch width {
        case .lanes2: Self.runBinary(op, config: config, vectorType: SIMD2<Double>.self)
        case .lanes4: Self.runBinary(op, config: config, vectorType: SIMD4<Double>.self)
        case .lanes8: Self.runBinary(op, config: config, vectorType: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func runBinary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDBinaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneTables =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentBinaryTables(for: op)
            : SIMDBenchInputTables.coherentBinaryTables(for: op)
        let lhsInputs = Vector.sliceTable(eightLaneTables.a)
        let rhsInputs = Vector.sliceTable(eightLaneTables.b)
        let baselinePlan = Self.makeBinaryBaselinePlan(op, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
        func run<SwiftKernel: SIMDBenchBinaryKernel>(_ kernel: SwiftKernel.Type) -> SIMDBenchmarkOutcome {
            Self.runTrials(
                config,
                swiftInitialOutput: Vector.applyBinary(kernel, to: lhsInputs[0], rhsInputs[0]),
                baseline: baselinePlan
            ) { iterations in
                Self.measureBinary(kernel: kernel, iterations: iterations, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
            }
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

    // MARK: - Dual-Unary Benchmarks

    public static func runDualUnaryBenchmark(
        _ op: SIMDDualUnaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        retryBelowRatio: Double = 0.0
    ) -> SIMDBenchmarkOutcome {
        let config = SIMDBenchRunConfig(op.rawValue, mode: mode, retryBelowRatio: retryBelowRatio)
        return switch width {
        case .lanes2: Self.runDualUnary(op, config: config, vectorType: SIMD2<Double>.self)
        case .lanes4: Self.runDualUnary(op, config: config, vectorType: SIMD4<Double>.self)
        case .lanes8: Self.runDualUnary(op, config: config, vectorType: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func runDualUnary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDDualUnaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneInputs =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentDualUnaryTable(for: op)
            : SIMDBenchInputTables.coherentDualUnaryTable(for: op)
        let inputs = Vector.sliceTable(eightLaneInputs)
        let baselinePlan = Self.makeDualBaselinePlan(op, inputs: inputs)
        func run<SwiftKernel: SIMDBenchDualUnaryKernel>(_ kernel: SwiftKernel.Type) -> SIMDBenchmarkOutcome {
            let initialPair = Vector.applyDualUnary(kernel, to: inputs[0])
            return Self.runTrials(
                config,
                swiftInitialOutput: SIMDBenchDualOutput(first: initialPair.first, second: initialPair.second),
                baseline: baselinePlan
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

    public static func runTernaryBenchmark(
        _ op: SIMDTernaryOperation,
        width: SIMDVectorWidth = .lanes8,
        mode: SIMDBenchMode = .coherent,
        retryBelowRatio: Double = 0.0
    ) -> SIMDBenchmarkOutcome {
        let config = SIMDBenchRunConfig(op.rawValue, mode: mode, retryBelowRatio: retryBelowRatio)
        return switch width {
        case .lanes2: Self.runTernary(op, config: config, vectorType: SIMD2<Double>.self)
        case .lanes4: Self.runTernary(op, config: config, vectorType: SIMD4<Double>.self)
        case .lanes8: Self.runTernary(op, config: config, vectorType: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func runTernary<Vector: SIMDBenchDoubleVector>(
        _ op: SIMDTernaryOperation, config: SIMDBenchRunConfig, vectorType _: Vector.Type
    ) -> SIMDBenchmarkOutcome {
        let eightLaneTables =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentTernaryTables(for: op)
            : SIMDBenchInputTables.coherentTernaryTables(for: op)
        let firstInputs = Vector.sliceTable(eightLaneTables.a)
        let secondInputs = Vector.sliceTable(eightLaneTables.b)
        let thirdInputs = Vector.sliceTable(eightLaneTables.c)
        let baselinePlan = Self.makeTernaryBaselinePlan(
            op, firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
        )
        func run<SwiftKernel: SIMDBenchTernaryKernel>(_ kernel: SwiftKernel.Type) -> SIMDBenchmarkOutcome {
            Self.runTrials(
                config,
                swiftInitialOutput: Vector.applyTernary(
                    kernel, to: firstInputs[0], secondInputs[0], thirdInputs[0]
                ),
                baseline: baselinePlan
            ) { iterations in
                Self.measureTernary(
                    kernel: kernel,
                    iterations: iterations,
                    firstInputs: firstInputs,
                    secondInputs: secondInputs,
                    thirdInputs: thirdInputs
                )
            }
        }
        return switch op {
        case .clamp: run(SwiftBenchClamp.self)
        case .clampPropagating: run(SwiftBenchClampPropagating.self)
        case .mix: run(SwiftBenchMix.self)
        case .smoothstep: run(SwiftBenchSmoothstep.self)
        }
    }
}
