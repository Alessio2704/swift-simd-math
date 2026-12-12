public import SwiftSIMDMathTestSupport

extension SIMDBenchRunner {
    // MARK: - Unary Benchmarks

    public static func runUnaryBenchmark(
        _ op: SIMDUnaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthUnaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
    }

    public static func runDivergentUnaryBenchmark(
        _ op: SIMDUnaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthUnaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
    }

    public static func runWidthUnaryBenchmark(
        _ op: SIMDUnaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchUnary(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchUnary(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchUnary(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchUnary<V: SIMDBenchDoubleVector>(
        _ op: SIMDUnaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let expT = SIMDBenchInputTables.expTable
        let logT = SIMDBenchInputTables.logTable
        let unitT = SIMDBenchInputTables.unitSignedTable
        let trigT = SIMDBenchInputTables.trigTable
        let acoshT = SIMDBenchInputTables.acoshTable
        let erfT = SIMDBenchInputTables.erfTable
        let gammaT = SIMDBenchInputTables.gammaTable
        func run<S: SIMDBenchUnaryKernel>(
            _ v: SIMD8<Double>, _ t: [SIMD8<Double>], _ s: S.Type
        ) -> SIMDBenchmarkOutcome {
            Self.runUnaryOp(op, spec: spec, initV: v, table: t, as: V.self, swift: s)
        }
        return switch op {
        case .exp: run(SIMDBenchInputTables.expInput, expT, SwiftBenchExp.self)
        case .exp2: run(SIMDBenchInputTables.expInput, expT, SwiftBenchExp2.self)
        case .exp10: run(SIMDBenchInputTables.expInput, expT, SwiftBenchExp10.self)
        case .expm1: run(SIMDBenchInputTables.expInput, expT, SwiftBenchExpm1.self)
        case .log: run(SIMDBenchInputTables.logInput, logT, SwiftBenchLog.self)
        case .log2: run(SIMDBenchInputTables.logInput, logT, SwiftBenchLog2.self)
        case .log10: run(SIMDBenchInputTables.logInput, logT, SwiftBenchLog10.self)
        case .log1p: run(SIMDBenchInputTables.unitSigned, unitT, SwiftBenchLog1p.self)
        case .sin: run(SIMDBenchInputTables.trigInput, trigT, SwiftBenchSin.self)
        case .cos: run(SIMDBenchInputTables.trigInput, trigT, SwiftBenchCos.self)
        case .tan: run(SIMDBenchInputTables.trigInput, trigT, SwiftBenchTan.self)
        case .asin: run(SIMDBenchInputTables.unitSigned, unitT, SwiftBenchAsin.self)
        case .acos: run(SIMDBenchInputTables.unitSigned, unitT, SwiftBenchAcos.self)
        case .atan: run(SIMDBenchInputTables.expInput, expT, SwiftBenchAtan.self)
        case .sinpi: run(SIMDBenchInputTables.trigInput, trigT, SwiftBenchSinpi.self)
        case .cospi: run(SIMDBenchInputTables.trigInput, trigT, SwiftBenchCospi.self)
        case .tanpi: run(SIMDBenchInputTables.trigInput, trigT, SwiftBenchTanpi.self)
        case .abs: run(SIMDBenchInputTables.expInput, expT, SwiftBenchAbs.self)
        case .cbrt: run(SIMDBenchInputTables.expInput, expT, SwiftBenchCbrt.self)
        case .sign: run(SIMDBenchInputTables.expInput, expT, SwiftBenchSign.self)
        case .fract: run(SIMDBenchInputTables.expInput, expT, SwiftBenchFract.self)
        case .sinh: run(SIMDBenchInputTables.expInput, expT, SwiftBenchSinh.self)
        case .cosh: run(SIMDBenchInputTables.expInput, expT, SwiftBenchCosh.self)
        case .tanh: run(SIMDBenchInputTables.expInput, expT, SwiftBenchTanh.self)
        case .asinh: run(SIMDBenchInputTables.expInput, expT, SwiftBenchAsinh.self)
        case .acosh: run(SIMDBenchInputTables.acoshInput, acoshT, SwiftBenchAcosh.self)
        case .atanh: run(SIMDBenchInputTables.unitSigned, unitT, SwiftBenchAtanh.self)
        case .erf: run(SIMDBenchInputTables.erfInput, erfT, SwiftBenchErf.self)
        case .erfc: run(SIMDBenchInputTables.erfInput, erfT, SwiftBenchErfc.self)
        case .tgamma: run(SIMDBenchInputTables.gammaInput, gammaT, SwiftBenchTgamma.self)
        case .lgamma: run(SIMDBenchInputTables.gammaInput, gammaT, SwiftBenchLgamma.self)
        }
    }

    @inline(never)
    private static func runUnaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchUnaryKernel>(
        _ op: SIMDUnaryOperation,
        spec: WidthBenchSpec,
        initV: SIMD8<Double>,
        table: [SIMD8<Double>],
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcTable = spec.mode == .divergent ? table : SIMDBenchInputTables.coherentTable(from: initV)
        let buf = V.tableFrom8(srcTable)
        let ref = Self.makeUnaryRefPlan(op, table: buf)
        return Self.runTrials(spec, swiftInit: V.applyUnary(S.self, buf[0]), ref: ref) { iters in
            Self.measureUnaryBuf(S.self, iters: iters, table: buf)
        }
    }

    // MARK: - Binary Benchmarks

    public static func runBinaryBenchmark(
        _ op: SIMDBinaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthBinaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
    }

    public static func runDivergentBinaryBenchmark(
        _ op: SIMDBinaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthBinaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
    }

    public static func runWidthBinaryBenchmark(
        _ op: SIMDBinaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchBinary(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchBinary(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchBinary(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchBinary<V: SIMDBenchDoubleVector>(
        _ op: SIMDBinaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let expT = SIMDBenchInputTables.expTable
        let bT = SIMDBenchInputTables.binaryBTable
        func run<S: SIMDBenchBinaryKernel>(
            a: SIMD8<Double> = SIMDBenchInputTables.expInput, b: SIMD8<Double> = SIMDBenchInputTables.minMaxB,
            aT: [SIMD8<Double>] = expT, bT: [SIMD8<Double>] = bT,
            _ s: S.Type
        ) -> SIMDBenchmarkOutcome {
            Self.runBinaryOp(op, spec: spec, aInit: a, bInit: b, aTable: aT, bTable: bT, as: V.self, swift: s)
        }
        return switch op {
        case .pow:
            run(
                a: SIMDBenchInputTables.powBase, b: SIMDBenchInputTables.powExp,
                aT: SIMDBenchInputTables.powBaseTable, bT: SIMDBenchInputTables.powExpTable,
                SwiftBenchPow.self
            )

        case .atan2:
            run(a: SIMDBenchInputTables.trigInput, aT: SIMDBenchInputTables.trigTable, SwiftBenchAtan2.self)

        case .hypot: run(SwiftBenchHypot.self)
        case .min: run(SwiftBenchMin.self)
        case .max: run(SwiftBenchMax.self)
        case .minimum: run(SwiftBenchMinimum.self)
        case .maximum: run(SwiftBenchMaximum.self)
        case .step: run(SwiftBenchStep.self)
        }
    }

    @inline(never)
    private static func runBinaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchBinaryKernel>(
        _ op: SIMDBinaryOperation,
        spec: WidthBenchSpec,
        aInit: SIMD8<Double>,
        bInit: SIMD8<Double>,
        aTable: [SIMD8<Double>],
        bTable: [SIMD8<Double>],
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcA = spec.mode == .divergent ? aTable : SIMDBenchInputTables.coherentTable(from: aInit)
        let srcB = spec.mode == .divergent ? bTable : SIMDBenchInputTables.constantTable(from: bInit)
        let aBuf = V.tableFrom8(srcA)
        let bBuf = V.tableFrom8(srcB)
        let ref = Self.makeBinaryRefPlan(op, aTable: aBuf, bTable: bBuf)
        return Self.runTrials(spec, swiftInit: V.applyBinary(S.self, aBuf[0], bBuf[0]), ref: ref) { iters in
            Self.measureBinaryBuf(S.self, iters: iters, aTable: aBuf, bTable: bBuf)
        }
    }

    // MARK: - Dual-Unary Benchmarks

    public static func runDualUnaryBenchmark(
        _ op: SIMDDualUnaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthDualUnaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
    }

    public static func runDivergentDualUnaryBenchmark(
        _ op: SIMDDualUnaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthDualUnaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
    }

    public static func runWidthDualUnaryBenchmark(
        _ op: SIMDDualUnaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchDual(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchDual(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchDual(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchDual<V: SIMDBenchDoubleVector>(
        _ op: SIMDDualUnaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let trigT = SIMDBenchInputTables.trigTable
        return switch op {
        case .sincos: Self.runDualOp(op, spec: spec, table: trigT, as: V.self, swift: SwiftBenchSincos.self)
        case .sincospi: Self.runDualOp(op, spec: spec, table: trigT, as: V.self, swift: SwiftBenchSincospi.self)
        }
    }

    @inline(never)
    private static func runDualOp<V: SIMDBenchDoubleVector, S: SIMDBenchDualUnaryKernel>(
        _ op: SIMDDualUnaryOperation,
        spec: WidthBenchSpec,
        table: [SIMD8<Double>],
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcTable =
            spec.mode == .divergent ? table : SIMDBenchInputTables.coherentTable(from: SIMDBenchInputTables.trigInput)
        let buf = V.tableFrom8(srcTable)
        let ref = Self.makeDualRefPlan(op, table: buf)
        let initPair = V.applyDualUnary(S.self, buf[0])
        return Self.runDualTrials(
            spec,
            swiftInit: SIMDBenchDualPair(first: initPair.first, second: initPair.second),
            ref: ref
        ) { iters in
            Self.measureDualUnaryBuf(S.self, iters: iters, table: buf)
        }
    }

    // MARK: - Ternary Benchmarks

    public static func runTernaryBenchmark(
        _ op: SIMDTernaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthTernaryBenchmark(op, width: .lanes8, mode: .coherent, isQuick: isQuick)
    }

    public static func runDivergentTernaryBenchmark(
        _ op: SIMDTernaryOperation, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        Self.runWidthTernaryBenchmark(op, width: .lanes8, mode: .divergent, isQuick: isQuick)
    }

    public static func runWidthTernaryBenchmark(
        _ op: SIMDTernaryOperation, width: SIMDVectorWidth, mode: SIMDBenchMode, isQuick: Bool = false
    ) -> SIMDBenchmarkOutcome {
        switch width {
        case .lanes2: Self.dispatchTernary(op, mode: mode, isQuick: isQuick, as: SIMD2<Double>.self)
        case .lanes4: Self.dispatchTernary(op, mode: mode, isQuick: isQuick, as: SIMD4<Double>.self)
        case .lanes8: Self.dispatchTernary(op, mode: mode, isQuick: isQuick, as: SIMD8<Double>.self)
        }
    }

    @inline(never)
    private static func dispatchTernary<V: SIMDBenchDoubleVector>(
        _ op: SIMDTernaryOperation, mode: SIMDBenchMode, isQuick: Bool, as _: V.Type
    ) -> SIMDBenchmarkOutcome {
        let spec = WidthBenchSpec(op.rawValue, mode: mode, isQuick: isQuick)
        let lo = SIMD8<Double>(repeating: -3.0)
        let hi = SIMD8<Double>(repeating: 4.0)
        let expT = SIMDBenchInputTables.expTable
        let loT = SIMDBenchInputTables.ternaryLoTable
        let hiT = SIMDBenchInputTables.ternaryHiTable
        let tT = SIMDBenchInputTables.ternaryTTable
        func run<S: SIMDBenchTernaryKernel>(
            b: SIMD8<Double> = lo, c: SIMD8<Double> = hi,
            bT: [SIMD8<Double>] = loT, cT: [SIMD8<Double>] = hiT,
            _ s: S.Type
        ) -> SIMDBenchmarkOutcome {
            Self.runTernaryOp(
                op, spec: spec, inputs: (SIMDBenchInputTables.expInput, b, c), tables: (expT, bT, cT), as: V.self,
                swift: s
            )
        }
        return switch op {
        case .clamp: run(SwiftBenchClamp.self)
        case .clampPropagating: run(SwiftBenchClampPropagating.self)

        case .mix:
            run(
                b: SIMDBenchInputTables.minMaxB, c: SIMDBenchInputTables.unitTurns,
                bT: SIMDBenchInputTables.binaryBTable, cT: tT,
                SwiftBenchMix.self
            )

        case .smoothstep: run(SwiftBenchSmoothstep.self)
        }
    }

    @inline(never)
    private static func runTernaryOp<V: SIMDBenchDoubleVector, S: SIMDBenchTernaryKernel>(
        _ op: SIMDTernaryOperation,
        spec: WidthBenchSpec,
        inputs: (aInit: SIMD8<Double>, bInit: SIMD8<Double>, cInit: SIMD8<Double>),
        tables: (aTable: [SIMD8<Double>], bTable: [SIMD8<Double>], cTable: [SIMD8<Double>]),
        as _: V.Type,
        swift _: S.Type
    ) -> SIMDBenchmarkOutcome {
        let srcA =
            spec.mode == .divergent ? tables.aTable : SIMDBenchInputTables.coherentTable(from: inputs.aInit)
        let srcB =
            spec.mode == .divergent ? tables.bTable : SIMDBenchInputTables.constantTable(from: inputs.bInit)
        let srcC =
            spec.mode == .divergent ? tables.cTable : SIMDBenchInputTables.constantTable(from: inputs.cInit)
        let aBuf = V.tableFrom8(srcA)
        let bBuf = V.tableFrom8(srcB)
        let cBuf = V.tableFrom8(srcC)
        let ref = Self.makeTernaryRefPlan(op, aTable: aBuf, bTable: bBuf, cTable: cBuf)
        return Self.runTrials(
            spec, swiftInit: V.applyTernary(S.self, aBuf[0], bBuf[0], cBuf[0]), ref: ref
        ) { iters in
            Self.measureTernaryBuf(S.self, iters: iters, aTable: aBuf, bTable: bBuf, cTable: cBuf)
        }
    }
}
