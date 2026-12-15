#if os(Linux)
    import CSLEEFBridge
    import SwiftSIMDMathTestSupport

    private typealias SLEEFUnaryBridgeLoop = (
        Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>
    ) -> Void
    private typealias SLEEFBinaryBridgeLoop = (
        Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
    ) -> Void
    private typealias SLEEFTernaryBridgeLoop = (
        Int64, Int64, Int64,
        UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
    ) -> Void
    private typealias SLEEFDualUnaryBridgeLoop = (
        Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>, UnsafeMutablePointer<Double>
    ) -> Void

    extension SIMDBenchRunner {
        static func makeUnaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            let flattenedInputs = Vector.flatten(inputs)
            func makePlan(
                baseline: SIMDBaselineKind = .sleef,
                bridgeLoop: @escaping SLEEFUnaryBridgeLoop
            ) -> SIMDBenchBaselinePlan<Vector> {
                Self.sleefUnaryBaselinePlan(
                    baseline: baseline,
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
            return switch op {
            case .exp: makePlan(bridgeLoop: sleef_bench_buf_exp)
            case .exp2: makePlan(bridgeLoop: sleef_bench_buf_exp2)
            case .exp10: makePlan(bridgeLoop: sleef_bench_buf_exp10)
            case .expm1: makePlan(bridgeLoop: sleef_bench_buf_expm1)
            case .log: makePlan(bridgeLoop: sleef_bench_buf_log)
            case .log2: makePlan(bridgeLoop: sleef_bench_buf_log2)
            case .log10: makePlan(bridgeLoop: sleef_bench_buf_log10)
            case .log1p: makePlan(bridgeLoop: sleef_bench_buf_log1p)
            case .sin: makePlan(bridgeLoop: sleef_bench_buf_sin)
            case .cos: makePlan(bridgeLoop: sleef_bench_buf_cos)
            case .tan: makePlan(bridgeLoop: sleef_bench_buf_tan)
            case .asin: makePlan(bridgeLoop: sleef_bench_buf_asin)
            case .acos: makePlan(bridgeLoop: sleef_bench_buf_acos)
            case .atan: makePlan(bridgeLoop: sleef_bench_buf_atan)
            case .sinpi: makePlan(bridgeLoop: sleef_bench_buf_sinpi)
            case .cospi: makePlan(bridgeLoop: sleef_bench_buf_cospi)
            case .tanpi: makePlan(bridgeLoop: sleef_bench_buf_tanpi)
            case .abs: makePlan(bridgeLoop: sleef_bench_buf_abs)
            case .cbrt: makePlan(bridgeLoop: sleef_bench_buf_cbrt)
            case .sign: makePlan(baseline: .neon, bridgeLoop: sleef_bench_buf_sign)
            case .fract: makePlan(baseline: .neon, bridgeLoop: sleef_bench_buf_fract)
            case .sinh: makePlan(bridgeLoop: sleef_bench_buf_sinh)
            case .cosh: makePlan(bridgeLoop: sleef_bench_buf_cosh)
            case .tanh: makePlan(bridgeLoop: sleef_bench_buf_tanh)
            case .asinh: makePlan(bridgeLoop: sleef_bench_buf_asinh)
            case .acosh: makePlan(bridgeLoop: sleef_bench_buf_acosh)
            case .atanh: makePlan(bridgeLoop: sleef_bench_buf_atanh)
            case .erf: makePlan(bridgeLoop: sleef_bench_buf_erf)
            case .erfc: makePlan(bridgeLoop: sleef_bench_buf_erfc)
            case .tgamma: makePlan(bridgeLoop: sleef_bench_buf_tgamma)
            case .lgamma: makePlan(bridgeLoop: sleef_bench_buf_lgamma)
            }
        }

        static func makeDualBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDDualUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaselinePlan<SIMDBenchDualOutput<Vector>> {
            let flattenedInputs = Vector.flatten(inputs)
            return switch op {
            case .sincos:
                Self.sleefDualUnaryBaselinePlan(
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: sleef_bench_buf_sincos,
                    vectorType: Vector.self
                )

            case .sincospi:
                Self.sleefDualUnaryBaselinePlan(
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: sleef_bench_buf_sincospi,
                    vectorType: Vector.self
                )
            }
        }

        static func makeBinaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDBinaryOperation, lhsInputs: [Vector], rhsInputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            let flattenedLhs = Vector.flatten(lhsInputs)
            let flattenedRhs = Vector.flatten(rhsInputs)
            func makePlan(
                baseline: SIMDBaselineKind = .sleef,
                bridgeLoop: @escaping SLEEFBinaryBridgeLoop
            ) -> SIMDBenchBaselinePlan<Vector> {
                Self.sleefBinaryBaselinePlan(
                    baseline: baseline,
                    flattenedLhs: flattenedLhs,
                    flattenedRhs: flattenedRhs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
            return switch op {
            case .pow: makePlan(bridgeLoop: sleef_bench_buf_pow)
            case .atan2: makePlan(bridgeLoop: sleef_bench_buf_atan2)
            case .hypot: makePlan(bridgeLoop: sleef_bench_buf_hypot)
            case .min: makePlan(bridgeLoop: sleef_bench_buf_min)
            case .max: makePlan(bridgeLoop: sleef_bench_buf_max)
            case .minimum: makePlan(baseline: .neon, bridgeLoop: sleef_bench_buf_minimum)
            case .maximum: makePlan(baseline: .neon, bridgeLoop: sleef_bench_buf_maximum)
            case .step: makePlan(baseline: .neon, bridgeLoop: sleef_bench_buf_step)
            }
        }

        static func makeTernaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDTernaryOperation,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            let flattenedFirst = Vector.flatten(firstInputs)
            let flattenedSecond = Vector.flatten(secondInputs)
            let flattenedThird = Vector.flatten(thirdInputs)
            func makePlan(bridgeLoop: @escaping SLEEFTernaryBridgeLoop) -> SIMDBenchBaselinePlan<Vector> {
                Self.sleefTernaryBaselinePlan(
                    flattenedFirst: flattenedFirst,
                    flattenedSecond: flattenedSecond,
                    flattenedThird: flattenedThird,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
            return switch op {
            case .clamp: makePlan(bridgeLoop: sleef_bench_buf_clamp)
            case .clampPropagating: makePlan(bridgeLoop: sleef_bench_buf_clampPropagating)
            case .mix: makePlan(bridgeLoop: sleef_bench_buf_mix)
            case .smoothstep: makePlan(bridgeLoop: sleef_bench_buf_smoothstep)
            }
        }

        private static func sleefUnaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            baseline: SIMDBaselineKind,
            flattenedInputs: [Double],
            bridgeLoop: @escaping SLEEFUnaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> SIMDBenchBaselinePlan<Vector> {
            let laneCount = Vector.benchWidth.laneCount
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFUnary(
                    laneCount: laneCount,
                    iterations: 1,
                    tableMask: tableMask,
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                ).accumulator
            return SIMDBenchBaselinePlan(
                baseline: baseline,
                initialOutput: initialOutput
            ) { iterations in
                Self.measureSLEEFUnary(
                    laneCount: laneCount,
                    iterations: iterations,
                    tableMask: tableMask,
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
        }

        private static func sleefBinaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            baseline: SIMDBaselineKind,
            flattenedLhs: [Double],
            flattenedRhs: [Double],
            bridgeLoop: @escaping SLEEFBinaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> SIMDBenchBaselinePlan<Vector> {
            let laneCount = Vector.benchWidth.laneCount
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFBinary(
                    laneCount: laneCount,
                    iterations: 1,
                    tableMask: tableMask,
                    flattenedLhs: flattenedLhs,
                    flattenedRhs: flattenedRhs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                ).accumulator
            return SIMDBenchBaselinePlan(
                baseline: baseline,
                initialOutput: initialOutput
            ) { iterations in
                Self.measureSLEEFBinary(
                    laneCount: laneCount,
                    iterations: iterations,
                    tableMask: tableMask,
                    flattenedLhs: flattenedLhs,
                    flattenedRhs: flattenedRhs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
        }

        private static func sleefTernaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            flattenedFirst: [Double],
            flattenedSecond: [Double],
            flattenedThird: [Double],
            bridgeLoop: @escaping SLEEFTernaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> SIMDBenchBaselinePlan<Vector> {
            let laneCount = Vector.benchWidth.laneCount
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFTernary(
                    laneCount: laneCount,
                    iterations: 1,
                    tableMask: tableMask,
                    flattenedFirst: flattenedFirst,
                    flattenedSecond: flattenedSecond,
                    flattenedThird: flattenedThird,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                ).accumulator
            return SIMDBenchBaselinePlan(
                baseline: .neon,
                initialOutput: initialOutput
            ) { iterations in
                Self.measureSLEEFTernary(
                    laneCount: laneCount,
                    iterations: iterations,
                    tableMask: tableMask,
                    flattenedFirst: flattenedFirst,
                    flattenedSecond: flattenedSecond,
                    flattenedThird: flattenedThird,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
        }

        private static func sleefDualUnaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            flattenedInputs: [Double],
            bridgeLoop: @escaping SLEEFDualUnaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> SIMDBenchBaselinePlan<SIMDBenchDualOutput<Vector>> {
            let laneCount = Vector.benchWidth.laneCount
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFDualUnary(
                    laneCount: laneCount,
                    iterations: 1,
                    tableMask: tableMask,
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                ).accumulator
            return SIMDBenchBaselinePlan(
                baseline: .sleef,
                initialOutput: initialOutput
            ) { iterations in
                Self.measureSLEEFDualUnary(
                    laneCount: laneCount,
                    iterations: iterations,
                    tableMask: tableMask,
                    flattenedInputs: flattenedInputs,
                    bridgeLoop: bridgeLoop,
                    vectorType: Vector.self
                )
            }
        }

        private static func measureSLEEFDualUnary<Vector: SIMDBenchDoubleVector>(
            laneCount: Int,
            iterations: Int,
            tableMask: Int64,
            flattenedInputs: [Double],
            bridgeLoop: SLEEFDualUnaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> (accumulator: SIMDBenchDualOutput<Vector>, seconds: Double) {
            var firstOutputScalars = [Double](repeating: 0.0, count: laneCount)
            var secondOutputScalars = [Double](repeating: 0.0, count: laneCount)
            let (_, seconds) = SIMDBenchClock.measureSeconds {
                flattenedInputs.withUnsafeBufferPointer { inputBuffer in
                    firstOutputScalars.withUnsafeMutableBufferPointer { firstOutputBuffer in
                        secondOutputScalars.withUnsafeMutableBufferPointer { secondOutputBuffer in
                            guard let inputBase = inputBuffer.baseAddress,
                                let firstOutputBase = firstOutputBuffer.baseAddress,
                                let secondOutputBase = secondOutputBuffer.baseAddress
                            else { return }
                            bridgeLoop(
                                Int64(laneCount),
                                Int64(iterations),
                                tableMask,
                                inputBase,
                                firstOutputBase,
                                secondOutputBase
                            )
                        }
                    }
                }
            }
            let pair = SIMDBenchDualOutput(
                first: Vector.fromScalars(firstOutputScalars),
                second: Vector.fromScalars(secondOutputScalars)
            )
            return (accumulator: pair, seconds: seconds)
        }

        private static func measureSLEEFUnary<Vector: SIMDBenchDoubleVector>(
            laneCount: Int,
            iterations: Int,
            tableMask: Int64,
            flattenedInputs: [Double],
            bridgeLoop: SLEEFUnaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> (accumulator: Vector, seconds: Double) {
            var outputScalars = [Double](repeating: 0.0, count: laneCount)
            let (_, seconds) = SIMDBenchClock.measureSeconds {
                flattenedInputs.withUnsafeBufferPointer { inputBuffer in
                    outputScalars.withUnsafeMutableBufferPointer { outputBuffer in
                        guard let inputBase = inputBuffer.baseAddress,
                            let outputBase = outputBuffer.baseAddress
                        else { return }
                        bridgeLoop(Int64(laneCount), Int64(iterations), tableMask, inputBase, outputBase)
                    }
                }
            }
            return (accumulator: Vector.fromScalars(outputScalars), seconds: seconds)
        }

        private static func measureSLEEFBinary<Vector: SIMDBenchDoubleVector>(
            laneCount: Int,
            iterations: Int,
            tableMask: Int64,
            flattenedLhs: [Double],
            flattenedRhs: [Double],
            bridgeLoop: SLEEFBinaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> (accumulator: Vector, seconds: Double) {
            var outputScalars = [Double](repeating: 0.0, count: laneCount)
            let (_, seconds) = SIMDBenchClock.measureSeconds {
                flattenedLhs.withUnsafeBufferPointer { lhsBuffer in
                    flattenedRhs.withUnsafeBufferPointer { rhsBuffer in
                        outputScalars.withUnsafeMutableBufferPointer { outputBuffer in
                            guard let lhsBase = lhsBuffer.baseAddress,
                                let rhsBase = rhsBuffer.baseAddress,
                                let outputBase = outputBuffer.baseAddress
                            else { return }
                            bridgeLoop(
                                Int64(laneCount), Int64(iterations), tableMask, lhsBase, rhsBase, outputBase
                            )
                        }
                    }
                }
            }
            return (accumulator: Vector.fromScalars(outputScalars), seconds: seconds)
        }

        private static func measureSLEEFTernary<Vector: SIMDBenchDoubleVector>(
            laneCount: Int,
            iterations: Int,
            tableMask: Int64,
            flattenedFirst: [Double],
            flattenedSecond: [Double],
            flattenedThird: [Double],
            bridgeLoop: SLEEFTernaryBridgeLoop,
            vectorType _: Vector.Type
        ) -> (accumulator: Vector, seconds: Double) {
            var outputScalars = [Double](repeating: 0.0, count: laneCount)
            let (_, seconds) = SIMDBenchClock.measureSeconds {
                flattenedFirst.withUnsafeBufferPointer { firstBuffer in
                    flattenedSecond.withUnsafeBufferPointer { secondBuffer in
                        flattenedThird.withUnsafeBufferPointer { thirdBuffer in
                            outputScalars.withUnsafeMutableBufferPointer { outputBuffer in
                                guard let firstBase = firstBuffer.baseAddress,
                                    let secondBase = secondBuffer.baseAddress,
                                    let thirdBase = thirdBuffer.baseAddress,
                                    let outputBase = outputBuffer.baseAddress
                                else { return }
                                bridgeLoop(
                                    Int64(laneCount),
                                    Int64(iterations),
                                    tableMask,
                                    firstBase,
                                    secondBase,
                                    thirdBase,
                                    outputBase
                                )
                            }
                        }
                    }
                }
            }
            return (accumulator: Vector.fromScalars(outputScalars), seconds: seconds)
        }
    }

    extension SIMDBenchDoubleVector {
        static func flatten(_ vectors: [Self]) -> [Double] {
            let laneCount = benchWidth.laneCount
            var flattened: [Double] = []
            flattened.reserveCapacity(vectors.count * laneCount)
            for vector in vectors {
                for lane in 0..<laneCount { flattened.append(vector[lane]) }
            }
            return flattened
        }

        static func fromScalars(_ scalars: [Double]) -> Self {
            var vector = Self.zero
            for lane in 0..<benchWidth.laneCount { vector[lane] = scalars[lane] }
            return vector
        }
    }
#endif
