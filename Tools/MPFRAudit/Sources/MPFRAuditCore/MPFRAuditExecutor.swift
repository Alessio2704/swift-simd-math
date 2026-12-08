public import SwiftSIMDMathTestSupport

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor (Unary & Binary)

public enum MPFRAuditExecutor: Sendable {
    public static var totalCatalogOperationCount: Int {
        SIMDOperationCategory.totalOperationCount
    }

    public static func auditUnary(_ operation: SIMDUnaryOperation, samplesPerOp: Int) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditUnaryWithEvaluators(
            operationName: operation.rawValue,
            inputs: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0) },
            eval4: { operation.evaluate($0) },
            eval8: { operation.evaluate($0) }
        )
    }

    public static func auditUnaryAsync(
        _ operation: SIMDUnaryOperation,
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
            Self.auditUnarySlice(
                inputs: slice,
                profile: profile,
                eval2: { operation.evaluate($0) },
                eval4: { operation.evaluate($0) },
                eval8: { operation.evaluate($0) }
            )
        }
    }

    package static func auditUnaryWithEvaluators(
        operationName: String,
        inputs: [Double],
        profile: MPFRUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        guard !inputs.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 1)
        }
        let chunk = Self.auditUnarySlice(
            inputs: inputs[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8)
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 1
        )
    }

    package static func auditUnarySlice(
        inputs: ArraySlice<Double>,
        profile: MPFRUnaryAuditProfile,
        eval2: (SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>) -> SIMD8<Double>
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
            let out8 = eval8(v8)
            let lanes = Swift.min(8, inputs.endIndex - base)
            crossWidthErrors += Self.countUnaryCrossWidthErrors(
                v8: v8, out8: out8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let x = v8[lane]
                let actual = out8[lane]
                let expected = profile.referenceEvaluator(x)
                let check = matchesIEEE754SpecialOrFinite(actual: actual, expected: expected)
                if check.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL x=\(x) (\(formatHexBits(x.bitPattern))) got=\(actual) exp=\(expected)"
                        worstBits = [x.bitPattern]
                    }
                } else if let absThreshold = profile.nearZeroAbsThreshold,
                    let absTol = profile.nearZeroAbsTolerance,
                    x < 0.0, expected.isFinite, Swift.abs(expected) < absThreshold
                {
                    if Swift.abs(actual - expected) > absTol {
                        specialErrors += 1
                        worstDesc = "ABSERR x=\(x) absErr=\(Swift.abs(actual - expected))"
                        worstBits = [x.bitPattern]
                    } else if check.ulp == 0 {
                        exactCount += 1
                    }
                } else {
                    if check.ulp == 0 { exactCount += 1 }
                    if check.ulp >= regimeTracker.minThreshold {
                        let bits = x.bitPattern
                        regimeTracker.record(
                            ulp: check.ulp, regimeKey: MPFRRegimeWorstTracker.unaryRegimeKey(bits), b0: bits
                        )
                    }
                    if check.ulp > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, check.ulp)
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
