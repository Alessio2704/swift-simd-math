#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        @inline(__always)
        static func runSLEEFUnary8(
            _ op: SIMDUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let logT = SIMDBenchDivergentTables.logTable
            let unitT = SIMDBenchDivergentTables.unitSignedTable
            let trigT = SIMDBenchDivergentTables.trigTable
            let acoshT = SIMDBenchDivergentTables.acoshTable
            let erfT = SIMDBenchDivergentTables.erfTable
            let gammaT = SIMDBenchDivergentTables.gammaTable
            @inline(__always)
            func run(
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>], baseline: SIMDBaselineKind = .sleef, iters: Int = 500_000,
                _ s: (SIMD8<Double>) -> SIMD8<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxUnary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    baseline: baseline, initV: v, table: t, swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .exp: run(expInput, expT, { SIMDMath.exp($0) }, sleef_bench_exp, sleef_bench_buf_exp)
            case .exp2: run(expInput, expT, { SIMDMath.exp2($0) }, sleef_bench_exp2, sleef_bench_buf_exp2)
            case .exp10: run(expInput, expT, { SIMDMath.exp10($0) }, sleef_bench_exp10, sleef_bench_buf_exp10)
            case .expm1: run(expInput, expT, { SIMDMath.expm1($0) }, sleef_bench_expm1, sleef_bench_buf_expm1)
            case .log: run(logInput, logT, { SIMDMath.log($0) }, sleef_bench_log, sleef_bench_buf_log)
            case .log2: run(logInput, logT, { SIMDMath.log2($0) }, sleef_bench_log2, sleef_bench_buf_log2)
            case .log10: run(logInput, logT, { SIMDMath.log10($0) }, sleef_bench_log10, sleef_bench_buf_log10)
            case .log1p: run(unitSigned, unitT, { SIMDMath.log1p($0) }, sleef_bench_log1p, sleef_bench_buf_log1p)
            case .sin: run(trigInput, trigT, { SIMDMath.sin($0) }, sleef_bench_sin, sleef_bench_buf_sin)
            case .cos: run(trigInput, trigT, { SIMDMath.cos($0) }, sleef_bench_cos, sleef_bench_buf_cos)
            case .tan: run(trigInput, trigT, { SIMDMath.tan($0) }, sleef_bench_tan, sleef_bench_buf_tan)
            case .asin: run(unitSigned, unitT, { SIMDMath.asin($0) }, sleef_bench_asin, sleef_bench_buf_asin)
            case .acos: run(unitSigned, unitT, { SIMDMath.acos($0) }, sleef_bench_acos, sleef_bench_buf_acos)
            case .atan: run(expInput, expT, { SIMDMath.atan($0) }, sleef_bench_atan, sleef_bench_buf_atan)
            case .sinpi: run(trigInput, trigT, { SIMDMath.sinpi($0) }, sleef_bench_sinpi, sleef_bench_buf_sinpi)
            case .cospi: run(trigInput, trigT, { SIMDMath.cospi($0) }, sleef_bench_cospi, sleef_bench_buf_cospi)
            case .tanpi: run(trigInput, trigT, { SIMDMath.tanpi($0) }, sleef_bench_tanpi, sleef_bench_buf_tanpi)
            case .abs: run(expInput, expT, iters: 5_000_000, { SIMDMath.abs($0) }, sleef_bench_abs, sleef_bench_buf_abs)
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, sleef_bench_cbrt, sleef_bench_buf_cbrt)

            case .sign:
                run(
                    expInput, expT, baseline: .neon, iters: 5_000_000, { SIMDMath.sign($0) }, sleef_bench_sign,
                    sleef_bench_buf_sign
                )

            case .fract:
                run(
                    expInput, expT, baseline: .neon, iters: 5_000_000, { SIMDMath.fract($0) }, sleef_bench_fract,
                    sleef_bench_buf_fract
                )

            case .sinh: run(expInput, expT, { SIMDMath.sinh($0) }, sleef_bench_sinh, sleef_bench_buf_sinh)
            case .cosh: run(expInput, expT, { SIMDMath.cosh($0) }, sleef_bench_cosh, sleef_bench_buf_cosh)
            case .tanh: run(expInput, expT, { SIMDMath.tanh($0) }, sleef_bench_tanh, sleef_bench_buf_tanh)
            case .asinh: run(expInput, expT, { SIMDMath.asinh($0) }, sleef_bench_asinh, sleef_bench_buf_asinh)
            case .acosh: run(acoshInput, acoshT, { SIMDMath.acosh($0) }, sleef_bench_acosh, sleef_bench_buf_acosh)
            case .atanh: run(unitSigned, unitT, { SIMDMath.atanh($0) }, sleef_bench_atanh, sleef_bench_buf_atanh)
            case .erf: run(erfInput, erfT, { SIMDMath.erf($0) }, sleef_bench_erf, sleef_bench_buf_erf)
            case .erfc: run(erfInput, erfT, { SIMDMath.erfc($0) }, sleef_bench_erfc, sleef_bench_buf_erfc)

            case .tgamma:
                run(
                    gammaInput, gammaT, iters: 250_000, { SIMDMath.tgamma($0) }, sleef_bench_tgamma,
                    sleef_bench_buf_tgamma)

            case .lgamma:
                run(
                    gammaInput, gammaT, iters: 250_000, { SIMDMath.lgamma($0) }, sleef_bench_lgamma,
                    sleef_bench_buf_lgamma)
            }
        }
    }
#endif
