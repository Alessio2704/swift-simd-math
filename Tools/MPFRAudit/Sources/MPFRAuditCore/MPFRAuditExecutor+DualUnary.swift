public import SwiftSIMDMathTestSupport

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor (Dual-Unary)

extension MPFRAuditExecutor {
    public static func auditDualUnary(
        _ operation: SIMDDualUnaryOperation,
        samplesPerOp: Int
    ) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditDualUnaryWithEvaluators(
            operationName: operation.rawValue,
            inputs: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0) },
            eval4: { operation.evaluate($0) },
            eval8: { operation.evaluate($0) }
        )
    }

    public static func auditDualUnaryAsync(
        _ operation: SIMDDualUnaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allInputs = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 1, items: allInputs
        ) { slice in
            Self.auditDualUnarySlice(
                inputs: slice,
                profile: profile,
                eval2: { operation.evaluate($0) },
                eval4: { operation.evaluate($0) },
                eval8: { operation.evaluate($0) }
            )
        }
    }

    package static func auditDualUnaryWithEvaluators(
        operationName: String,
        inputs: [Double],
        profile: MPFRDualUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>),
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>),
        eval8: (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    ) -> MPFRAuditOperationScorecard {
        guard !inputs.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 1)
        }
        let chunk = Self.auditDualUnarySlice(
            inputs: inputs[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8
        )
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 1
        )
    }

    static func auditDualUnarySlice(
        inputs: ArraySlice<Double>,
        profile: MPFRDualUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>),
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>),
        eval8: (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 1)

        for base in stride(from: inputs.startIndex, to: inputs.endIndex, by: 8) {
            let v8 = Self.loadSIMD8(inputs, at: base)
            let (f8, s8) = eval8(v8)
            let lanes = Swift.min(8, inputs.endIndex - base)
            crossWidthErrors += Self.countDualCrossWidthErrors(
                v8: v8, f8: f8, s8: s8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let x = v8[lane]
                let expected = profile.referenceEvaluator(x)
                let checkFirst = matchesIEEE754SpecialOrFinite(actual: f8[lane], expected: expected.first)
                let checkSecond = matchesIEEE754SpecialOrFinite(actual: s8[lane], expected: expected.second)
                if checkFirst.isSpecialMismatch || checkSecond.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL x=\(x) (\(formatHexBits(x.bitPattern)))"
                        worstBits = [x.bitPattern]
                    }
                } else {
                    let worstPair = Swift.max(checkFirst.ulp, checkSecond.ulp)
                    if worstPair == 0 { exactCount += 1 }
                    if worstPair >= regimeTracker.minThreshold {
                        let bits = x.bitPattern
                        regimeTracker.record(
                            ulp: worstPair, regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits), b0: bits
                        )
                    }
                    if worstPair > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, worstPair)
                        worstDesc = "x=\(x) (\(formatHexBits(x.bitPattern)))"
                        worstBits = [x.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: inputs.count,
            exactZeroULPCount: exactCount,
            crossWidthMismatchCount: crossWidthErrors,
            specialValueMismatchCount: specialErrors,
            observedMaxULP: maxULP,
            worstInputDescription: worstDesc,
            worstInputBitPatterns: worstBits,
            regimeTracker: regimeTracker
        )
    }
}
