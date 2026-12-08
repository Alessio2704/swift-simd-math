public import SwiftSIMDMathTestSupport

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor (Binary)

extension MPFRAuditExecutor {
    public static func auditBinary(_ operation: SIMDBinaryOperation, samplesPerOp: Int) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditBinaryWithEvaluators(
            operationName: operation.rawValue,
            pairs: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0, $1) },
            eval4: { operation.evaluate($0, $1) },
            eval8: { operation.evaluate($0, $1) }
        )
    }

    public static func auditBinaryAsync(
        _ operation: SIMDBinaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allPairs = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 2, items: allPairs
        ) { slice in
            Self.auditBinarySlice(
                pairs: slice,
                profile: profile,
                eval2: { operation.evaluate($0, $1) },
                eval4: { operation.evaluate($0, $1) },
                eval8: { operation.evaluate($0, $1) }
            )
        }
    }

    package static func auditBinaryWithEvaluators(
        operationName: String,
        pairs: [(Double, Double)],
        profile: MPFRBinaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        guard !pairs.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 2)
        }
        let chunk = Self.auditBinarySlice(pairs: pairs[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8)
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 2
        )
    }

    static func auditBinarySlice(
        pairs: ArraySlice<(Double, Double)>,
        profile: MPFRBinaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 2)

        for base in stride(from: pairs.startIndex, to: pairs.endIndex, by: 8) {
            let (va8, vb8) = Self.loadBinarySIMD8(pairs, at: base)
            let out8 = eval8(va8, vb8)
            let lanes = Swift.min(8, pairs.endIndex - base)
            crossWidthErrors += Self.countBinaryCrossWidthErrors(
                va8: va8, vb8: vb8, out8: out8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let a = va8[lane]
                let b = vb8[lane]
                let expected = profile.referenceEvaluator(a, b)
                let check = matchesIEEE754SpecialOrFinite(actual: out8[lane], expected: expected)
                if check.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL (\(a), \(b)) got=\(out8[lane]) exp=\(expected)"
                        worstBits = [a.bitPattern, b.bitPattern]
                    }
                } else {
                    if check.ulp == 0 { exactCount += 1 }
                    if check.ulp >= regimeTracker.minThreshold {
                        let aBits = a.bitPattern
                        let bBits = b.bitPattern
                        regimeTracker.record(
                            ulp: check.ulp,
                            regimeKey: MPFRRegimeWorstTracker.binaryRegimeKey(aBits, bBits),
                            b0: aBits, b1: bBits
                        )
                    }
                    if check.ulp > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, check.ulp)
                        worstDesc = "(\(formatHexBits(a.bitPattern)), \(formatHexBits(b.bitPattern)))"
                        worstBits = [a.bitPattern, b.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: pairs.count,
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
