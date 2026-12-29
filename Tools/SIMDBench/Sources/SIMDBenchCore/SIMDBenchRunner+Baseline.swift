import CBaselineBridge
import CBoostBaselineBridge
package import SwiftSIMDMathTestSupport
import _SIMDTesting

package typealias BaselineUnaryBridgeLoop = (
    Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>
) -> Void
package typealias BaselineBinaryBridgeLoop = (
    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
) -> Void
package typealias BaselineTernaryBridgeLoop = (
    Int64, Int64, Int64,
    UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
) -> Void
package typealias BaselineDualUnaryBridgeLoop = (
    Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>, UnsafeMutablePointer<Double>
) -> Void

extension SIMDBenchRunner {
    static func unaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDUnaryOperation, inputs: [Vector]
    ) -> SIMDBenchBaseline<Vector> {
        let kind = op.spec.resolvedPerformanceBaseline
        func makeBaseline(bridgeLoop: @escaping BaselineUnaryBridgeLoop) -> SIMDBenchBaseline<Vector> {
            Self.makeUnaryBaseline(kind: kind, inputs: inputs, bridgeLoop: bridgeLoop)
        }
        return switch op {
        case .exp: makeBaseline(bridgeLoop: bench_baseline_buf_exp)
        case .exp2: makeBaseline(bridgeLoop: bench_baseline_buf_exp2)
        case .exp10: makeBaseline(bridgeLoop: bench_baseline_buf_exp10)
        case .expm1: makeBaseline(bridgeLoop: bench_baseline_buf_expm1)
        case .log: makeBaseline(bridgeLoop: bench_baseline_buf_log)
        case .log2: makeBaseline(bridgeLoop: bench_baseline_buf_log2)
        case .log10: makeBaseline(bridgeLoop: bench_baseline_buf_log10)
        case .log1p: makeBaseline(bridgeLoop: bench_baseline_buf_log1p)
        case .sin: makeBaseline(bridgeLoop: bench_baseline_buf_sin)
        case .cos: makeBaseline(bridgeLoop: bench_baseline_buf_cos)
        case .tan: makeBaseline(bridgeLoop: bench_baseline_buf_tan)
        case .asin: makeBaseline(bridgeLoop: bench_baseline_buf_asin)
        case .acos: makeBaseline(bridgeLoop: bench_baseline_buf_acos)
        case .atan: makeBaseline(bridgeLoop: bench_baseline_buf_atan)
        case .sinpi: makeBaseline(bridgeLoop: bench_baseline_buf_sinpi)
        case .cospi: makeBaseline(bridgeLoop: bench_baseline_buf_cospi)
        case .tanpi: makeBaseline(bridgeLoop: bench_baseline_buf_tanpi)
        case .abs: makeBaseline(bridgeLoop: bench_baseline_buf_abs)
        case .cbrt: makeBaseline(bridgeLoop: bench_baseline_buf_cbrt)
        case .rsqrt: makeBaseline(bridgeLoop: bench_baseline_buf_rsqrt)
        case .sign: makeBaseline(bridgeLoop: bench_baseline_buf_sign)
        case .fract: makeBaseline(bridgeLoop: bench_baseline_buf_fract)
        case .sinh: makeBaseline(bridgeLoop: bench_baseline_buf_sinh)
        case .cosh: makeBaseline(bridgeLoop: bench_baseline_buf_cosh)
        case .tanh: makeBaseline(bridgeLoop: bench_baseline_buf_tanh)
        case .asinh: makeBaseline(bridgeLoop: bench_baseline_buf_asinh)
        case .acosh: makeBaseline(bridgeLoop: bench_baseline_buf_acosh)
        case .atanh: makeBaseline(bridgeLoop: bench_baseline_buf_atanh)
        case .erf: makeBaseline(bridgeLoop: bench_baseline_buf_erf)
        case .erfc: makeBaseline(bridgeLoop: bench_baseline_buf_erfc)
        case .tgamma: makeBaseline(bridgeLoop: bench_baseline_buf_tgamma)
        case .lgamma: makeBaseline(bridgeLoop: bench_baseline_buf_lgamma)

        case .erfinv, .erfcinv:
            preconditionFailure("Scalar-only op \(op.rawValue) has no vectorized baseline bridge")
        }
    }

    static func dualUnaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDDualUnaryOperation, inputs: [Vector]
    ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
        let kind = op.spec.resolvedPerformanceBaseline
        return switch op {
        case .sincos:
            Self.makeDualUnaryBaseline(kind: kind, inputs: inputs, bridgeLoop: bench_baseline_buf_sincos)

        case .sincospi:
            Self.makeDualUnaryBaseline(kind: kind, inputs: inputs, bridgeLoop: bench_baseline_buf_sincospi)
        }
    }

    static func binaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDBinaryOperation, lhsInputs: [Vector], rhsInputs: [Vector]
    ) -> SIMDBenchBaseline<Vector> {
        let kind = op.spec.resolvedPerformanceBaseline
        func makeBaseline(bridgeLoop: @escaping BaselineBinaryBridgeLoop) -> SIMDBenchBaseline<Vector> {
            Self.makeBinaryBaseline(
                kind: kind, lhsInputs: lhsInputs, rhsInputs: rhsInputs, bridgeLoop: bridgeLoop
            )
        }
        return switch op {
        case .pow: makeBaseline(bridgeLoop: bench_baseline_buf_pow)
        case .atan2: makeBaseline(bridgeLoop: bench_baseline_buf_atan2)
        case .hypot: makeBaseline(bridgeLoop: bench_baseline_buf_hypot)
        case .min: makeBaseline(bridgeLoop: bench_baseline_buf_min)
        case .max: makeBaseline(bridgeLoop: bench_baseline_buf_max)
        case .step: makeBaseline(bridgeLoop: bench_baseline_buf_step)

        case .lbeta, .regularizedLowerGamma, .regularizedUpperGamma,
            .regularizedLowerGammaInv, .regularizedUpperGammaInv:
            preconditionFailure("Scalar-only op \(op.rawValue) has no vectorized baseline bridge")
        }
    }

    static func ternaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDTernaryOperation,
        firstInputs: [Vector],
        secondInputs: [Vector],
        thirdInputs: [Vector]
    ) -> SIMDBenchBaseline<Vector> {
        let kind = op.spec.resolvedPerformanceBaseline
        func makeBaseline(bridgeLoop: @escaping BaselineTernaryBridgeLoop) -> SIMDBenchBaseline<Vector> {
            Self.makeTernaryBaseline(
                kind: kind,
                firstInputs: firstInputs,
                secondInputs: secondInputs,
                thirdInputs: thirdInputs,
                bridgeLoop: bridgeLoop
            )
        }
        return switch op {
        case .clamp: makeBaseline(bridgeLoop: bench_baseline_buf_clamp)
        case .mix: makeBaseline(bridgeLoop: bench_baseline_buf_mix)
        case .smoothstep: makeBaseline(bridgeLoop: bench_baseline_buf_smoothstep)

        case .regularizedIncompleteBeta, .regularizedIncompleteBetaInv:
            preconditionFailure("Scalar-only op \(op.rawValue) has no vectorized baseline bridge")
        }
    }

    package static func makeScalarUnaryBaseline(
        kind: SIMDPerformanceBaseline,
        inputs: [Double],
        bridgeLoop: @escaping BaselineUnaryBridgeLoop
    ) -> SIMDBenchBaseline<Double> {
        let mask = Int64(inputs.count - 1)
        let initial = Self.measureScalarBaselineUnary(
            iterations: 1, tableMask: mask, inputs: inputs, bridgeLoop: bridgeLoop
        ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initial) { iterations in
            Self.measureScalarBaselineUnary(
                iterations: iterations, tableMask: mask, inputs: inputs, bridgeLoop: bridgeLoop
            )
        }
    }

    package static func makeScalarBinaryBaseline(
        kind: SIMDPerformanceBaseline,
        lhsInputs: [Double],
        rhsInputs: [Double],
        bridgeLoop: @escaping BaselineBinaryBridgeLoop
    ) -> SIMDBenchBaseline<Double> {
        let mask = Int64(lhsInputs.count - 1)
        let initial = Self.measureScalarBaselineBinary(
            iterations: 1, tableMask: mask, lhsInputs: lhsInputs, rhsInputs: rhsInputs, bridgeLoop: bridgeLoop
        ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initial) { iterations in
            Self.measureScalarBaselineBinary(
                iterations: iterations, tableMask: mask, lhsInputs: lhsInputs, rhsInputs: rhsInputs,
                bridgeLoop: bridgeLoop
            )
        }
    }

    package static func makeScalarTernaryBaseline(
        kind: SIMDPerformanceBaseline,
        firstInputs: [Double],
        secondInputs: [Double],
        thirdInputs: [Double],
        bridgeLoop: @escaping BaselineTernaryBridgeLoop
    ) -> SIMDBenchBaseline<Double> {
        let mask = Int64(firstInputs.count - 1)
        let initial = Self.measureScalarBaselineTernary(
            iterations: 1, tableMask: mask,
            firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs,
            bridgeLoop: bridgeLoop
        ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initial) { iterations in
            Self.measureScalarBaselineTernary(
                iterations: iterations, tableMask: mask,
                firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs,
                bridgeLoop: bridgeLoop
            )
        }
    }

    package static func makeScalarDualUnaryBaseline(
        kind: SIMDPerformanceBaseline,
        inputs: [Double],
        bridgeLoop: @escaping BaselineDualUnaryBridgeLoop
    ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Double>> {
        let mask = Int64(inputs.count - 1)
        let initial = Self.measureScalarBaselineDualUnary(
            iterations: 1, tableMask: mask, inputs: inputs, bridgeLoop: bridgeLoop
        ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initial) { iterations in
            Self.measureScalarBaselineDualUnary(
                iterations: iterations, tableMask: mask, inputs: inputs, bridgeLoop: bridgeLoop
            )
        }
    }

    static func scalarUnaryBaseline(
        for op: SIMDUnaryOperation, inputs: [Double]
    ) -> SIMDBenchBaseline<Double> {
        let kind = op.spec.resolvedPerformanceBaseline
        return switch op {
        case .erfinv:
            Self.makeScalarUnaryBaseline(kind: kind, inputs: inputs, bridgeLoop: bench_boost_buf_erfinv)

        case .erfcinv:
            Self.makeScalarUnaryBaseline(kind: kind, inputs: inputs, bridgeLoop: bench_boost_buf_erfcinv)

        case .exp, .exp2, .exp10, .expm1,
            .log, .log2, .log10, .log1p,
            .sin, .cos, .tan, .asin, .acos, .atan,
            .sinpi, .cospi, .tanpi,
            .abs, .cbrt, .rsqrt, .sign, .fract,
            .sinh, .cosh, .tanh, .asinh, .acosh, .atanh,
            .erf, .erfc, .tgamma, .lgamma:
            preconditionFailure("No scalar-only baseline bridge registered for unary op: \(op.rawValue)")
        }
    }

    static func scalarDualUnaryBaseline(
        for op: SIMDDualUnaryOperation, inputs _: [Double]
    ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Double>> {
        preconditionFailure("No scalar-only baseline bridge registered for dual-unary op: \(op.rawValue)")
    }

    static func scalarBinaryBaseline(
        for op: SIMDBinaryOperation, lhsInputs: [Double], rhsInputs: [Double]
    ) -> SIMDBenchBaseline<Double> {
        let kind = op.spec.resolvedPerformanceBaseline
        func makeBaseline(bridgeLoop: @escaping BaselineBinaryBridgeLoop) -> SIMDBenchBaseline<Double> {
            Self.makeScalarBinaryBaseline(
                kind: kind, lhsInputs: lhsInputs, rhsInputs: rhsInputs, bridgeLoop: bridgeLoop
            )
        }
        return switch op {
        case .lbeta: makeBaseline(bridgeLoop: bench_boost_buf_lbeta)
        case .regularizedLowerGamma: makeBaseline(bridgeLoop: bench_boost_buf_gamma_p)
        case .regularizedUpperGamma: makeBaseline(bridgeLoop: bench_boost_buf_gamma_q)
        case .regularizedLowerGammaInv: makeBaseline(bridgeLoop: bench_boost_buf_gamma_p_inv)
        case .regularizedUpperGammaInv: makeBaseline(bridgeLoop: bench_boost_buf_gamma_q_inv)

        case .pow, .atan2, .hypot, .min, .max, .step:
            preconditionFailure("No scalar-only baseline bridge registered for binary op: \(op.rawValue)")
        }
    }

    static func scalarTernaryBaseline(
        for op: SIMDTernaryOperation,
        firstInputs: [Double],
        secondInputs: [Double],
        thirdInputs: [Double]
    ) -> SIMDBenchBaseline<Double> {
        let kind = op.spec.resolvedPerformanceBaseline
        func makeBaseline(bridgeLoop: @escaping BaselineTernaryBridgeLoop) -> SIMDBenchBaseline<Double> {
            Self.makeScalarTernaryBaseline(
                kind: kind,
                firstInputs: firstInputs,
                secondInputs: secondInputs,
                thirdInputs: thirdInputs,
                bridgeLoop: bridgeLoop
            )
        }
        return switch op {
        case .regularizedIncompleteBeta: makeBaseline(bridgeLoop: bench_boost_buf_ibeta)
        case .regularizedIncompleteBetaInv: makeBaseline(bridgeLoop: bench_boost_buf_ibeta_inv)

        case .clamp, .mix, .smoothstep:
            preconditionFailure("No scalar-only baseline bridge registered for ternary op: \(op.rawValue)")
        }
    }

    private static func measureScalarBaselineUnary(
        iterations: Int,
        tableMask: Int64,
        inputs: [Double],
        bridgeLoop: BaselineUnaryBridgeLoop
    ) -> (accumulator: Double, seconds: Double) {
        var out = 0.0
        let seconds =
            inputs.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return 1.0e-9 }
                return SIMDBenchClock.measureSeconds {
                    bridgeLoop(1, Int64(iterations), tableMask, base, &out)
                }.seconds
            }
        return (accumulator: out, seconds: seconds)
    }

    private static func measureScalarBaselineDualUnary(
        iterations: Int,
        tableMask: Int64,
        inputs: [Double],
        bridgeLoop: BaselineDualUnaryBridgeLoop
    ) -> (accumulator: SIMDBenchDualOutput<Double>, seconds: Double) {
        var firstOut = 0.0
        var secondOut = 0.0
        let seconds =
            inputs.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return 1.0e-9 }
                return SIMDBenchClock.measureSeconds {
                    bridgeLoop(1, Int64(iterations), tableMask, base, &firstOut, &secondOut)
                }.seconds
            }
        return (accumulator: SIMDBenchDualOutput(first: firstOut, second: secondOut), seconds: seconds)
    }

    private static func measureScalarBaselineBinary(
        iterations: Int,
        tableMask: Int64,
        lhsInputs: [Double],
        rhsInputs: [Double],
        bridgeLoop: BaselineBinaryBridgeLoop
    ) -> (accumulator: Double, seconds: Double) {
        var out = 0.0
        let seconds =
            lhsInputs.withUnsafeBufferPointer { lhsBuffer in
                rhsInputs.withUnsafeBufferPointer { rhsBuffer in
                    guard let lhsBase = lhsBuffer.baseAddress, let rhsBase = rhsBuffer.baseAddress else {
                        return 1.0e-9
                    }
                    return SIMDBenchClock.measureSeconds {
                        bridgeLoop(1, Int64(iterations), tableMask, lhsBase, rhsBase, &out)
                    }.seconds
                }
            }
        return (accumulator: out, seconds: seconds)
    }

    private static func measureScalarBaselineTernary(
        iterations: Int,
        tableMask: Int64,
        firstInputs: [Double],
        secondInputs: [Double],
        thirdInputs: [Double],
        bridgeLoop: BaselineTernaryBridgeLoop
    ) -> (accumulator: Double, seconds: Double) {
        var out = 0.0
        let seconds =
            firstInputs.withUnsafeBufferPointer { firstBuffer in
                secondInputs.withUnsafeBufferPointer { secondBuffer in
                    thirdInputs.withUnsafeBufferPointer { thirdBuffer in
                        guard let firstBase = firstBuffer.baseAddress,
                            let secondBase = secondBuffer.baseAddress,
                            let thirdBase = thirdBuffer.baseAddress
                        else { return 1.0e-9 }
                        return SIMDBenchClock.measureSeconds {
                            bridgeLoop(1, Int64(iterations), tableMask, firstBase, secondBase, thirdBase, &out)
                        }.seconds
                    }
                }
            }
        return (accumulator: out, seconds: seconds)
    }

    private static func makeUnaryBaseline<Vector: SIMDBenchDoubleVector>(
        kind: SIMDPerformanceBaseline,
        inputs: [Vector],
        bridgeLoop: @escaping BaselineUnaryBridgeLoop
    ) -> SIMDBenchBaseline<Vector> {
        let tableMask = Int64(SIMDBenchInputTables.tableMask)
        let initialOutput =
            Self.measureBaselineUnary(
                iterations: 1, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
            ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initialOutput) { iterations in
            Self.measureBaselineUnary(
                iterations: iterations, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
            )
        }
    }

    private static func makeBinaryBaseline<Vector: SIMDBenchDoubleVector>(
        kind: SIMDPerformanceBaseline,
        lhsInputs: [Vector],
        rhsInputs: [Vector],
        bridgeLoop: @escaping BaselineBinaryBridgeLoop
    ) -> SIMDBenchBaseline<Vector> {
        let tableMask = Int64(SIMDBenchInputTables.tableMask)
        let initialOutput =
            Self.measureBaselineBinary(
                iterations: 1,
                tableMask: tableMask,
                lhsInputs: lhsInputs,
                rhsInputs: rhsInputs,
                bridgeLoop: bridgeLoop
            ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initialOutput) { iterations in
            Self.measureBaselineBinary(
                iterations: iterations,
                tableMask: tableMask,
                lhsInputs: lhsInputs,
                rhsInputs: rhsInputs,
                bridgeLoop: bridgeLoop
            )
        }
    }

    private static func makeTernaryBaseline<Vector: SIMDBenchDoubleVector>(
        kind: SIMDPerformanceBaseline,
        firstInputs: [Vector],
        secondInputs: [Vector],
        thirdInputs: [Vector],
        bridgeLoop: @escaping BaselineTernaryBridgeLoop
    ) -> SIMDBenchBaseline<Vector> {
        let tableMask = Int64(SIMDBenchInputTables.tableMask)
        let initialOutput =
            Self.measureBaselineTernary(
                iterations: 1,
                tableMask: tableMask,
                firstInputs: firstInputs,
                secondInputs: secondInputs,
                thirdInputs: thirdInputs,
                bridgeLoop: bridgeLoop
            ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initialOutput) { iterations in
            Self.measureBaselineTernary(
                iterations: iterations,
                tableMask: tableMask,
                firstInputs: firstInputs,
                secondInputs: secondInputs,
                thirdInputs: thirdInputs,
                bridgeLoop: bridgeLoop
            )
        }
    }

    private static func makeDualUnaryBaseline<Vector: SIMDBenchDoubleVector>(
        kind: SIMDPerformanceBaseline,
        inputs: [Vector],
        bridgeLoop: @escaping BaselineDualUnaryBridgeLoop
    ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
        let tableMask = Int64(SIMDBenchInputTables.tableMask)
        let initialOutput =
            Self.measureBaselineDualUnary(
                iterations: 1, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
            ).accumulator
        return SIMDBenchBaseline(kind: kind, initialOutput: initialOutput) { iterations in
            Self.measureBaselineDualUnary(
                iterations: iterations, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
            )
        }
    }

    private static func measureBaselineDualUnary<Vector: SIMDBenchDoubleVector>(
        iterations: Int,
        tableMask: Int64,
        inputs: [Vector],
        bridgeLoop: BaselineDualUnaryBridgeLoop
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

    private static func measureBaselineUnary<Vector: SIMDBenchDoubleVector>(
        iterations: Int,
        tableMask: Int64,
        inputs: [Vector],
        bridgeLoop: BaselineUnaryBridgeLoop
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

    private static func measureBaselineBinary<Vector: SIMDBenchDoubleVector>(
        iterations: Int,
        tableMask: Int64,
        lhsInputs: [Vector],
        rhsInputs: [Vector],
        bridgeLoop: BaselineBinaryBridgeLoop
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

    private static func measureBaselineTernary<Vector: SIMDBenchDoubleVector>(
        iterations: Int,
        tableMask: Int64,
        firstInputs: [Vector],
        secondInputs: [Vector],
        thirdInputs: [Vector],
        bridgeLoop: BaselineTernaryBridgeLoop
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
