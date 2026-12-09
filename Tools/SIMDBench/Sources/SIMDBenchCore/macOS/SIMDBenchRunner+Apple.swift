#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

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
            case .lanes2: return runAppleUnary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleUnary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleUnary8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleUnary2(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>],
                _ s: (SIMD2<Double>) -> SIMD2<Double>, _ a: (SIMD2<Double>) -> SIMD2<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthUnary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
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
            case .abs: run(expInput, expT, { SIMDMath.abs($0) }, { simd.abs($0) })
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, { simd.cbrt($0) })
            case .sign: run(expInput, expT, { SIMDMath.sign($0) }, { simd.sign($0) })
            case .fract: run(expInput, expT, { SIMDMath.fract($0) }, { simd.fract($0) })
            case .sinh: run(expInput, expT, { SIMDMath.sinh($0) }, { simd.sinh($0) })
            case .cosh: run(expInput, expT, { SIMDMath.cosh($0) }, { simd.cosh($0) })
            case .tanh: run(expInput, expT, { SIMDMath.tanh($0) }, { simd.tanh($0) })
            case .asinh: run(expInput, expT, { SIMDMath.asinh($0) }, { simd.asinh($0) })
            case .acosh: run(acoshInput, acoshT, { SIMDMath.acosh($0) }, { simd.acosh($0) })
            case .atanh: run(unitSigned, unitT, { SIMDMath.atanh($0) }, { simd.atanh($0) })
            case .erf: run(erfInput, erfT, { SIMDMath.erf($0) }, { simd.erf($0) })
            case .erfc: run(erfInput, erfT, { SIMDMath.erfc($0) }, { simd.erfc($0) })
            case .tgamma: run(gammaInput, gammaT, { SIMDMath.tgamma($0) }, { simd.tgamma($0) })
            case .lgamma: run(gammaInput, gammaT, { SIMDMath.lgamma($0) }, { simd.lgamma($0) })
            }
        }

        @inline(__always)
        private static func runAppleUnary4(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>],
                _ s: (SIMD4<Double>) -> SIMD4<Double>, _ a: (SIMD4<Double>) -> SIMD4<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthUnary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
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
            case .abs: run(expInput, expT, { SIMDMath.abs($0) }, { simd.abs($0) })
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, { simd.cbrt($0) })
            case .sign: run(expInput, expT, { SIMDMath.sign($0) }, { simd.sign($0) })
            case .fract: run(expInput, expT, { SIMDMath.fract($0) }, { simd.fract($0) })
            case .sinh: run(expInput, expT, { SIMDMath.sinh($0) }, { simd.sinh($0) })
            case .cosh: run(expInput, expT, { SIMDMath.cosh($0) }, { simd.cosh($0) })
            case .tanh: run(expInput, expT, { SIMDMath.tanh($0) }, { simd.tanh($0) })
            case .asinh: run(expInput, expT, { SIMDMath.asinh($0) }, { simd.asinh($0) })
            case .acosh: run(acoshInput, acoshT, { SIMDMath.acosh($0) }, { simd.acosh($0) })
            case .atanh: run(unitSigned, unitT, { SIMDMath.atanh($0) }, { simd.atanh($0) })
            case .erf: run(erfInput, erfT, { SIMDMath.erf($0) }, { simd.erf($0) })
            case .erfc: run(erfInput, erfT, { SIMDMath.erfc($0) }, { simd.erfc($0) })
            case .tgamma: run(gammaInput, gammaT, { SIMDMath.tgamma($0) }, { simd.tgamma($0) })
            case .lgamma: run(gammaInput, gammaT, { SIMDMath.lgamma($0) }, { simd.lgamma($0) })
            }
        }

        @inline(__always)
        private static func runAppleUnary8(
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
                _ v: SIMD8<Double>, _ t: [SIMD8<Double>],
                _ s: (SIMD8<Double>) -> SIMD8<Double>, _ a: (SIMD8<Double>) -> SIMD8<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthUnary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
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
            case .abs: run(expInput, expT, { SIMDMath.abs($0) }, { appleAbs8($0) })
            case .cbrt: run(expInput, expT, { SIMDMath.cbrt($0) }, { simd.cbrt($0) })
            case .sign: run(expInput, expT, { SIMDMath.sign($0) }, { appleSign8($0) })
            case .fract: run(expInput, expT, { SIMDMath.fract($0) }, { appleFract8($0) })
            case .sinh: run(expInput, expT, { SIMDMath.sinh($0) }, { simd.sinh($0) })
            case .cosh: run(expInput, expT, { SIMDMath.cosh($0) }, { simd.cosh($0) })
            case .tanh: run(expInput, expT, { SIMDMath.tanh($0) }, { simd.tanh($0) })
            case .asinh: run(expInput, expT, { SIMDMath.asinh($0) }, { simd.asinh($0) })
            case .acosh: run(acoshInput, acoshT, { SIMDMath.acosh($0) }, { simd.acosh($0) })
            case .atanh: run(unitSigned, unitT, { SIMDMath.atanh($0) }, { simd.atanh($0) })
            case .erf: run(erfInput, erfT, { SIMDMath.erf($0) }, { simd.erf($0) })
            case .erfc: run(erfInput, erfT, { SIMDMath.erfc($0) }, { simd.erfc($0) })
            case .tgamma: run(gammaInput, gammaT, { SIMDMath.tgamma($0) }, { simd.tgamma($0) })
            case .lgamma: run(gammaInput, gammaT, { SIMDMath.lgamma($0) }, { simd.lgamma($0) })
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
            case .lanes2: return runAppleBinary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleBinary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleBinary8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleBinary8(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>,
                _ r: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthBinary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    aInit: a, bInit: b, aTable: aT, bTable: bT, swift: s, apple: r
                )
            }
            return switch op {
            case .pow:
                run(
                    a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, { simd.pow($0, $1) }
                )

            case .atan2:
                run(
                    a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, { simd.atan2($0, $1) }
                )

            case .hypot: run({ SIMDMath.hypot($0, $1) }, { simd.hypot($0, $1) })

            case .min:
                run(
                    { SIMDMath.min($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
                    }
                )

            case .max:
                run(
                    { SIMDMath.max($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
                    }
                )

            case .minimum:
                run(
                    { SIMDMath.minimum($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
                    }
                )

            case .maximum:
                run(
                    { SIMDMath.maximum($0, $1) },
                    { a, b in SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
                    }
                )

            case .step:
                run(
                    { SIMDMath.step($0, edge: $1) },
                    { x, edge in
                        SIMD8(
                            lowHalf: simd.step(x.lowHalf, edge: edge.lowHalf),
                            highHalf: simd.step(x.highHalf, edge: edge.highHalf)
                        )
                    }
                )
            }
        }

        @inline(never)
        private static func runAppleBinary2(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
                _ r: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
            ) -> SIMDBenchmarkOutcome {
                let spec = WidthBenchSpec(n, mode: mode, isQuick: isQuick)
                if mode == .divergent {
                    return runWidthBinaryDivergent(spec, aTable: aT, bTable: bT, swift: s, apple: r)
                }
                return runWidthBinaryCoherent(spec, aInit: a, bInit: b, swift: s, apple: r)
            }
            return switch op {
            case .pow:
                run(
                    a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, { simd.pow($0, $1) }
                )

            case .atan2:
                benchAtan2(n, mode: mode, isQuick: isQuick)

            case .hypot: run({ SIMDMath.hypot($0, $1) }, { simd.hypot($0, $1) })
            case .min: run({ SIMDMath.min($0, $1) }, { simd.min($0, $1) })
            case .max: run({ SIMDMath.max($0, $1) }, { simd.max($0, $1) })
            case .minimum: run({ SIMDMath.minimum($0, $1) }, { simd.min($0, $1) })
            case .maximum: run({ SIMDMath.maximum($0, $1) }, { simd.max($0, $1) })
            case .step: run({ SIMDMath.step($0, edge: $1) }, { simd.step($0, edge: $1) })
            }
        }

        @inline(never)
        private static func benchAtan2(
            _ label: String, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(label, mode: mode, isQuick: isQuick)
            if mode == .divergent {
                return runWidthBinaryDivergent(
                    spec, aTable: SIMDBenchDivergentTables.trigTable, bTable: SIMDBenchDivergentTables.binaryBTable,
                    swift: { (a: SIMD2<Double>, b: SIMD2<Double>) in SIMDMath.atan2(a, b) },
                    apple: { (a: SIMD2<Double>, b: SIMD2<Double>) in simd.atan2(a, b) }
                )
            }
            return runWidthBinaryCoherent(
                spec, aInit: trigInput, bInit: minMaxB,
                swift: { (a: SIMD2<Double>, b: SIMD2<Double>) in SIMDMath.atan2(a, b) },
                apple: { (a: SIMD2<Double>, b: SIMD2<Double>) in simd.atan2(a, b) }
            )
        }

        @inline(never)
        private static func runAppleBinary4(
            _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let n = op.rawValue
            let expT = SIMDBenchDivergentTables.expTable
            let bT = SIMDBenchDivergentTables.binaryBTable
            @inline(__always)
            func run(
                a: SIMD8<Double> = expInput, b: SIMD8<Double> = minMaxB,
                aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
                _ s: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
                _ r: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
            ) -> SIMDBenchmarkOutcome {
                let spec = WidthBenchSpec(n, mode: mode, isQuick: isQuick)
                if mode == .divergent {
                    return runWidthBinaryDivergent(spec, aTable: aT, bTable: bT, swift: s, apple: r)
                }
                return runWidthBinaryCoherent(spec, aInit: a, bInit: b, swift: s, apple: r)
            }
            return switch op {
            case .pow:
                run(
                    a: powBase, b: powExp,
                    aT: SIMDBenchDivergentTables.powBaseTable, bT: SIMDBenchDivergentTables.powExpTable,
                    { SIMDMath.pow($0, $1) }, { simd.pow($0, $1) }
                )

            case .atan2:
                run(
                    a: trigInput, aT: SIMDBenchDivergentTables.trigTable,
                    { SIMDMath.atan2($0, $1) }, { simd.atan2($0, $1) }
                )

            case .hypot: run({ SIMDMath.hypot($0, $1) }, { simd.hypot($0, $1) })
            case .min: run({ SIMDMath.min($0, $1) }, { simd.min($0, $1) })
            case .max: run({ SIMDMath.max($0, $1) }, { simd.max($0, $1) })
            case .minimum: run({ SIMDMath.minimum($0, $1) }, { simd.min($0, $1) })
            case .maximum: run({ SIMDMath.maximum($0, $1) }, { simd.max($0, $1) })
            case .step: run({ SIMDMath.step($0, edge: $1) }, { simd.step($0, edge: $1) })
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
            case .lanes2: return runAppleDual2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleDual4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleDual8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleDual2(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { (x: SIMD2<Double>) in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    }
                )

            case .sincospi:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD2<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { (x: SIMD2<Double>) in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    }
                )
            }
        }

        @inline(__always)
        private static func runAppleDual4(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { (x: SIMD4<Double>) in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    }
                )

            case .sincospi:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD4<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { (x: SIMD4<Double>) in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    }
                )
            }
        }

        private static func runAppleDual8(
            _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool
        ) -> SIMDBenchmarkOutcome {
            let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick, maxInitAbsTol: 1.0e-13)
            let trigT = SIMDBenchDivergentTables.trigTable
            return switch op {
            case .sincos:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { (x: SIMD8<Double>) in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    }
                )

            case .sincospi:
                runWidthUnary(
                    spec, initV: trigInput, table: trigT,
                    swift: { (x: SIMD8<Double>) in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { (x: SIMD8<Double>) in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    }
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
            case .lanes2: return runAppleTernary2(op, mode: mode, isQuick: isQuick)
            case .lanes4: return runAppleTernary4(op, mode: mode, isQuick: isQuick)
            case .lanes8: return runAppleTernary8(op, mode: mode, isQuick: isQuick)
            }
        }

        @inline(__always)
        private static func runAppleTernary2(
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
                _ r: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthTernary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, apple: r
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .clampPropagating:
                run({ SIMDMath.clampPropagating($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, { simd.mix($0, $1, t: $2) }
                )

            case .smoothstep:
                run(
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    { simd.smoothstep($0, edge0: $1, edge1: $2) }
                )
            }
        }

        @inline(__always)
        private static func runAppleTernary4(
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
                _ r: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthTernary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, apple: r
                )
            }
            return switch op {
            case .clamp: run({ SIMDMath.clamp($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .clampPropagating:
                run({ SIMDMath.clampPropagating($0, min: $1, max: $2) }, { simd.clamp($0, min: $1, max: $2) })

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) }, { simd.mix($0, $1, t: $2) }
                )

            case .smoothstep:
                run(
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    { simd.smoothstep($0, edge0: $1, edge1: $2) }
                )
            }
        }

        @inline(__always)
        private static func runAppleTernary8(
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
                _ r: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
            ) -> SIMDBenchmarkOutcome {
                runWidthTernary(
                    WidthBenchSpec(n, mode: mode, isQuick: isQuick),
                    inputs: (expInput, b, c), tables: (expT, bT, cT), swift: s, apple: r
                )
            }
            return switch op {
            case .clamp:
                run(
                    { SIMDMath.clamp($0, min: $1, max: $2) },
                    { x, l, h in
                        SIMD8(
                            lowHalf: simd.clamp(x.lowHalf, min: l.lowHalf, max: h.lowHalf),
                            highHalf: simd.clamp(x.highHalf, min: l.highHalf, max: h.highHalf)
                        )
                    }
                )

            case .clampPropagating:
                run(
                    { SIMDMath.clampPropagating($0, min: $1, max: $2) },
                    { x, l, h in
                        SIMD8(
                            lowHalf: simd.clamp(x.lowHalf, min: l.lowHalf, max: h.lowHalf),
                            highHalf: simd.clamp(x.highHalf, min: l.highHalf, max: h.highHalf)
                        )
                    }
                )

            case .mix:
                run(
                    b: minMaxB, c: unitTurns, bT: SIMDBenchDivergentTables.binaryBTable, cT: tT,
                    { SIMDMath.mix($0, $1, t: $2) },
                    { a, b, t in
                        SIMD8(
                            lowHalf: simd.mix(a.lowHalf, b.lowHalf, t: t.lowHalf),
                            highHalf: simd.mix(a.highHalf, b.highHalf, t: t.highHalf)
                        )
                    }
                )

            case .smoothstep:
                run(
                    { SIMDMath.smoothstep($0, edge0: $1, edge1: $2) },
                    { x, e0, e1 in
                        SIMD8(
                            lowHalf: simd.smoothstep(x.lowHalf, edge0: e0.lowHalf, edge1: e1.lowHalf),
                            highHalf: simd.smoothstep(x.highHalf, edge0: e0.highHalf, edge1: e1.highHalf)
                        )
                    }
                )
            }
        }
    }
#endif
