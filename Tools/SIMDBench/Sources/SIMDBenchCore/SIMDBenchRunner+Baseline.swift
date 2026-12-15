import CBaselineBridge
import SwiftSIMDMathTestSupport

private typealias BaselineUnaryBridgeLoop = (
    Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>
) -> Void
private typealias BaselineBinaryBridgeLoop = (
    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
) -> Void
private typealias BaselineTernaryBridgeLoop = (
    Int64, Int64, Int64,
    UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
) -> Void
private typealias BaselineDualUnaryBridgeLoop = (
    Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>, UnsafeMutablePointer<Double>
) -> Void

extension SIMDBenchRunner {
    private static var transcendentalBaselineKind: SIMDBaselineKind {
        #if os(Linux)
            .sleef
        #else
            .appleSIMD
        #endif
    }

    private static var intrinsicBaselineKind: SIMDBaselineKind {
        #if os(Linux)
            .neon
        #else
            .appleSIMD
        #endif
    }

    static func unaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDUnaryOperation, inputs: [Vector]
    ) -> SIMDBenchBaseline<Vector> {
        func makeBaseline(
            kind: SIMDBaselineKind = Self.transcendentalBaselineKind,
            bridgeLoop: @escaping BaselineUnaryBridgeLoop
        ) -> SIMDBenchBaseline<Vector> {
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
        case .sign: makeBaseline(kind: Self.intrinsicBaselineKind, bridgeLoop: bench_baseline_buf_sign)
        case .fract: makeBaseline(kind: Self.intrinsicBaselineKind, bridgeLoop: bench_baseline_buf_fract)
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
        }
    }

    static func dualUnaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDDualUnaryOperation, inputs: [Vector]
    ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
        switch op {
        case .sincos:
            Self.makeDualUnaryBaseline(inputs: inputs, bridgeLoop: bench_baseline_buf_sincos)

        case .sincospi:
            Self.makeDualUnaryBaseline(inputs: inputs, bridgeLoop: bench_baseline_buf_sincospi)
        }
    }

    static func binaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDBinaryOperation, lhsInputs: [Vector], rhsInputs: [Vector]
    ) -> SIMDBenchBaseline<Vector> {
        func makeBaseline(
            kind: SIMDBaselineKind = Self.transcendentalBaselineKind,
            bridgeLoop: @escaping BaselineBinaryBridgeLoop
        ) -> SIMDBenchBaseline<Vector> {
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
        case .minimum: makeBaseline(kind: Self.intrinsicBaselineKind, bridgeLoop: bench_baseline_buf_minimum)
        case .maximum: makeBaseline(kind: Self.intrinsicBaselineKind, bridgeLoop: bench_baseline_buf_maximum)
        case .step: makeBaseline(kind: Self.intrinsicBaselineKind, bridgeLoop: bench_baseline_buf_step)
        }
    }

    static func ternaryBaseline<Vector: SIMDBenchDoubleVector>(
        for op: SIMDTernaryOperation,
        firstInputs: [Vector],
        secondInputs: [Vector],
        thirdInputs: [Vector]
    ) -> SIMDBenchBaseline<Vector> {
        func makeBaseline(bridgeLoop: @escaping BaselineTernaryBridgeLoop) -> SIMDBenchBaseline<Vector> {
            Self.makeTernaryBaseline(
                firstInputs: firstInputs,
                secondInputs: secondInputs,
                thirdInputs: thirdInputs,
                bridgeLoop: bridgeLoop
            )
        }
        return switch op {
        case .clamp: makeBaseline(bridgeLoop: bench_baseline_buf_clamp)
        case .clampPropagating: makeBaseline(bridgeLoop: bench_baseline_buf_clampPropagating)
        case .mix: makeBaseline(bridgeLoop: bench_baseline_buf_mix)
        case .smoothstep: makeBaseline(bridgeLoop: bench_baseline_buf_smoothstep)
        }
    }

    private static func makeUnaryBaseline<Vector: SIMDBenchDoubleVector>(
        kind: SIMDBaselineKind,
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
        kind: SIMDBaselineKind,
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
        return SIMDBenchBaseline(kind: Self.intrinsicBaselineKind, initialOutput: initialOutput) { iterations in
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
        inputs: [Vector],
        bridgeLoop: @escaping BaselineDualUnaryBridgeLoop
    ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
        let tableMask = Int64(SIMDBenchInputTables.tableMask)
        let initialOutput =
            Self.measureBaselineDualUnary(
                iterations: 1, tableMask: tableMask, inputs: inputs, bridgeLoop: bridgeLoop
            ).accumulator
        return SIMDBenchBaseline(kind: Self.transcendentalBaselineKind, initialOutput: initialOutput) { iterations in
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
