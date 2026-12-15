#if canImport(simd)
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        static func makeUnaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            func makePlan<AppleKernel: SIMDBenchUnaryKernel>(
                _ kernel: AppleKernel.Type
            ) -> SIMDBenchBaselinePlan<Vector> {
                Self.appleUnaryBaselinePlan(kernel: kernel, inputs: inputs)
            }
            return switch op {
            case .exp: makePlan(AppleBenchExp.self)
            case .exp2: makePlan(AppleBenchExp2.self)
            case .exp10: makePlan(AppleBenchExp10.self)
            case .expm1: makePlan(AppleBenchExpm1.self)
            case .log: makePlan(AppleBenchLog.self)
            case .log2: makePlan(AppleBenchLog2.self)
            case .log10: makePlan(AppleBenchLog10.self)
            case .log1p: makePlan(AppleBenchLog1p.self)
            case .sin: makePlan(AppleBenchSin.self)
            case .cos: makePlan(AppleBenchCos.self)
            case .tan: makePlan(AppleBenchTan.self)
            case .asin: makePlan(AppleBenchAsin.self)
            case .acos: makePlan(AppleBenchAcos.self)
            case .atan: makePlan(AppleBenchAtan.self)
            case .sinpi: makePlan(AppleBenchSinpi.self)
            case .cospi: makePlan(AppleBenchCospi.self)
            case .tanpi: makePlan(AppleBenchTanpi.self)
            case .abs: makePlan(AppleBenchAbs.self)
            case .cbrt: makePlan(AppleBenchCbrt.self)
            case .sign: makePlan(AppleBenchSign.self)
            case .fract: makePlan(AppleBenchFract.self)
            case .sinh: makePlan(AppleBenchSinh.self)
            case .cosh: makePlan(AppleBenchCosh.self)
            case .tanh: makePlan(AppleBenchTanh.self)
            case .asinh: makePlan(AppleBenchAsinh.self)
            case .acosh: makePlan(AppleBenchAcosh.self)
            case .atanh: makePlan(AppleBenchAtanh.self)
            case .erf: makePlan(AppleBenchErf.self)
            case .erfc: makePlan(AppleBenchErfc.self)
            case .tgamma: makePlan(AppleBenchTgamma.self)
            case .lgamma: makePlan(AppleBenchLgamma.self)
            }
        }

        static func makeDualBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDDualUnaryOperation, inputs: [Vector]
        ) -> SIMDBenchBaselinePlan<SIMDBenchDualOutput<Vector>> {
            switch op {
            case .sincos: Self.appleDualUnaryBaselinePlan(kernel: AppleBenchSincos.self, inputs: inputs)
            case .sincospi: Self.appleDualUnaryBaselinePlan(kernel: AppleBenchSincospi.self, inputs: inputs)
            }
        }

        static func makeBinaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDBinaryOperation, lhsInputs: [Vector], rhsInputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            func makePlan<AppleKernel: SIMDBenchBinaryKernel>(
                _ kernel: AppleKernel.Type
            ) -> SIMDBenchBaselinePlan<Vector> {
                Self.appleBinaryBaselinePlan(kernel: kernel, lhsInputs: lhsInputs, rhsInputs: rhsInputs)
            }
            return switch op {
            case .pow: makePlan(AppleBenchPow.self)
            case .atan2: makePlan(AppleBenchAtan2.self)
            case .hypot: makePlan(AppleBenchHypot.self)
            case .min, .minimum: makePlan(AppleBenchMin.self)
            case .max, .maximum: makePlan(AppleBenchMax.self)
            case .step: makePlan(AppleBenchStep.self)
            }
        }

        static func makeTernaryBaselinePlan<Vector: SIMDBenchDoubleVector>(
            _ op: SIMDTernaryOperation,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            func makePlan<AppleKernel: SIMDBenchTernaryKernel>(
                _ kernel: AppleKernel.Type
            ) -> SIMDBenchBaselinePlan<Vector> {
                Self.appleTernaryBaselinePlan(
                    kernel: kernel, firstInputs: firstInputs, secondInputs: secondInputs, thirdInputs: thirdInputs
                )
            }
            return switch op {
            case .clamp, .clampPropagating: makePlan(AppleBenchClamp.self)
            case .mix: makePlan(AppleBenchMix.self)
            case .smoothstep: makePlan(AppleBenchSmoothstep.self)
            }
        }

        private static func appleUnaryBaselinePlan<Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchUnaryKernel>(
            kernel _: AppleKernel.Type, inputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            SIMDBenchBaselinePlan(
                baseline: .appleSIMD,
                initialOutput: Vector.applyUnary(AppleKernel.self, to: inputs[0])
            ) { iterations in
                Self.measureUnary(kernel: AppleKernel.self, iterations: iterations, inputs: inputs)
            }
        }

        private static func appleDualUnaryBaselinePlan<
            Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchDualUnaryKernel
        >(
            kernel _: AppleKernel.Type, inputs: [Vector]
        ) -> SIMDBenchBaselinePlan<SIMDBenchDualOutput<Vector>> {
            let initialPair = Vector.applyDualUnary(AppleKernel.self, to: inputs[0])
            return SIMDBenchBaselinePlan(
                baseline: .appleSIMD,
                initialOutput: SIMDBenchDualOutput(first: initialPair.first, second: initialPair.second)
            ) { iterations in
                Self.measureDualUnary(kernel: AppleKernel.self, iterations: iterations, inputs: inputs)
            }
        }

        private static func appleBinaryBaselinePlan<
            Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchBinaryKernel
        >(
            kernel _: AppleKernel.Type, lhsInputs: [Vector], rhsInputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            SIMDBenchBaselinePlan(
                baseline: .appleSIMD,
                initialOutput: Vector.applyBinary(AppleKernel.self, to: lhsInputs[0], rhsInputs[0])
            ) { iterations in
                Self.measureBinary(
                    kernel: AppleKernel.self, iterations: iterations, lhsInputs: lhsInputs, rhsInputs: rhsInputs
                )
            }
        }

        private static func appleTernaryBaselinePlan<
            Vector: SIMDBenchDoubleVector, AppleKernel: SIMDBenchTernaryKernel
        >(
            kernel _: AppleKernel.Type,
            firstInputs: [Vector],
            secondInputs: [Vector],
            thirdInputs: [Vector]
        ) -> SIMDBenchBaselinePlan<Vector> {
            SIMDBenchBaselinePlan(
                baseline: .appleSIMD,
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
