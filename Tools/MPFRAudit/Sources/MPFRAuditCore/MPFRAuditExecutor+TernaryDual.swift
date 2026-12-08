public import SwiftSIMDMathTestSupport

// MARK: - Parallel Multi-Width SIMD2 / SIMD4 / SIMD8 MPFR Audit Executor (Ternary & Dual-Unary)

extension MPFRAuditExecutor {
    public static func auditTernary(
        _ operation: SIMDTernaryOperation,
        samplesPerOp: Int
    ) -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        return Self.auditTernaryWithEvaluators(
            operationName: operation.rawValue,
            triplets: profile.goldenAnchors + samples,
            profile: profile,
            eval2: { operation.evaluate($0, $1, $2) },
            eval4: { operation.evaluate($0, $1, $2) },
            eval8: { operation.evaluate($0, $1, $2) }
        )
    }

    public static func auditTernaryAsync(
        _ operation: SIMDTernaryOperation,
        samplesPerOp: Int
    ) async -> MPFRAuditOperationScorecard {
        let profile = operation.mpfrAuditProfile
        let samples = profile.sampleGenerator(samplesPerOp)
        guard !profile.goldenAnchors.isEmpty, samples.count >= samplesPerOp else {
            return Self.invalidProfileScorecard(operationName: operation.rawValue, contractMaxULP: profile.maxULP)
        }
        let allTriplets = profile.goldenAnchors + samples
        return await Self.runChunked(
            operationName: operation.rawValue, contractMaxULP: profile.maxULP, arity: 3, items: allTriplets
        ) { slice in
            Self.auditTernarySlice(
                triplets: slice,
                profile: profile,
                eval2: { operation.evaluate($0, $1, $2) },
                eval4: { operation.evaluate($0, $1, $2) },
                eval8: { operation.evaluate($0, $1, $2) }
            )
        }
    }

    package static func auditTernaryWithEvaluators(
        operationName: String,
        triplets: [(Double, Double, Double)],
        profile: MPFRTernaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditOperationScorecard {
        guard !triplets.isEmpty else {
            return Self.buildScorecard(
                operationName: operationName, contractMaxULP: profile.maxULP, chunks: [], arity: 3)
        }
        let chunk = Self.auditTernarySlice(
            triplets: triplets[...], profile: profile, eval2: eval2, eval4: eval4, eval8: eval8
        )
        return Self.buildScorecard(
            operationName: operationName, contractMaxULP: profile.maxULP, chunks: [chunk], arity: 3
        )
    }

    static func auditTernarySlice(
        triplets: ArraySlice<(Double, Double, Double)>,
        profile: MPFRTernaryAuditProfile,
        eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>,
        eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>,
        eval8: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    ) -> MPFRAuditChunkResult {
        var maxULP: UInt64 = 0
        var exactCount = 0
        var crossWidthErrors = 0
        var specialErrors = 0
        var worstDesc = "-"
        var worstBits: [UInt64] = []
        var regimeTracker = MPFRRegimeWorstTracker(arity: 3)

        for base in stride(from: triplets.startIndex, to: triplets.endIndex, by: 8) {
            let (vx8, vl8, vu8) = Self.loadTernarySIMD8(triplets, at: base)
            let out8 = eval8(vx8, vl8, vu8)
            let lanes = Swift.min(8, triplets.endIndex - base)
            crossWidthErrors += Self.countTernaryCrossWidthErrors(
                vx8: vx8, vl8: vl8, vu8: vu8, out8: out8, lanes: lanes, eval2: eval2, eval4: eval4
            )
            for lane in 0..<lanes {
                let x = vx8[lane]
                let lo = vl8[lane]
                let hi = vu8[lane]
                let expected = profile.referenceEvaluator(x, lo, hi)
                let check = matchesIEEE754SpecialOrFinite(actual: out8[lane], expected: expected)
                if check.isSpecialMismatch {
                    specialErrors += 1
                    if worstBits.isEmpty {
                        worstDesc = "SPECIAL (\(x), \(lo), \(hi)) got=\(out8[lane]) exp=\(expected)"
                        worstBits = [x.bitPattern, lo.bitPattern, hi.bitPattern]
                    }
                } else {
                    if check.ulp == 0 { exactCount += 1 }
                    if check.ulp >= regimeTracker.minThreshold {
                        let b0 = x.bitPattern
                        let b1 = lo.bitPattern
                        let b2 = hi.bitPattern
                        regimeTracker.record(
                            ulp: check.ulp,
                            regimeKey: MPFRRegimeWorstTracker.ternaryRegimeKey(b0, b1, b2),
                            b0: b0, b1: b1, b2: b2
                        )
                    }
                    if check.ulp > maxULP || worstBits.isEmpty {
                        maxULP = Swift.max(maxULP, check.ulp)
                        worstDesc = "(\(x), \(lo), \(hi))"
                        worstBits = [x.bitPattern, lo.bitPattern, hi.bitPattern]
                    }
                }
            }
        }
        return MPFRAuditChunkResult(
            evaluations: triplets.count,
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
