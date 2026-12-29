import SwiftSIMDMathTestSupport
import _SIMDTesting

extension SIMDBenchRunner {
    static func runScalarOperation(
        _ op: SIMDOperation, config: SIMDBenchRunConfig
    ) -> SIMDBenchmarkOutcome {
        switch op {
        case let .unary(unaryOp): Self.runScalarUnary(unaryOp, config: config)
        case let .binary(binaryOp): Self.runScalarBinary(binaryOp, config: config)
        case let .ternary(ternaryOp): Self.runScalarTernary(ternaryOp, config: config)
        case let .dualUnary(dualOp): Self.runScalarDualUnary(dualOp, config: config)
        }
    }

    @inline(never)
    static func flattenTable<Vector: SIMDBenchDoubleVector>(_ table: [Vector]) -> [Double] {
        let lanes = Vector.benchWidth.laneCount
        var result: [Double] = []
        result.reserveCapacity(table.count * lanes)
        for vec in table {
            for lane in 0..<lanes {
                result.append(vec[lane])
            }
        }
        return result
    }

    @inline(never)
    static func measureScalarUnary<Kernel: SIMDBenchUnaryKernel>(
        kernel _: Kernel.Type, iterations: Int, inputs: [Double]
    ) -> (accumulator: Double, seconds: Double) {
        let mask = inputs.count - 1
        return inputs.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return (0.0, 1.0e-9) }
            let measured = SIMDBenchClock.measureSeconds {
                var acc = 0.0
                for iteration in 0..<iterations {
                    acc += Kernel.apply(base[iteration & mask])
                }
                return acc
            }
            return (accumulator: measured.result, seconds: measured.seconds)
        }
    }

    @inline(never)
    static func measureScalarDualUnary<Kernel: SIMDBenchDualUnaryKernel>(
        kernel _: Kernel.Type, iterations: Int, inputs: [Double]
    ) -> (accumulator: SIMDBenchDualOutput<Double>, seconds: Double) {
        let mask = inputs.count - 1
        return inputs.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else {
                return (SIMDBenchDualOutput(first: 0.0, second: 0.0), 1.0e-9)
            }
            let measured = SIMDBenchClock.measureSeconds {
                var firstAcc = 0.0
                var secondAcc = 0.0
                for iteration in 0..<iterations {
                    let pair = Kernel.apply(base[iteration & mask])
                    firstAcc += pair.first
                    secondAcc += pair.second
                }
                return SIMDBenchDualOutput(first: firstAcc, second: secondAcc)
            }
            return (accumulator: measured.result, seconds: measured.seconds)
        }
    }

    @inline(never)
    static func measureScalarBinary<Kernel: SIMDBenchBinaryKernel>(
        kernel _: Kernel.Type, iterations: Int, lhsInputs: [Double], rhsInputs: [Double]
    ) -> (accumulator: Double, seconds: Double) {
        let mask = lhsInputs.count - 1
        return lhsInputs.withUnsafeBufferPointer { lhsBuffer in
            rhsInputs.withUnsafeBufferPointer { rhsBuffer in
                guard let lhsBase = lhsBuffer.baseAddress, let rhsBase = rhsBuffer.baseAddress else {
                    return (0.0, 1.0e-9)
                }
                let measured = SIMDBenchClock.measureSeconds {
                    var acc = 0.0
                    for iteration in 0..<iterations {
                        let slot = iteration & mask
                        acc += Kernel.apply(lhsBase[slot], rhsBase[slot])
                    }
                    return acc
                }
                return (accumulator: measured.result, seconds: measured.seconds)
            }
        }
    }

    @inline(never)
    static func measureScalarTernary<Kernel: SIMDBenchTernaryKernel>(
        kernel _: Kernel.Type, iterations: Int, firstInputs: [Double], secondInputs: [Double], thirdInputs: [Double]
    ) -> (accumulator: Double, seconds: Double) {
        let mask = firstInputs.count - 1
        return firstInputs.withUnsafeBufferPointer { firstBuffer in
            secondInputs.withUnsafeBufferPointer { secondBuffer in
                thirdInputs.withUnsafeBufferPointer { thirdBuffer in
                    guard let firstBase = firstBuffer.baseAddress,
                        let secondBase = secondBuffer.baseAddress,
                        let thirdBase = thirdBuffer.baseAddress
                    else { return (0.0, 1.0e-9) }
                    let measured = SIMDBenchClock.measureSeconds {
                        var acc = 0.0
                        for iteration in 0..<iterations {
                            let slot = iteration & mask
                            acc += Kernel.apply(firstBase[slot], secondBase[slot], thirdBase[slot])
                        }
                        return acc
                    }
                    return (accumulator: measured.result, seconds: measured.seconds)
                }
            }
        }
    }

    private struct UnaryScalarAction: UnaryKernelAction {
        let config: SIMDBenchRunConfig
        let inputs: [Double]
        let baseline: SIMDBenchBaseline<Double>

        func run<Kernel: SIMDBenchUnaryKernel>(_ kernel: Kernel.Type) -> SIMDBenchmarkOutcome {
            SIMDBenchRunner.runTrials(
                config,
                swiftInitialOutput: Kernel.apply(inputs[0]),
                baseline: baseline
            ) { SIMDBenchRunner.measureScalarUnary(kernel: kernel, iterations: $0, inputs: inputs) }
        }
    }

    @inline(never)
    private static func runScalarUnary(
        _ op: SIMDUnaryOperation, config: SIMDBenchRunConfig
    ) -> SIMDBenchmarkOutcome {
        let eightLaneInputs =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentUnaryTable(for: op)
            : SIMDBenchInputTables.coherentUnaryTable(for: op)
        let inputs = Self.flattenTable(eightLaneInputs)
        let baseline = Self.scalarUnaryBaseline(for: op, inputs: inputs)
        return Self.dispatchUnary(op, UnaryScalarAction(config: config, inputs: inputs, baseline: baseline))
    }

    @inline(never)
    private static func runScalarBinary(
        _ op: SIMDBinaryOperation, config: SIMDBenchRunConfig
    ) -> SIMDBenchmarkOutcome {
        let eightLaneTables =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentBinaryTables(for: op)
            : SIMDBenchInputTables.coherentBinaryTables(for: op)
        let (lhsInputs, rhsInputs) = (Self.flattenTable(eightLaneTables.a), Self.flattenTable(eightLaneTables.b))
        let baseline = Self.scalarBinaryBaseline(for: op, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
        func run<K: SIMDBenchBinaryKernel>(_ kernel: K.Type) -> SIMDBenchmarkOutcome {
            let swiftInit = K.apply(lhsInputs[0], rhsInputs[0])
            return Self.runTrials(config, swiftInitialOutput: swiftInit, baseline: baseline) { iters in
                Self.measureScalarBinary(kernel: kernel, iterations: iters, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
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

    @inline(never)
    private static func runScalarDualUnary(
        _ op: SIMDDualUnaryOperation, config: SIMDBenchRunConfig
    ) -> SIMDBenchmarkOutcome {
        let eightLaneInputs =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentDualUnaryTable(for: op)
            : SIMDBenchInputTables.coherentDualUnaryTable(for: op)
        let inputs = Self.flattenTable(eightLaneInputs)
        let baseline = Self.scalarDualUnaryBaseline(for: op, inputs: inputs)
        func run<K: SIMDBenchDualUnaryKernel>(_ kernel: K.Type) -> SIMDBenchmarkOutcome {
            let pair = K.apply(inputs[0])
            let initial = SIMDBenchDualOutput(first: pair.first, second: pair.second)
            return Self.runTrials(config, swiftInitialOutput: initial, baseline: baseline) { iters in
                Self.measureScalarDualUnary(kernel: kernel, iterations: iters, inputs: inputs)
            }
        }
        return switch op {
        case .sincos: run(SwiftBenchSincos.self)
        case .sincospi: run(SwiftBenchSincospi.self)
        }
    }

    @inline(never)
    private static func runScalarTernary(
        _ op: SIMDTernaryOperation, config: SIMDBenchRunConfig
    ) -> SIMDBenchmarkOutcome {
        let eightLaneTables =
            config.mode == .divergent
            ? SIMDBenchInputTables.divergentTernaryTables(for: op)
            : SIMDBenchInputTables.coherentTernaryTables(for: op)
        let firstInputs = Self.flattenTable(eightLaneTables.a)
        let secondInputs = Self.flattenTable(eightLaneTables.b)
        let thirdInputs = Self.flattenTable(eightLaneTables.c)
        let baseline = Self.scalarTernaryBaseline(
            for: op, firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
        )
        func run<SwiftKernel: SIMDBenchTernaryKernel>(_ kernel: SwiftKernel.Type) -> SIMDBenchmarkOutcome {
            Self.runTrials(
                config,
                swiftInitialOutput: SwiftKernel.apply(firstInputs[0], secondInputs[0], thirdInputs[0]),
                baseline: baseline
            ) { iterations in
                Self.measureScalarTernary(
                    kernel: kernel, iterations: iterations,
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
