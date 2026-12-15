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
        static func unaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            func makeBaseline(
                kind: SIMDBaselineKind = .sleef,
                bridgeLoop: @escaping SLEEFUnaryBridgeLoop
            ) -> SIMDBenchBaseline<Vector> {
                Self.sleefUnaryBaseline(kind: kind, inputs: inputs, bridgeLoop: bridgeLoop)
            }
            return switch op {
            case .exp: makeBaseline(bridgeLoop: sleef_bench_buf_exp)
            case .exp2: makeBaseline(bridgeLoop: sleef_bench_buf_exp2)
            case .exp10: makeBaseline(bridgeLoop: sleef_bench_buf_exp10)
            case .expm1: makeBaseline(bridgeLoop: sleef_bench_buf_expm1)
            case .log: makeBaseline(bridgeLoop: sleef_bench_buf_log)
            case .log2: makeBaseline(bridgeLoop: sleef_bench_buf_log2)
            case .log10: makeBaseline(bridgeLoop: sleef_bench_buf_log10)
            case .log1p: makeBaseline(bridgeLoop: sleef_bench_buf_log1p)
            case .sin: makeBaseline(bridgeLoop: sleef_bench_buf_sin)
            case .cos: makeBaseline(bridgeLoop: sleef_bench_buf_cos)
            case .tan: makeBaseline(bridgeLoop: sleef_bench_buf_tan)
            case .asin: makeBaseline(bridgeLoop: sleef_bench_buf_asin)
            case .acos: makeBaseline(bridgeLoop: sleef_bench_buf_acos)
            case .atan: makeBaseline(bridgeLoop: sleef_bench_buf_atan)
            case .sinpi: makeBaseline(bridgeLoop: sleef_bench_buf_sinpi)
            case .cospi: makeBaseline(bridgeLoop: sleef_bench_buf_cospi)
            case .tanpi: makeBaseline(bridgeLoop: sleef_bench_buf_tanpi)
            case .abs: makeBaseline(bridgeLoop: sleef_bench_buf_abs)
            case .cbrt: makeBaseline(bridgeLoop: sleef_bench_buf_cbrt)
            case .sign: makeBaseline(kind: .neon, bridgeLoop: sleef_bench_buf_sign)
            case .fract: makeBaseline(kind: .neon, bridgeLoop: sleef_bench_buf_fract)
            case .sinh: makeBaseline(bridgeLoop: sleef_bench_buf_sinh)
            case .cosh: makeBaseline(bridgeLoop: sleef_bench_buf_cosh)
            case .tanh: makeBaseline(bridgeLoop: sleef_bench_buf_tanh)
            case .asinh: makeBaseline(bridgeLoop: sleef_bench_buf_asinh)
            case .acosh: makeBaseline(bridgeLoop: sleef_bench_buf_acosh)
            case .atanh: makeBaseline(bridgeLoop: sleef_bench_buf_atanh)
            case .erf: makeBaseline(bridgeLoop: sleef_bench_buf_erf)
            case .erfc: makeBaseline(bridgeLoop: sleef_bench_buf_erfc)
            case .tgamma: makeBaseline(bridgeLoop: sleef_bench_buf_tgamma)
            case .lgamma: makeBaseline(bridgeLoop: sleef_bench_buf_lgamma)
            }
        }

        static func dualUnaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDDualUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
            switch op {
            case .sincos:
                Self.sleefDualUnaryBaseline(inputs: inputs, bridgeLoop: sleef_bench_buf_sincos)

            case .sincospi:
                Self.sleefDualUnaryBaseline(inputs: inputs, bridgeLoop: sleef_bench_buf_sincospi)
            }
        }

        static func binaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDBinaryOperation, lhsInputs: [Vector], rhsInputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            func makeBaseline(
                kind: SIMDBaselineKind = .sleef,
                bridgeLoop: @escaping SLEEFBinaryBridgeLoop
            ) -> SIMDBenchBaseline<Vector> {
                Self.sleefBinaryBaseline(
                    kind: kind, lhsInputs: lhsInputs, rhsInputs: rhsInputs, bridgeLoop: bridgeLoop
                )
            }
            return switch op {
            case .pow: makeBaseline(bridgeLoop: sleef_bench_buf_pow)
            case .atan2: makeBaseline(bridgeLoop: sleef_bench_buf_atan2)
            case .hypot: makeBaseline(bridgeLoop: sleef_bench_buf_hypot)
            case .min: makeBaseline(bridgeLoop: sleef_bench_buf_min)
            case .max: makeBaseline(bridgeLoop: sleef_bench_buf_max)
            case .minimum: makeBaseline(kind: .neon, bridgeLoop: sleef_bench_buf_minimum)
            case .maximum: makeBaseline(kind: .neon, bridgeLoop: sleef_bench_buf_maximum)
            case .step: makeBaseline(kind: .neon, bridgeLoop: sleef_bench_buf_step)
            }
        }

        static func ternaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDTernaryOperation,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            func makeBaseline(bridgeLoop: @escaping SLEEFTernaryBridgeLoop) -> SIMDBenchBaseline<Vector> {
                Self.sleefTernaryBaseline(
                    firstInputs: firstInputs,
                    secondInputs: secondInputs,
                    thirdInputs: thirdInputs,
                    bridgeLoop: bridgeLoop
                )
            }
            return switch op {
            case .clamp: makeBaseline(bridgeLoop: sleef_bench_buf_clamp)
            case .clampPropagating: makeBaseline(bridgeLoop: sleef_bench_buf_clampPropagating)
            case .mix: makeBaseline(bridgeLoop: sleef_bench_buf_mix)
            case .smoothstep: makeBaseline(bridgeLoop: sleef_bench_buf_smoothstep)
            }
        }

        private static func sleefUnaryBaseline<Vector: SIMDBenchDoubleVector>(
            kind: SIMDBaselineKind,
            inputs: [Vector],
            bridgeLoop: @escaping SLEEFUnaryBridgeLoop
        ) -> SIMDBenchBaseline<Vector> {
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFUnary(
                    iterations: 1, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
                ).accumulator
            return SIMDBenchBaseline(kind: kind, initialOutput: initialOutput) { iterations in
                Self.measureSLEEFUnary(
                    iterations: iterations, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
                )
            }
        }

        private static func sleefBinaryBaseline<Vector: SIMDBenchDoubleVector>(
            kind: SIMDBaselineKind,
            lhsInputs: [Vector],
            rhsInputs: [Vector],
            bridgeLoop: @escaping SLEEFBinaryBridgeLoop
        ) -> SIMDBenchBaseline<Vector> {
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFBinary(
                    iterations: 1,
                    tableMask: tableMask,
                    lhsInputs: lhsInputs,
                    rhsInputs: rhsInputs,
                    bridgeLoop: bridgeLoop
                ).accumulator
            return SIMDBenchBaseline(kind: kind, initialOutput: initialOutput) { iterations in
                Self.measureSLEEFBinary(
                    iterations: iterations,
                    tableMask: tableMask,
                    lhsInputs: lhsInputs,
                    rhsInputs: rhsInputs,
                    bridgeLoop: bridgeLoop
                )
            }
        }

        private static func sleefTernaryBaseline<Vector: SIMDBenchDoubleVector>(
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector],
            bridgeLoop: @escaping SLEEFTernaryBridgeLoop
        ) -> SIMDBenchBaseline<Vector> {
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFTernary(
                    iterations: 1,
                    tableMask: tableMask,
                    firstInputs: firstInputs,
                    secondInputs: secondInputs,
                    thirdInputs: thirdInputs,
                    bridgeLoop: bridgeLoop
                ).accumulator
            return SIMDBenchBaseline(kind: .neon, initialOutput: initialOutput) { iterations in
                Self.measureSLEEFTernary(
                    iterations: iterations,
                    tableMask: tableMask,
                    firstInputs: firstInputs,
                    secondInputs: secondInputs,
                    thirdInputs: thirdInputs,
                    bridgeLoop: bridgeLoop
                )
            }
        }

        private static func sleefDualUnaryBaseline<Vector: SIMDBenchDoubleVector>(
            inputs: [Vector],
            bridgeLoop: @escaping SLEEFDualUnaryBridgeLoop
        ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
            let tableMask = Int64(SIMDBenchInputTables.tableMask)
            let initialOutput =
                Self.measureSLEEFDualUnary(
                    iterations: 1, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
                ).accumulator
            return SIMDBenchBaseline(kind: .sleef, initialOutput: initialOutput) { iterations in
                Self.measureSLEEFDualUnary(
                    iterations: iterations, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
                )
            }
        }

        private static func measureSLEEFDualUnary<Vector: SIMDBenchDoubleVector>(
            iterations: Int,
            tableMask: Int64,
            inputs: [Vector],
            bridgeLoop: SLEEFDualUnaryBridgeLoop
        ) -> (accumulator: SIMDBenchDualOutput<Vector>, seconds: Double) {
            let laneCount = Vector.benchWidth.laneCount
            var firstOutputScalars = [Double](repeating: 0.0, count: laneCount)
            var secondOutputScalars = [Double](repeating: 0.0, count: laneCount)
            let seconds =
                Vector.withDoublePointer(inputs) { inputBase in
                    firstOutputScalars.withUnsafeMutableBufferPointer { firstOutputBuffer in
                        secondOutputScalars.withUnsafeMutableBufferPointer { secondOutputBuffer in
                            guard let firstOutputBase = firstOutputBuffer.baseAddress,
                                let secondOutputBase = secondOutputBuffer.baseAddress
                            else { return 1.0e-9 }
                            return SIMDBenchClock.measureSeconds {
                                bridgeLoop(
                                    Int64(laneCount),
                                    Int64(iterations),
                                    tableMask,
                                    inputBase,
                                    firstOutputBase,
                                    secondOutputBase
                                )
                            }.seconds
                        }
                    }
                } ?? 1.0e-9
            let pair = SIMDBenchDualOutput(
                first: Vector.fromScalars(firstOutputScalars),
                second: Vector.fromScalars(secondOutputScalars)
            )
            return (accumulator: pair, seconds: seconds)
        }

        private static func measureSLEEFUnary<Vector: SIMDBenchDoubleVector>(
            iterations: Int,
            tableMask: Int64,
            inputs: [Vector],
            bridgeLoop: SLEEFUnaryBridgeLoop
        ) -> (accumulator: Vector, seconds: Double) {
            let laneCount = Vector.benchWidth.laneCount
            var outputScalars = [Double](repeating: 0.0, count: laneCount)
            let seconds =
                Vector.withDoublePointer(inputs) { inputBase in
                    outputScalars.withUnsafeMutableBufferPointer { outputBuffer in
                        guard let outputBase = outputBuffer.baseAddress else { return 1.0e-9 }
                        return SIMDBenchClock.measureSeconds {
                            bridgeLoop(Int64(laneCount), Int64(iterations), tableMask, inputBase, outputBase)
                        }.seconds
                    }
                } ?? 1.0e-9
            return (accumulator: Vector.fromScalars(outputScalars), seconds: seconds)
        }

        private static func measureSLEEFBinary<Vector: SIMDBenchDoubleVector>(
            iterations: Int,
            tableMask: Int64,
            lhsInputs: [Vector],
            rhsInputs: [Vector],
            bridgeLoop: SLEEFBinaryBridgeLoop
        ) -> (accumulator: Vector, seconds: Double) {
            let laneCount = Vector.benchWidth.laneCount
            var outputScalars = [Double](repeating: 0.0, count: laneCount)
            let seconds =
                Vector.withDoublePointer(lhsInputs) { lhsBase in
                    Vector.withDoublePointer(rhsInputs) { rhsBase in
                        outputScalars.withUnsafeMutableBufferPointer { outputBuffer in
                            guard let outputBase = outputBuffer.baseAddress else { return 1.0e-9 }
                            return SIMDBenchClock.measureSeconds {
                                bridgeLoop(
                                    Int64(laneCount), Int64(iterations), tableMask, lhsBase, rhsBase, outputBase
                                )
                            }.seconds
                        }
                    } ?? 1.0e-9
                } ?? 1.0e-9
            return (accumulator: Vector.fromScalars(outputScalars), seconds: seconds)
        }

        private static func measureSLEEFTernary<Vector: SIMDBenchDoubleVector>(
            iterations: Int,
            tableMask: Int64,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector],
            bridgeLoop: SLEEFTernaryBridgeLoop
        ) -> (accumulator: Vector, seconds: Double) {
            let laneCount = Vector.benchWidth.laneCount
            var outputScalars = [Double](repeating: 0.0, count: laneCount)
            let seconds =
                Vector.withDoublePointer(firstInputs) { firstBase in
                    Vector.withDoublePointer(secondInputs) { secondBase in
                        Vector.withDoublePointer(thirdInputs) { thirdBase in
                            outputScalars.withUnsafeMutableBufferPointer { outputBuffer in
                                guard let outputBase = outputBuffer.baseAddress else { return 1.0e-9 }
                                return SIMDBenchClock.measureSeconds {
                                    bridgeLoop(
                                        Int64(laneCount),
                                        Int64(iterations),
                                        tableMask,
                                        firstBase,
                                        secondBase,
                                        thirdBase,
                                        outputBase
                                    )
                                }.seconds
                            }
                        } ?? 1.0e-9
                    } ?? 1.0e-9
                } ?? 1.0e-9
            return (accumulator: Vector.fromScalars(outputScalars), seconds: seconds)
        }
    }

    extension SIMDBenchDoubleVector {
        static func withDoublePointer<Result>(
            _ vectors: [Self],
            _ body: (UnsafePointer<Double>) -> Result
        ) -> Result? {
            precondition(
                MemoryLayout<Self>.stride == benchWidth.laneCount * MemoryLayout<Double>.stride,
                "Expected tightly packed Double lanes for \(Self.self)"
            )
            return vectors.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return nil }
                return base.withMemoryRebound(
                    to: Double.self,
                    capacity: buffer.count * benchWidth.laneCount,
                    body
                )
            }
        }

        static func fromScalars(_ scalars: [Double]) -> Self {
            var vector = Self.zero
            for lane in 0..<benchWidth.laneCount { vector[lane] = scalars[lane] }
            return vector
        }
    }
#endif
