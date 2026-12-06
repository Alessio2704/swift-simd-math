#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

    extension SIMDBenchRunner {
        @inline(__always)
        private static func benchAppleBuf(
            _ label: String,
            iters: Int = 500_000,
            isQuick: Bool,
            _ table: [SIMD8<Double>],
            _ swift: (SIMD8<Double>) -> SIMD8<Double>,
            _ apple: (SIMD8<Double>) -> SIMD8<Double>
        ) -> SIMDBenchmarkOutcome {
            runBufferComparison(
                label: label, iters: iters, isQuick: isQuick, table: table, swift: swift, apple: apple
            )
        }

        public static func runDivergentUnaryBenchmark(
            _ op: SIMDUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch SIMDUnaryBenchPartition(op) {
            case .core(let coreOp):
                return runDivergentUnaryCore(coreOp, isQuick: isQuick)

            case .extended(let extOp):
                return runDivergentUnaryExtended(extOp, isQuick: isQuick)
            }
        }

        private static func runDivergentUnaryCore(
            _ op: SIMDUnaryCoreOp,
            isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let logT = SIMDBenchDivergentTables.logTable
            let unitT = SIMDBenchDivergentTables.unitSignedTable
            let trigT = SIMDBenchDivergentTables.trigTable
            switch op {
            case .exp: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.exp($0) }, { simd.exp($0) })
            case .exp2: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.exp2($0) }, { simd.exp2($0) })
            case .exp10: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.exp10($0) }, { simd.exp10($0) })
            case .expm1: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.expm1($0) }, { simd.expm1($0) })
            case .log: return benchAppleBuf(n, isQuick: isQuick, logT, { SIMDMath.log($0) }, { simd.log($0) })
            case .log2: return benchAppleBuf(n, isQuick: isQuick, logT, { SIMDMath.log2($0) }, { simd.log2($0) })
            case .log10: return benchAppleBuf(n, isQuick: isQuick, logT, { SIMDMath.log10($0) }, { simd.log10($0) })
            case .log1p: return benchAppleBuf(n, isQuick: isQuick, unitT, { SIMDMath.log1p($0) }, { simd.log1p($0) })
            case .sin: return benchAppleBuf(n, isQuick: isQuick, trigT, { SIMDMath.sin($0) }, { simd.sin($0) })
            case .cos: return benchAppleBuf(n, isQuick: isQuick, trigT, { SIMDMath.cos($0) }, { simd.cos($0) })
            case .tan: return benchAppleBuf(n, isQuick: isQuick, trigT, { SIMDMath.tan($0) }, { simd.tan($0) })
            case .asin: return benchAppleBuf(n, isQuick: isQuick, unitT, { SIMDMath.asin($0) }, { simd.asin($0) })
            case .acos: return benchAppleBuf(n, isQuick: isQuick, unitT, { SIMDMath.acos($0) }, { simd.acos($0) })
            case .atan: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.atan($0) }, { simd.atan($0) })
            case .sinpi: return benchAppleBuf(n, isQuick: isQuick, trigT, { SIMDMath.sinpi($0) }, { simd.sinpi($0) })
            case .cospi: return benchAppleBuf(n, isQuick: isQuick, trigT, { SIMDMath.cospi($0) }, { simd.cospi($0) })
            case .tanpi: return benchAppleBuf(n, isQuick: isQuick, trigT, { SIMDMath.tanpi($0) }, { simd.tanpi($0) })
            }
        }

        private static func runDivergentUnaryExtended(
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
                return benchAppleBuf(
                    n, iters: 5_000_000, isQuick: isQuick, expT, { x in SIMDMath.abs(x) },
                    { x in
                        SIMD8(lowHalf: simd.abs(x.lowHalf), highHalf: simd.abs(x.highHalf))
                    })

            case .cbrt: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.cbrt($0) }, { simd.cbrt($0) })

            case .sign:
                return benchAppleBuf(
                    n, iters: 5_000_000, isQuick: isQuick, expT, { x in SIMDMath.sign(x) },
                    { x in
                        SIMD8(lowHalf: simd.sign(x.lowHalf), highHalf: simd.sign(x.highHalf))
                    })

            case .fract:
                return benchAppleBuf(
                    n, iters: 5_000_000, isQuick: isQuick, expT, { x in SIMDMath.fract(x) },
                    { x in
                        SIMD8(lowHalf: simd.fract(x.lowHalf), highHalf: simd.fract(x.highHalf))
                    })

            case .sinh: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.sinh($0) }, { simd.sinh($0) })
            case .cosh: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.cosh($0) }, { simd.cosh($0) })
            case .tanh: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.tanh($0) }, { simd.tanh($0) })
            case .asinh: return benchAppleBuf(n, isQuick: isQuick, expT, { SIMDMath.asinh($0) }, { simd.asinh($0) })
            case .acosh: return benchAppleBuf(n, isQuick: isQuick, acoshT, { SIMDMath.acosh($0) }, { simd.acosh($0) })
            case .atanh: return benchAppleBuf(n, isQuick: isQuick, unitT, { SIMDMath.atanh($0) }, { simd.atanh($0) })
            case .erf: return benchAppleBuf(n, isQuick: isQuick, erfT, { SIMDMath.erf($0) }, { simd.erf($0) })
            case .erfc: return benchAppleBuf(n, isQuick: isQuick, erfT, { SIMDMath.erfc($0) }, { simd.erfc($0) })

            case .tgamma:
                return benchAppleBuf(
                    n, iters: 250_000, isQuick: isQuick, gammaT, { SIMDMath.tgamma($0) }, { simd.tgamma($0) })

            case .lgamma:
                return benchAppleBuf(
                    n, iters: 250_000, isQuick: isQuick, gammaT, { SIMDMath.lgamma($0) }, { simd.lgamma($0) })
            }
        }
    }
#endif
