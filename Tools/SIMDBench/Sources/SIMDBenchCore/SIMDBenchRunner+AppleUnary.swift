#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

    extension SIMDBenchRunner {
        @inline(__always)
        private static func benchAppleUnary(
            _ op: SIMDUnaryOperation,
            iters: Int = 500_000,
            isQuick: Bool,
            _ initV: SIMD8<Double>,
            _ swift: (SIMD8<Double>) -> SIMD8<Double>,
            _ apple: (SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            runComparison(
                label: op.rawValue,
                iters: iters,
                isQuick: isQuick,
                initV: initV,
                swift: swift,
                apple: apple
            )
        }

        public static func runUnaryBenchmark(
            _ op: SIMDUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch op {
            case .exp, .exp2, .exp10, .expm1, .log, .log2, .log10, .log1p,
                .sin, .cos, .tan, .asin, .acos, .atan, .sinpi, .cospi, .tanpi:
                return runUnaryCoreBenchmark(op, isQuick: isQuick)

            case .abs, .cbrt, .sign, .fract, .sinh, .cosh, .tanh,
                .asinh, .acosh, .atanh, .erf, .erfc, .tgamma, .lgamma:
                return runUnaryExtendedBenchmark(op, isQuick: isQuick)
            }
        }

        private static func runUnaryCoreBenchmark(
            _ op: SIMDUnaryOperation,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            switch op {
            case .exp: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.exp($0) }, { simd.exp($0) })
            case .exp2: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.exp2($0) }, { simd.exp2($0) })
            case .exp10: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.exp10($0) }, { simd.exp10($0) })
            case .expm1: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.expm1($0) }, { simd.expm1($0) })
            case .log: benchAppleUnary(op, isQuick: isQuick, logInput, { SIMDMath.log($0) }, { simd.log($0) })
            case .log2: benchAppleUnary(op, isQuick: isQuick, logInput, { SIMDMath.log2($0) }, { simd.log2($0) })
            case .log10: benchAppleUnary(op, isQuick: isQuick, logInput, { SIMDMath.log10($0) }, { simd.log10($0) })
            case .log1p: benchAppleUnary(op, isQuick: isQuick, unitSigned, { SIMDMath.log1p($0) }, { simd.log1p($0) })
            case .sin: benchAppleUnary(op, isQuick: isQuick, trigInput, { SIMDMath.sin($0) }, { simd.sin($0) })
            case .cos: benchAppleUnary(op, isQuick: isQuick, trigInput, { SIMDMath.cos($0) }, { simd.cos($0) })
            case .tan: benchAppleUnary(op, isQuick: isQuick, trigInput, { SIMDMath.tan($0) }, { simd.tan($0) })
            case .asin: benchAppleUnary(op, isQuick: isQuick, unitSigned, { SIMDMath.asin($0) }, { simd.asin($0) })
            case .acos: benchAppleUnary(op, isQuick: isQuick, unitSigned, { SIMDMath.acos($0) }, { simd.acos($0) })
            case .atan: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.atan($0) }, { simd.atan($0) })
            case .sinpi: benchAppleUnary(op, isQuick: isQuick, trigInput, { SIMDMath.sinpi($0) }, { simd.sinpi($0) })
            case .cospi: benchAppleUnary(op, isQuick: isQuick, trigInput, { SIMDMath.cospi($0) }, { simd.cospi($0) })
            case .tanpi: benchAppleUnary(op, isQuick: isQuick, trigInput, { SIMDMath.tanpi($0) }, { simd.tanpi($0) })
            default: fatalError("Unexpected op in runUnaryCoreBenchmark: \(op)")
            }
        }

        private static func runUnaryExtendedBenchmark(
            _ op: SIMDUnaryOperation,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            switch op {
            case .abs:
                benchAppleUnary(
                    op, iters: 5_000_000, isQuick: isQuick, expInput,
                    { SIMDMath.abs($0) }, { appleAbs($0) })

            case .cbrt: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.cbrt($0) }, { simd.cbrt($0) })

            case .sign:
                benchAppleUnary(
                    op, iters: 5_000_000, isQuick: isQuick, expInput,
                    { SIMDMath.sign($0) }, { appleSign($0) })

            case .fract:
                benchAppleUnary(
                    op, iters: 5_000_000, isQuick: isQuick, expInput,
                    { SIMDMath.fract($0) }, { appleFract($0) })

            case .sinh: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.sinh($0) }, { simd.sinh($0) })
            case .cosh: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.cosh($0) }, { simd.cosh($0) })
            case .tanh: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.tanh($0) }, { simd.tanh($0) })
            case .asinh: benchAppleUnary(op, isQuick: isQuick, expInput, { SIMDMath.asinh($0) }, { simd.asinh($0) })
            case .acosh: benchAppleUnary(op, isQuick: isQuick, acoshInput, { SIMDMath.acosh($0) }, { simd.acosh($0) })
            case .atanh: benchAppleUnary(op, isQuick: isQuick, unitSigned, { SIMDMath.atanh($0) }, { simd.atanh($0) })
            case .erf: benchAppleUnary(op, isQuick: isQuick, erfInput, { SIMDMath.erf($0) }, { simd.erf($0) })
            case .erfc: benchAppleUnary(op, isQuick: isQuick, erfInput, { SIMDMath.erfc($0) }, { simd.erfc($0) })

            case .tgamma:
                benchAppleUnary(
                    op, iters: 250_000, isQuick: isQuick, gammaInput,
                    { SIMDMath.tgamma($0) }, { simd.tgamma($0) })

            case .lgamma:
                benchAppleUnary(
                    op, iters: 250_000, isQuick: isQuick, gammaInput,
                    { SIMDMath.lgamma($0) }, { simd.lgamma($0) })

            default: fatalError("Unexpected op in runUnaryExtendedBenchmark: \(op)")
            }
        }

        @inline(__always)
        private static func appleAbs(_ v: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.abs(v.lowHalf), highHalf: simd.abs(v.highHalf))
        }

        @inline(__always)
        private static func appleSign(_ v: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.sign(v.lowHalf), highHalf: simd.sign(v.highHalf))
        }

        @inline(__always)
        private static func appleFract(_ v: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.fract(v.lowHalf), highHalf: simd.fract(v.highHalf))
        }
    }
#endif
