#if canImport(simd)
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        static func unaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            func makeBaseline<AppleKernel: SIMDBenchUnaryKernel>(
                _ kernel: AppleKernel.Type
            ) -> SIMDBenchBaseline<Vector> {
                Self.appleUnaryBaseline(kernel: kernel, inputs: inputs)
            }
            return switch op {
            case .exp: makeBaseline(AppleBenchExp.self)
            case .exp2: makeBaseline(AppleBenchExp2.self)
            case .exp10: makeBaseline(AppleBenchExp10.self)
            case .expm1: makeBaseline(AppleBenchExpm1.self)
            case .log: makeBaseline(AppleBenchLog.self)
            case .log2: makeBaseline(AppleBenchLog2.self)
            case .log10: makeBaseline(AppleBenchLog10.self)
            case .log1p: makeBaseline(AppleBenchLog1p.self)
            case .sin: makeBaseline(AppleBenchSin.self)
            case .cos: makeBaseline(AppleBenchCos.self)
            case .tan: makeBaseline(AppleBenchTan.self)
            case .asin: makeBaseline(AppleBenchAsin.self)
            case .acos: makeBaseline(AppleBenchAcos.self)
            case .atan: makeBaseline(AppleBenchAtan.self)
            case .sinpi: makeBaseline(AppleBenchSinpi.self)
            case .cospi: makeBaseline(AppleBenchCospi.self)
            case .tanpi: makeBaseline(AppleBenchTanpi.self)
            case .abs: makeBaseline(AppleBenchAbs.self)
            case .cbrt: makeBaseline(AppleBenchCbrt.self)
            case .sign: makeBaseline(AppleBenchSign.self)
            case .fract: makeBaseline(AppleBenchFract.self)
            case .sinh: makeBaseline(AppleBenchSinh.self)
            case .cosh: makeBaseline(AppleBenchCosh.self)
            case .tanh: makeBaseline(AppleBenchTanh.self)
            case .asinh: makeBaseline(AppleBenchAsinh.self)
            case .acosh: makeBaseline(AppleBenchAcosh.self)
            case .atanh: makeBaseline(AppleBenchAtanh.self)
            case .erf: makeBaseline(AppleBenchErf.self)
            case .erfc: makeBaseline(AppleBenchErfc.self)
            case .tgamma: makeBaseline(AppleBenchTgamma.self)
            case .lgamma: makeBaseline(AppleBenchLgamma.self)
            }
        }

        static func dualUnaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDDualUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
            switch op {
            case .sincos: Self.appleDualUnaryBaseline(kernel: AppleBenchSincos.self, inputs: inputs)
            case .sincospi: Self.appleDualUnaryBaseline(kernel: AppleBenchSincospi.self, inputs: inputs)
            }
        }

        static func binaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDBinaryOperation, lhsInputs: [Vector], rhsInputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            func makeBaseline<AppleKernel: SIMDBenchBinaryKernel>(
                _ kernel: AppleKernel.Type
            ) -> SIMDBenchBaseline<Vector> {
                Self.appleBinaryBaseline(kernel: kernel, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
            }
            return switch op {
            case .pow: makeBaseline(AppleBenchPow.self)
            case .atan2: makeBaseline(AppleBenchAtan2.self)
            case .hypot: makeBaseline(AppleBenchHypot.self)
            case .min, .minimum: makeBaseline(AppleBenchMin.self)
            case .max, .maximum: makeBaseline(AppleBenchMax.self)
            case .step: makeBaseline(AppleBenchStep.self)
            }
        }

        static func ternaryBaseline<Vector: SIMDBenchDoubleVector>(
            for op: SIMDTernaryOperation,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            func makeBaseline<AppleKernel: SIMDBenchTernaryKernel>(
                _ kernel: AppleKernel.Type
            ) -> SIMDBenchBaseline<Vector> {
                Self.appleTernaryBaseline(
                    kernel: kernel, firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
                )
            }
            return switch op {
            case .clamp, .clampPropagating: makeBaseline(AppleBenchClamp.self)
            case .mix: makeBaseline(AppleBenchMix.self)
            case .smoothstep: makeBaseline(AppleBenchSmoothstep.self)
            }
        }

        private static func appleUnaryBaseline<Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchUnaryKernel>(
            kernel _: AppleKernel.Type, inputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            SIMDBenchBaseline(
                kind: .appleSIMD,
                initialOutput: Vector.applyUnary(AppleKernel.self, to: inputs[0])
            ) { iterations in
                Self.measureUnary(kernel: AppleKernel.self, iterations: iterations, inputs: inputs)
            }
        }

        private static func appleDualUnaryBaseline<
            Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchDualUnaryKernel
        >(
            kernel _: AppleKernel.Type, inputs: [Vector]
        ) -> SIMDBenchBaseline<SIMDBenchDualOutput<Vector>> {
            let initialPair = Vector.applyDualUnary(AppleKernel.self, to: inputs[0])
            return SIMDBenchBaseline(
                kind: .appleSIMD,
                initialOutput: SIMDBenchDualOutput(first: initialPair.first, second: initialPair.second)
            ) { iterations in
                Self.measureDualUnary(kernel: AppleKernel.self, iterations: iterations, inputs: inputs)
            }
        }

        private static func appleBinaryBaseline<
            Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchBinaryKernel
        >(
            kernel _: AppleKernel.Type, lhsInputs: [Vector], rhsInputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            SIMDBenchBaseline(
                kind: .appleSIMD,
                initialOutput: Vector.applyBinary(AppleKernel.self, to: lhsInputs[0], rhsInputs[0])
            ) { iterations in
                Self.measureBinary(
                    kernel: AppleKernel.self, iterations: iterations, lhsInputs: lhsInputs, rhsInputs: rhsInputs
                )
            }
        }

        private static func appleTernaryBaseline<
            Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchTernaryKernel
        >(
            kernel _: AppleKernel.Type,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector]
        ) -> SIMDBenchBaseline<Vector> {
            SIMDBenchBaseline(
                kind: .appleSIMD,
                initialOutput: Vector.applyTernary(
                    AppleKernel.self, to: firstInputs[0], secondInputs[0], thirdInputs[0]
                )
            ) { iterations in
                Self.measureTernary(
                    kernel: AppleKernel.self,
                    iterations: iterations,
                    firstInputs: firstInputs,
                    secondInputs: secondInputs,
                    thirdInputs: thirdInputs
                )
            }
        }
    }
#endif
