#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(__always)
        private static func benchSLEEFUnary(
            _ label: String,
            _ cFn: (Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            baseline: SIMDBaselineKind = .sleef,
            iters: Int = 500_000,
            isQuick: Bool,
            _ initV: SIMD8<Double>,
            _ swift: (SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            runComparison(
                label: label,
                baseline: baseline,
                iters: iters,
                isQuick: isQuick,
                initV: initV,
                swift: swift,
                cLoop: cFn
            )
        }

        public static func runUnaryBenchmark(
            _ op: SIMDUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch SIMDUnaryBenchPartition(op) {
            case .core(let coreOp):
                return runUnaryCoreBenchmark(coreOp, isQuick: isQuick)

            case .extended(let extOp):
                return runUnaryExtendedBenchmark(extOp, isQuick: isQuick)
            }
        }

        private static func runUnaryCoreBenchmark(
            _ op: SIMDUnaryCoreOp,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            return switch op {
            case .exp: benchSLEEFUnary(n, sleef_bench_exp, isQuick: isQuick, expInput) { SIMDMath.exp($0) }
            case .exp2: benchSLEEFUnary(n, sleef_bench_exp2, isQuick: isQuick, expInput) { SIMDMath.exp2($0) }
            case .exp10: benchSLEEFUnary(n, sleef_bench_exp10, isQuick: isQuick, expInput) { SIMDMath.exp10($0) }
            case .expm1: benchSLEEFUnary(n, sleef_bench_expm1, isQuick: isQuick, expInput) { SIMDMath.expm1($0) }
            case .log: benchSLEEFUnary(n, sleef_bench_log, isQuick: isQuick, logInput) { SIMDMath.log($0) }
            case .log2: benchSLEEFUnary(n, sleef_bench_log2, isQuick: isQuick, logInput) { SIMDMath.log2($0) }
            case .log10: benchSLEEFUnary(n, sleef_bench_log10, isQuick: isQuick, logInput) { SIMDMath.log10($0) }
            case .log1p: benchSLEEFUnary(n, sleef_bench_log1p, isQuick: isQuick, unitSigned) { SIMDMath.log1p($0) }
            case .sin: benchSLEEFUnary(n, sleef_bench_sin, isQuick: isQuick, trigInput) { SIMDMath.sin($0) }
            case .cos: benchSLEEFUnary(n, sleef_bench_cos, isQuick: isQuick, trigInput) { SIMDMath.cos($0) }
            case .tan: benchSLEEFUnary(n, sleef_bench_tan, isQuick: isQuick, trigInput) { SIMDMath.tan($0) }
            case .asin: benchSLEEFUnary(n, sleef_bench_asin, isQuick: isQuick, unitSigned) { SIMDMath.asin($0) }
            case .acos: benchSLEEFUnary(n, sleef_bench_acos, isQuick: isQuick, unitSigned) { SIMDMath.acos($0) }
            case .atan: benchSLEEFUnary(n, sleef_bench_atan, isQuick: isQuick, expInput) { SIMDMath.atan($0) }
            case .sinpi: benchSLEEFUnary(n, sleef_bench_sinpi, isQuick: isQuick, trigInput) { SIMDMath.sinpi($0) }
            case .cospi: benchSLEEFUnary(n, sleef_bench_cospi, isQuick: isQuick, trigInput) { SIMDMath.cospi($0) }
            case .tanpi: benchSLEEFUnary(n, sleef_bench_tanpi, isQuick: isQuick, trigInput) { SIMDMath.tanpi($0) }
            }
        }

        private static func runUnaryExtendedBenchmark(
            _ op: SIMDUnaryExtendedOp,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            return switch op {
            case .abs:
                benchSLEEFUnary(n, sleef_bench_abs, iters: 5_000_000, isQuick: isQuick, expInput) { x in
                    SIMDMath.abs(x)
                }

            case .cbrt: benchSLEEFUnary(n, sleef_bench_cbrt, isQuick: isQuick, expInput) { SIMDMath.cbrt($0) }

            case .sign:
                benchSLEEFUnary(
                    n, sleef_bench_sign, baseline: .neon, iters: 5_000_000, isQuick: isQuick, expInput
                ) { x in
                    SIMDMath.sign(x)
                }

            case .fract:
                benchSLEEFUnary(
                    n, sleef_bench_fract, baseline: .neon, iters: 5_000_000, isQuick: isQuick, expInput
                ) { x in
                    SIMDMath.fract(x)
                }

            case .sinh: benchSLEEFUnary(n, sleef_bench_sinh, isQuick: isQuick, expInput) { SIMDMath.sinh($0) }
            case .cosh: benchSLEEFUnary(n, sleef_bench_cosh, isQuick: isQuick, expInput) { SIMDMath.cosh($0) }
            case .tanh: benchSLEEFUnary(n, sleef_bench_tanh, isQuick: isQuick, expInput) { SIMDMath.tanh($0) }
            case .asinh: benchSLEEFUnary(n, sleef_bench_asinh, isQuick: isQuick, expInput) { SIMDMath.asinh($0) }
            case .acosh: benchSLEEFUnary(n, sleef_bench_acosh, isQuick: isQuick, acoshInput) { SIMDMath.acosh($0) }
            case .atanh: benchSLEEFUnary(n, sleef_bench_atanh, isQuick: isQuick, unitSigned) { SIMDMath.atanh($0) }
            case .erf: benchSLEEFUnary(n, sleef_bench_erf, isQuick: isQuick, erfInput) { SIMDMath.erf($0) }
            case .erfc: benchSLEEFUnary(n, sleef_bench_erfc, isQuick: isQuick, erfInput) { SIMDMath.erfc($0) }

            case .tgamma:
                benchSLEEFUnary(n, sleef_bench_tgamma, iters: 250_000, isQuick: isQuick, gammaInput) { x in
                    SIMDMath.tgamma(x)
                }

            case .lgamma:
                benchSLEEFUnary(n, sleef_bench_lgamma, iters: 250_000, isQuick: isQuick, gammaInput) { x in
                    SIMDMath.lgamma(x)
                }
            }
        }
    }
#endif
