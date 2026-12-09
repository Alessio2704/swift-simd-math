#if os(Linux)
    import CSLEEFBridge
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        public static func runUnaryBenchmark(
            _ op: SIMDUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthUnaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentUnaryBenchmark(
            _ op: SIMDUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthUnaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthUnaryBenchmark(
            _ op: SIMDUnaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFUnary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFUnary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFUnary8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runSLEEFUnary2(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>], baseline: SIMDBaselineKind = .sleef,
                _ s: (SIMD2<Double>) -> SIMD2<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxUnary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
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
            case .abs: run(expInput, expT, { SIMDMath.abs($0) }, sleef_bench_abs, sleef_bench_buf_abs)
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, sleef_bench_cbrt, sleef_bench_buf_cbrt)

            case .sign:
                run(
                    expInput, expT, baseline: .neon, { SIMDMath.sign($0) }, sleef_bench_sign,
                    sleef_bench_buf_sign)

            case .fract:
                run(
                    expInput, expT, baseline: .neon, { SIMDMath.fract($0) }, sleef_bench_fract,
                    sleef_bench_buf_fract)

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
                    gammaInput, gammaT, { SIMDMath.tgamma($0) }, sleef_bench_tgamma,
                    sleef_bench_buf_tgamma)

            case .lgamma:
                run(
                    gammaInput, gammaT, { SIMDMath.lgamma($0) }, sleef_bench_lgamma,
                    sleef_bench_buf_lgamma)
            }
        }

        @inline(__always)
        private static func runSLEEFUnary4(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>], baseline: SIMDBaselineKind = .sleef,
                _ s: (SIMD4<Double>) -> SIMD4<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxUnary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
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
            case .abs: run(expInput, expT, { SIMDMath.abs($0) }, sleef_bench_abs, sleef_bench_buf_abs)
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, sleef_bench_cbrt, sleef_bench_buf_cbrt)

            case .sign:
                run(
                    expInput, expT, baseline: .neon, { SIMDMath.sign($0) }, sleef_bench_sign,
                    sleef_bench_buf_sign)

            case .fract:
                run(
                    expInput, expT, baseline: .neon, { SIMDMath.fract($0) }, sleef_bench_fract,
                    sleef_bench_buf_fract)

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
                    gammaInput, gammaT, { SIMDMath.tgamma($0) }, sleef_bench_tgamma,
                    sleef_bench_buf_tgamma)

            case .lgamma:
                run(
                    gammaInput, gammaT, { SIMDMath.lgamma($0) }, sleef_bench_lgamma,
                    sleef_bench_buf_lgamma)
            }
        }

        @inline(__always)
        private static func runSLEEFUnary8(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>], baseline: SIMDBaselineKind = .sleef,
                _ s: (SIMD8<Double>) -> SIMD8<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxUnary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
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
            case .abs: run(expInput, expT, { SIMDMath.abs($0) }, sleef_bench_abs, sleef_bench_buf_abs)
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, sleef_bench_cbrt, sleef_bench_buf_cbrt)

            case .sign:
                run(
                    expInput, expT, baseline: .neon, { SIMDMath.sign($0) }, sleef_bench_sign,
                    sleef_bench_buf_sign
                )

            case .fract:
                run(
                    expInput, expT, baseline: .neon, { SIMDMath.fract($0) }, sleef_bench_fract,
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
                    gammaInput, gammaT, { SIMDMath.tgamma($0) }, sleef_bench_tgamma,
                    sleef_bench_buf_tgamma)

            case .lgamma:
                run(
                    gammaInput, gammaT, { SIMDMath.lgamma($0) }, sleef_bench_lgamma,
                    sleef_bench_buf_lgamma)
            }
        }

        public static func runBinaryBenchmark(
            _ op: SIMDBinaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthBinaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentBinaryBenchmark(
            _ op: SIMDBinaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthBinaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthBinaryBenchmark(
            _ op: SIMDBinaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFBinary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFBinary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFBinary8(op, mode: mode, isQuick: isQuick)
            }
        }

        private static func runSLEEFBinary2(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                baseline: SIMDBaselineKind = .sleef,
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxBinary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    baseline: baseline, aInit: a, bInit: b, aTable: aT, bTable: bT,
                    swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .pow:
                run(
                    a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, sleef_bench_pow, sleef_bench_buf_pow
                )

            case .atan2:
                run(
                    a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, sleef_bench_atan2, sleef_bench_buf_atan2
                )

            case .hypot: run({ SIMDMath.hypot($0, $1) }, sleef_bench_hypot, sleef_bench_buf_hypot)
            case .min: run({ SIMDMath.min($0, $1) }, sleef_bench_min, sleef_bench_buf_min)
            case .max: run({ SIMDMath.max($0, $1) }, sleef_bench_max, sleef_bench_buf_max)

            case .minimum:
                run(baseline: .neon, { SIMDMath.minimum($0, $1) }, sleef_bench_minimum, sleef_bench_buf_minimum)

            case .maximum:
                run(baseline: .neon, { SIMDMath.maximum($0, $1) }, sleef_bench_maximum, sleef_bench_buf_maximum)

            case .step: run(baseline: .neon, { SIMDMath.step($0, edge: $1) }, sleef_bench_step, sleef_bench_buf_step)
            }
        }

        private static func runSLEEFBinary4(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                baseline: SIMDBaselineKind = .sleef,
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxBinary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    baseline: baseline, aInit: a, bInit: b, aTable: aT, bTable: bT,
                    swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .pow:
                run(
                    a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, sleef_bench_pow, sleef_bench_buf_pow
                )

            case .atan2:
                run(
                    a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, sleef_bench_atan2, sleef_bench_buf_atan2
                )

            case .hypot: run({ SIMDMath.hypot($0, $1) }, sleef_bench_hypot, sleef_bench_buf_hypot)
            case .min: run({ SIMDMath.min($0, $1) }, sleef_bench_min, sleef_bench_buf_min)
            case .max: run({ SIMDMath.max($0, $1) }, sleef_bench_max, sleef_bench_buf_max)

            case .minimum:
                run(baseline: .neon, { SIMDMath.minimum($0, $1) }, sleef_bench_minimum, sleef_bench_buf_minimum)

            case .maximum:
                run(baseline: .neon, { SIMDMath.maximum($0, $1) }, sleef_bench_maximum, sleef_bench_buf_maximum)

            case .step: run(baseline: .neon, { SIMDMath.step($0, edge: $1) }, sleef_bench_step, sleef_bench_buf_step)
            }
        }

        private static func runSLEEFBinary8(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                baseline: SIMDBaselineKind = .sleef,
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
                _ c: (Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxBinary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    baseline: baseline, aInit: a, bInit: b, aTable: aT, bTable: bT,
                    swift: s, cLoop: c, cBufLoop: cb
                )
            }
            return switch op {
            case .pow:
                run(
                    a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, sleef_bench_pow, sleef_bench_buf_pow
                )

            case .atan2:
                run(
                    a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, sleef_bench_atan2, sleef_bench_buf_atan2
                )

            case .hypot: run({ SIMDMath.hypot($0, $1) }, sleef_bench_hypot, sleef_bench_buf_hypot)
            case .min: run({ SIMDMath.min($0, $1) }, sleef_bench_min, sleef_bench_buf_min)
            case .max: run({ SIMDMath.max($0, $1) }, sleef_bench_max, sleef_bench_buf_max)

            case .minimum:
                run(baseline: .neon, { SIMDMath.minimum($0, $1) }, sleef_bench_minimum, sleef_bench_buf_minimum)

            case .maximum:
                run(baseline: .neon, { SIMDMath.maximum($0, $1) }, sleef_bench_maximum, sleef_bench_buf_maximum)

            case .step: run(baseline: .neon, { SIMDMath.step($0, edge: $1) }, sleef_bench_step, sleef_bench_buf_step)
            }
        }

        public static func runDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthDualUnaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthDualUnaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFDual2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFDual4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFDual8(op, mode: mode, isQuick: isQuick)
            }
        }

        private static func runSLEEFDual2(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos, cBufLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi, cBufLoop: sleef_bench_buf_sincospi
                )
            }
        }

        private static func runSLEEFDual4(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos, cBufLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi, cBufLoop: sleef_bench_buf_sincospi
                )
            }
        }

        private static func runSLEEFDual8(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincos, cBufLoop: sleef_bench_buf_sincos
                )

            case .sincospi:
                runLinuxUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    cLoop: sleef_bench_sincospi, cBufLoop: sleef_bench_buf_sincospi
                )
            }
        }

        public static func runTernaryBenchmark(
            _ op: SIMDTernaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthTernaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
        }

        public static func runDivergentTernaryBenchmark(
            _ op: SIMDTernaryOperation, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            runWidthTernaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
        }

        public static func runWidthTernaryBenchmark(
            _ op: SIMDTernaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch width {
            case .lanes2: return runSLEEFTernary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runSLEEFTernary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runSLEEFTernary8(op, mode: mode, isQuick: isQuick)
            }
        }

        private static func runSLEEFTernary2(
            _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            @inline(__always)
            func run(
                b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
                bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
                _ s: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
                _ cl: (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxTernary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, cLoop: cl, cBufLoop: cb
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, sleef_bench_clamp, sleef_bench_buf_clamp)

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    sleef_bench_clampPropagating, sleef_bench_buf_clampPropagating
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, sleef_bench_mix, sleef_bench_buf_mix
                )

            case .smoothstep:
                run(
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    sleef_bench_smoothstep, sleef_bench_buf_smoothstep
                )
            }
        }

        private static func runSLEEFTernary4(
            _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            @inline(__always)
            func run(
                b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
                bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
                _ s: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
                _ cl: (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxTernary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, cLoop: cl, cBufLoop: cb
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, sleef_bench_clamp, sleef_bench_buf_clamp)

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    sleef_bench_clampPropagating, sleef_bench_buf_clampPropagating
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, sleef_bench_mix, sleef_bench_buf_mix
                )

            case .smoothstep:
                run(
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    sleef_bench_smoothstep, sleef_bench_buf_smoothstep
                )
            }
        }

        private static func runSLEEFTernary8(
            _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let expT = SIMDBenchDivergentTables.expTable
            let loT = SIMDBenchDivergentTables.ternaryLoTable
            let hiT = SIMDBenchDivergentTables.ternaryHiTable
            let tT = SIMDBenchDivergentTables.ternaryTTable
            @inline(__always)
            func run(
                b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
                bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
                _ s: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
                _ cl: (
                    Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
                _ cb: (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void
            ) -> SIMDBenchmarkOutcome {
                runLinuxTernary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, cLoop: cl, cBufLoop: cb
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, sleef_bench_clamp, sleef_bench_buf_clamp)

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    sleef_bench_clampPropagating, sleef_bench_buf_clampPropagating
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, sleef_bench_mix, sleef_bench_buf_mix
                )

            case .smoothstep:
                run(
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    sleef_bench_smoothstep, sleef_bench_buf_smoothstep
                )
            }
        }
    }
#endif
