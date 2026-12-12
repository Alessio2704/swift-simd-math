#if canImport(simd)
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        static func makeUnaryRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDUnaryOperation, table: [V]
        ) -> SIMDBenchRefPlan<V> {
            func ref<A: SIMDBenchUnaryKernel>(_ a: A.Type) -> SIMDBenchRefPlan<V> {
                Self.appleUnaryRefPlan(a, table: table)
            }
            return switch op {
            case .exp: ref(AppleBenchExp.self)
            case .exp2: ref(AppleBenchExp2.self)
            case .exp10: ref(AppleBenchExp10.self)
            case .expm1: ref(AppleBenchExpm1.self)
            case .log: ref(AppleBenchLog.self)
            case .log2: ref(AppleBenchLog2.self)
            case .log10: ref(AppleBenchLog10.self)
            case .log1p: ref(AppleBenchLog1p.self)
            case .sin: ref(AppleBenchSin.self)
            case .cos: ref(AppleBenchCos.self)
            case .tan: ref(AppleBenchTan.self)
            case .asin: ref(AppleBenchAsin.self)
            case .acos: ref(AppleBenchAcos.self)
            case .atan: ref(AppleBenchAtan.self)
            case .sinpi: ref(AppleBenchSinpi.self)
            case .cospi: ref(AppleBenchCospi.self)
            case .tanpi: ref(AppleBenchTanpi.self)
            case .abs: ref(AppleBenchAbs.self)
            case .cbrt: ref(AppleBenchCbrt.self)
            case .sign: ref(AppleBenchSign.self)
            case .fract: ref(AppleBenchFract.self)
            case .sinh: ref(AppleBenchSinh.self)
            case .cosh: ref(AppleBenchCosh.self)
            case .tanh: ref(AppleBenchTanh.self)
            case .asinh: ref(AppleBenchAsinh.self)
            case .acosh: ref(AppleBenchAcosh.self)
            case .atanh: ref(AppleBenchAtanh.self)
            case .erf: ref(AppleBenchErf.self)
            case .erfc: ref(AppleBenchErfc.self)
            case .tgamma: ref(AppleBenchTgamma.self)
            case .lgamma: ref(AppleBenchLgamma.self)
            }
        }

        static func makeDualRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDDualUnaryOperation, table: [V]
        ) -> SIMDBenchDualRefPlan<V> {
            switch op {
            case .sincos: Self.appleDualUnaryRefPlan(AppleBenchSincos.self, table: table)
            case .sincospi: Self.appleDualUnaryRefPlan(AppleBenchSincospi.self, table: table)
            }
        }

        static func makeBinaryRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDBinaryOperation, aTable: [V], bTable: [V]
        ) -> SIMDBenchRefPlan<V> {
            func ref<A: SIMDBenchBinaryKernel>(_ a: A.Type) -> SIMDBenchRefPlan<V> {
                Self.appleBinaryRefPlan(a, aTable: aTable, bTable: bTable)
            }
            return switch op {
            case .pow: ref(AppleBenchPow.self)
            case .atan2: ref(AppleBenchAtan2.self)
            case .hypot: ref(AppleBenchHypot.self)
            case .min, .minimum: ref(AppleBenchMin.self)
            case .max, .maximum: ref(AppleBenchMax.self)
            case .step: ref(AppleBenchStep.self)
            }
        }

        static func makeTernaryRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDTernaryOperation, aTable: [V], bTable: [V], cTable: [V]
        ) -> SIMDBenchRefPlan<V> {
            func ref<A: SIMDBenchTernaryKernel>(_ a: A.Type) -> SIMDBenchRefPlan<V> {
                Self.appleTernaryRefPlan(a, aTable: aTable, bTable: bTable, cTable: cTable)
            }
            return switch op {
            case .clamp, .clampPropagating: ref(AppleBenchClamp.self)
            case .mix: ref(AppleBenchMix.self)
            case .smoothstep: ref(AppleBenchSmoothstep.self)
            }
        }

        private static func appleUnaryRefPlan<V: SIMDBenchDoubleVector, A: SIMDBenchUnaryKernel>(
            _: A.Type, table: [V]
        ) -> SIMDBenchRefPlan<V> {
            SIMDBenchRefPlan(
                baseline: .appleSIMD,
                refInit: V.applyUnary(A.self, table[0])
            ) { iters in
                Self.measureUnaryBuf(A.self, iters: iters, table: table)
            }
        }

        private static func appleDualUnaryRefPlan<V: SIMDBenchDoubleVector, A: SIMDBenchDualUnaryKernel>(
            _: A.Type, table: [V]
        ) -> SIMDBenchDualRefPlan<V> {
            let initPair = V.applyDualUnary(A.self, table[0])
            return SIMDBenchDualRefPlan(
                baseline: .appleSIMD,
                refInit: SIMDBenchDualPair(first: initPair.first, second: initPair.second)
            ) { iters in
                Self.measureDualUnaryBuf(A.self, iters: iters, table: table)
            }
        }

        private static func appleBinaryRefPlan<V: SIMDBenchDoubleVector, A: SIMDBenchBinaryKernel>(
            _: A.Type, aTable: [V], bTable: [V]
        ) -> SIMDBenchRefPlan<V> {
            SIMDBenchRefPlan(
                baseline: .appleSIMD,
                refInit: V.applyBinary(A.self, aTable[0], bTable[0])
            ) { iters in
                Self.measureBinaryBuf(A.self, iters: iters, aTable: aTable, bTable: bTable)
            }
        }

        private static func appleTernaryRefPlan<V: SIMDBenchDoubleVector, A: SIMDBenchTernaryKernel>(
            _: A.Type, aTable: [V], bTable: [V], cTable: [V]
        ) -> SIMDBenchRefPlan<V> {
            SIMDBenchRefPlan(
                baseline: .appleSIMD,
                refInit: V.applyTernary(A.self, aTable[0], bTable[0], cTable[0])
            ) { iters in
                Self.measureTernaryBuf(A.self, iters: iters, aTable: aTable, bTable: bTable, cTable: cTable)
            }
        }
    }
#endif
