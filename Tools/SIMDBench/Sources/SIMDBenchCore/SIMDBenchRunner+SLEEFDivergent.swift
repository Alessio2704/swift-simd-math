#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(__always)
        private static func benchSLEEFBuf(
            _ label: String,
            _ cFn: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            baseline: SIMDBaselineKind = .sleef,
            iters: Int = 500_000,
            isQuick: Bool,
            _ table: [SIMD8<Double>],
            _ swift: (SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            runLinuxBufferComparison(
                label: label, baseline: baseline, iters: iters, isQuick: isQuick,
                table: table, swift: swift, cLoop: cFn
            )
        }

        public static func runDivergentUnaryBenchmark(
            _ op: SIMDUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch SIMDUnaryBenchPartition(op) {
            case .core(let coreOp):
                return runDivergentSLEEFUnaryCore(coreOp, isQuick: isQuick)

            case .extended(let extOp):
                return runDivergentSLEEFUnaryExtended(extOp, isQuick: isQuick)
            }
        }

        private static func runDivergentSLEEFUnaryCore(
            _ op: SIMDUnaryCoreOp,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let logT = SIMDBenchDivergentTables.logTable
            let unitT = SIMDBenchDivergentTables.unitSignedTable
            let trigT = SIMDBenchDivergentTables.trigTable
            switch op {
            case .exp: return benchSLEEFBuf(n, sleef_bench_buf_exp, isQuick: isQuick, expT) { SIMDMath.exp($0) }
            case .exp2: return benchSLEEFBuf(n, sleef_bench_buf_exp2, isQuick: isQuick, expT) { SIMDMath.exp2($0) }
            case .exp10: return benchSLEEFBuf(n, sleef_bench_buf_exp10, isQuick: isQuick, expT) { SIMDMath.exp10($0) }
            case .expm1: return benchSLEEFBuf(n, sleef_bench_buf_expm1, isQuick: isQuick, expT) { SIMDMath.expm1($0) }
            case .log: return benchSLEEFBuf(n, sleef_bench_buf_log, isQuick: isQuick, logT) { SIMDMath.log($0) }
            case .log2: return benchSLEEFBuf(n, sleef_bench_buf_log2, isQuick: isQuick, logT) { SIMDMath.log2($0) }
            case .log10: return benchSLEEFBuf(n, sleef_bench_buf_log10, isQuick: isQuick, logT) { SIMDMath.log10($0) }
            case .log1p: return benchSLEEFBuf(n, sleef_bench_buf_log1p, isQuick: isQuick, unitT) { SIMDMath.log1p($0) }
            case .sin: return benchSLEEFBuf(n, sleef_bench_buf_sin, isQuick: isQuick, trigT) { SIMDMath.sin($0) }
            case .cos: return benchSLEEFBuf(n, sleef_bench_buf_cos, isQuick: isQuick, trigT) { SIMDMath.cos($0) }
            case .tan: return benchSLEEFBuf(n, sleef_bench_buf_tan, isQuick: isQuick, trigT) { SIMDMath.tan($0) }
            case .asin: return benchSLEEFBuf(n, sleef_bench_buf_asin, isQuick: isQuick, unitT) { SIMDMath.asin($0) }
            case .acos: return benchSLEEFBuf(n, sleef_bench_buf_acos, isQuick: isQuick, unitT) { SIMDMath.acos($0) }
            case .atan: return benchSLEEFBuf(n, sleef_bench_buf_atan, isQuick: isQuick, expT) { SIMDMath.atan($0) }
            case .sinpi: return benchSLEEFBuf(n, sleef_bench_buf_sinpi, isQuick: isQuick, trigT) { SIMDMath.sinpi($0) }
            case .cospi: return benchSLEEFBuf(n, sleef_bench_buf_cospi, isQuick: isQuick, trigT) { SIMDMath.cospi($0) }
            case .tanpi: return benchSLEEFBuf(n, sleef_bench_buf_tanpi, isQuick: isQuick, trigT) { SIMDMath.tanpi($0) }
            }
        }

        private static func runDivergentSLEEFUnaryExtended(
            _ op: SIMDUnaryExtendedOp,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let acoshT = SIMDBenchDivergentTables.acoshTable
            let unitT = SIMDBenchDivergentTables.unitSignedTable
            let erfT = SIMDBenchDivergentTables.erfTable
            let gammaT = SIMDBenchDivergentTables.gammaTable
            switch op {
            case .abs:
                return benchSLEEFBuf(n, sleef_bench_buf_abs, iters: 5_000_000, isQuick: isQuick, expT) { x in
                    SIMDMath.abs(x)
                }

            case .cbrt: return benchSLEEFBuf(n, sleef_bench_buf_cbrt, isQuick: isQuick, expT) { SIMDMath.cbrt($0) }

            case .sign:
                return benchSLEEFBuf(
                    n, sleef_bench_buf_sign, baseline: .neon, iters: 5_000_000, isQuick: isQuick, expT
                ) { x in
                    SIMDMath.sign(x)
                }

            case .fract:
                return benchSLEEFBuf(
                    n, sleef_bench_buf_fract, baseline: .neon, iters: 5_000_000, isQuick: isQuick, expT
                ) { x in
                    SIMDMath.fract(x)
                }

            case .sinh: return benchSLEEFBuf(n, sleef_bench_buf_sinh, isQuick: isQuick, expT) { SIMDMath.sinh($0) }
            case .cosh: return benchSLEEFBuf(n, sleef_bench_buf_cosh, isQuick: isQuick, expT) { SIMDMath.cosh($0) }
            case .tanh: return benchSLEEFBuf(n, sleef_bench_buf_tanh, isQuick: isQuick, expT) { SIMDMath.tanh($0) }
            case .asinh: return benchSLEEFBuf(n, sleef_bench_buf_asinh, isQuick: isQuick, expT) { SIMDMath.asinh($0) }
            case .acosh: return benchSLEEFBuf(n, sleef_bench_buf_acosh, isQuick: isQuick, acoshT) { SIMDMath.acosh($0) }
            case .atanh: return benchSLEEFBuf(n, sleef_bench_buf_atanh, isQuick: isQuick, unitT) { SIMDMath.atanh($0) }
            case .erf: return benchSLEEFBuf(n, sleef_bench_buf_erf, isQuick: isQuick, erfT) { SIMDMath.erf($0) }
            case .erfc: return benchSLEEFBuf(n, sleef_bench_buf_erfc, isQuick: isQuick, erfT) { SIMDMath.erfc($0) }

            case .tgamma:
                return benchSLEEFBuf(n, sleef_bench_buf_tgamma, iters: 250_000, isQuick: isQuick, gammaT) { x in
                    SIMDMath.tgamma(x)
                }

            case .lgamma:
                return benchSLEEFBuf(n, sleef_bench_buf_lgamma, iters: 250_000, isQuick: isQuick, gammaT) { x in
                    SIMDMath.lgamma(x)
                }
            }
        }
    }
#endif
