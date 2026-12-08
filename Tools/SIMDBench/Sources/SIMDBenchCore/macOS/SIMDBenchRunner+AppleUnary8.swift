#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    import SwiftSIMDMathTestSupport
    import simd

    extension SIMDBenchRunner {
        @inline(__always)
        static func runAppleUnary8(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>], iters: Int = 500_000,
                _ s: (SIMD8<Double>) -> SIMD8<Double>, _ a: (SIMD8<Double>) -> SIMD8<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthUnary(
                    WidthBenchSpec(n, mode: mode, iters: iters, isQuick: isQuick),
                    initV: v, table: t, swift: s, apple: a
                )
            }
            return switch op {
            case .exp: run(expInput, expT, { SIMDMath.exp($0) }, { simd.exp($0) })
            case .exp2: run(expInput, expT, { SIMDMath.exp2($0) }, { simd.exp2($0) })
            case .exp10: run(expInput, expT, { SIMDMath.exp10($0) }, { simd.exp10($0) })
            case .expm1: run(expInput, expT, { SIMDMath.expm1($0) }, { simd.expm1($0) })
            case .log: run(logInput, logT, { SIMDMath.log($0) }, { simd.log($0) })
            case .log2: run(logInput, logT, { SIMDMath.log2($0) }, { simd.log2($0) })
            case .log10: run(logInput, logT, { SIMDMath.log10($0) }, { simd.log10($0) })
            case .log1p: run(unitSigned, unitT, { SIMDMath.log1p($0) }, { simd.log1p($0) })
            case .sin: run(trigInput, trigT, { SIMDMath.sin($0) }, { simd.sin($0) })
            case .cos: run(trigInput, trigT, { SIMDMath.cos($0) }, { simd.cos($0) })
            case .tan: run(trigInput, trigT, { SIMDMath.tan($0) }, { simd.tan($0) })
            case .asin: run(unitSigned, unitT, { SIMDMath.asin($0) }, { simd.asin($0) })
            case .acos: run(unitSigned, unitT, { SIMDMath.acos($0) }, { simd.acos($0) })
            case .atan: run(expInput, expT, { SIMDMath.atan($0) }, { simd.atan($0) })
            case .sinpi: run(trigInput, trigT, { SIMDMath.sinpi($0) }, { simd.sinpi($0) })
            case .cospi: run(trigInput, trigT, { SIMDMath.cospi($0) }, { simd.cospi($0) })
            case .tanpi: run(trigInput, trigT, { SIMDMath.tanpi($0) }, { simd.tanpi($0) })
            case .abs: run(expInput, expT, iters: 5_000_000, { SIMDMath.abs($0) }, { appleAbs8($0) })
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, { simd.cbrt($0) })
            case .sign: run(expInput, expT, iters: 5_000_000, { SIMDMath.sign($0) }, { appleSign8($0) })
            case .fract: run(expInput, expT, iters: 5_000_000, { SIMDMath.fract($0) }, { appleFract8($0) })
            case .sinh: run(expInput, expT, { SIMDMath.sinh($0) }, { simd.sinh($0) })
            case .cosh: run(expInput, expT, { SIMDMath.cosh($0) }, { simd.cosh($0) })
            case .tanh: run(expInput, expT, { SIMDMath.tanh($0) }, { simd.tanh($0) })
            case .asinh: run(expInput, expT, { SIMDMath.asinh($0) }, { simd.asinh($0) })
            case .acosh: run(acoshInput, acoshT, { SIMDMath.acosh($0) }, { simd.acosh($0) })
            case .atanh: run(unitSigned, unitT, { SIMDMath.atanh($0) }, { simd.atanh($0) })
            case .erf: run(erfInput, erfT, { SIMDMath.erf($0) }, { simd.erf($0) })
            case .erfc: run(erfInput, erfT, { SIMDMath.erfc($0) }, { simd.erfc($0) })
            case .tgamma: run(gammaInput, gammaT, iters: 250_000, { SIMDMath.tgamma($0) }, { simd.tgamma($0) })
            case .lgamma: run(gammaInput, gammaT, iters: 250_000, { SIMDMath.lgamma($0) }, { simd.lgamma($0) })
            }
        }

        @inline(__always)
        private static func appleAbs8(_ v: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.abs(v.lowHalf), highHalf: simd.abs(v.highHalf))
        }

        @inline(__always)
        private static func appleSign8(_ v: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.sign(v.lowHalf), highHalf: simd.sign(v.highHalf))
        }

        @inline(__always)
        private static func appleFract8(_ v: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.fract(v.lowHalf), highHalf: simd.fract(v.highHalf))
        }
    }
#endif
