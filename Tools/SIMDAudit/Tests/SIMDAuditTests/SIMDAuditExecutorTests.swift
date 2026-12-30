import SIMDAuditCore
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

@Suite("SIMDAuditExecutor: Fault Injection & Cross-Width Detection")
struct SIMDAuditScoringAndFaultInjectionTests {
    @Test("Unary fault injection catches ULP drift, signed-zero flips, abs-tolerance violations, and SIMD2/SIMD4 bugs")
    func verifyUnaryFaultInjectionCatchesAllFailureModes() async {
        let identityProfile = SIMDUnaryAuditProfile(
            maxULP: 2,
            referenceEvaluator: { $0 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )

        // 1. 3-ULP drift exceeds contract maxULP=2
        let bumpTwo: @Sendable (Double) -> Double = { value in value == 2.0 ? value.nextUp.nextUp.nextUp : value }
        let ulpFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "fault_ulp",
            items: [1.0, 2.0, 4.0],
            profile: identityProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: bumpTwo,
                eval2: { vec in SIMD2(bumpTwo(vec[0]), bumpTwo(vec[1])) },
                eval4: { vec in SIMD4((0..<4).map { bumpTwo(vec[$0]) }) },
                eval8: { vec in SIMD8((0..<8).map { bumpTwo(vec[$0]) }) }
            )
        )
        #expect(!ulpFail.passed && ulpFail.observedMaxULP == 3 && ulpFail.worstInputBitPatterns == [(2.0).bitPattern])

        // 2. Signed-zero flip (+0.0 returned for -0.0)
        let signFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "fault_signed_zero",
            items: [-0.0, 1.0],
            profile: identityProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { $0 == 0.0 ? 0.0 : $0 },
                eval2: { SIMD2($0[0] == 0.0 ? 0.0 : $0[0], $0[1] == 0.0 ? 0.0 : $0[1]) },
                eval4: { v in SIMD4((0..<4).map { v[$0] == 0.0 ? 0.0 : v[$0] }) },
                eval8: { v in SIMD8((0..<8).map { v[$0] == 0.0 ? 0.0 : v[$0] }) }
            )
        )
        #expect(!signFail.passed && signFail.specialValueMismatchCount == 1)

        // 3. SIMD2-only divergence (SIMD4 & SIMD8 agree, SIMD2 diverges)
        let simd2Fail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "fault_simd2",
            items: [1.0, 2.0, 3.0, 4.0],
            profile: identityProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { $0 },
                eval2: { $0 + SIMD2(0.0, 1.0) },
                eval4: { $0 },
                eval8: { $0 }
            )
        )
        #expect(!simd2Fail.passed && simd2Fail.crossWidthMismatchCount == 2)

        // 3b. Scalar Double-only divergence (SIMD2/4/8 agree, scalar Double diverges)
        let scalarFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "fault_scalar",
            items: [1.0, 2.0, 3.0, 4.0],
            profile: identityProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { $0 + 1.0 },
                eval2: { $0 },
                eval4: { $0 },
                eval8: { $0 }
            )
        )
        #expect(!scalarFail.passed && scalarFail.crossWidthMismatchCount == 4)
    }

    @Test("Unary fault injection enforces near-zero abs tolerance, zero evaluations, and invalid profiles")
    func verifyUnaryAbsToleranceAndAntiCheatGuards() async {
        let identityProfile = SIMDUnaryAuditProfile(
            maxULP: 2,
            referenceEvaluator: { $0 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        // 4. Near-zero absolute tolerance check (pass inside tolerance, fail outside)
        let absProfile = SIMDUnaryAuditProfile(
            maxULP: 1,
            nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance(
                absThreshold: 1.0e-3,
                absTolerance: 1.0e-12
            ),
            referenceEvaluator: { _ in 1.0e-15 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let absPass = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "abs_pass",
            items: [-2.5],
            profile: absProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { _ in 1.0e-15 + 1.0e-13 },
                eval2: { _ in SIMD2(repeating: 1.0e-15 + 1.0e-13) },
                eval4: { _ in SIMD4(repeating: 1.0e-15 + 1.0e-13) },
                eval8: { _ in SIMD8(repeating: 1.0e-15 + 1.0e-13) }
            )
        )
        #expect(absPass.passed)

        let absFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "abs_fail",
            items: [-2.5],
            profile: absProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { _ in 1.0e-10 },
                eval2: { _ in SIMD2(repeating: 1.0e-10) },
                eval4: { _ in SIMD4(repeating: 1.0e-10) },
                eval8: { _ in SIMD8(repeating: 1.0e-10) }
            )
        )
        #expect(!absFail.passed && absFail.specialValueMismatchCount == 1)

        // 5. Anti-cheat: 0 evaluations and absurd maxULP ceilings MUST fail
        let zeroEvalFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "cheat_zero_evals",
            items: [],
            profile: identityProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { $0 },
                eval2: { $0 },
                eval4: { $0 },
                eval8: { $0 }
            )
        )
        #expect(!zeroEvalFail.passed && zeroEvalFail.totalEvaluations == 0)

        let hugeULPProfile = SIMDUnaryAuditProfile(
            maxULP: 999_999,
            referenceEvaluator: { $0 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let hugeULPFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "cheat_huge_ulp",
            items: [1.0, 2.0],
            profile: hugeULPProfile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: { $0 },
                eval2: { $0 },
                eval4: { $0 },
                eval8: { $0 }
            )
        )
        #expect(!hugeULPFail.passed)

        let invalidProfileFail = SIMDAuditExecutor.invalidProfileScorecard(
            operationName: "cheat_empty", contractMaxULP: 1)
        #expect(!invalidProfileFail.passed && invalidProfileFail.specialValueMismatchCount == 1)
    }

    @Test("Quality baseline ULP ceilings enforce exact 0-ULP, MPFR 2-ULP, and Boost 256-ULP bounds")
    func verifyQualityBaselineContractULPCeilings() {
        func makeCard(
            _ name: String,
            baseline: SIMDQualityBaseline,
            contract: UInt64
        ) -> SIMDAuditOperationScorecard {
            SIMDAuditOperationScorecard(
                operationName: name,
                qualityBaseline: baseline,
                contractMaxULP: contract,
                totalEvaluations: 10,
                observedMaxULP: 0,
                exactZeroULPCount: 10,
                crossWidthMismatchCount: 0,
                specialValueMismatchCount: 0,
                worstInputDescription: "none",
                worstInputBitPatterns: [],
                topWorstInputBitPatterns: []
            )
        }

        #expect(SIMDQualityBaseline.exactIEEE754.maxAllowedContractULP == 0)
        #expect(SIMDQualityBaseline.mpfr.maxAllowedContractULP == 2)
        #expect(SIMDQualityBaseline.boostMPFR.maxAllowedContractULP == 256)

        #expect(makeCard("exact_ok", baseline: .exactIEEE754, contract: 0).passed)
        #expect(!makeCard("exact_too_high", baseline: .exactIEEE754, contract: 1).passed)
        #expect(makeCard("mpfr_ok", baseline: .mpfr, contract: 2).passed)
        #expect(!makeCard("mpfr_too_high", baseline: .mpfr, contract: 3).passed)
        #expect(makeCard("boost_ok", baseline: .boostMPFR, contract: 256).passed)
        #expect(!makeCard("boost_too_high", baseline: .boostMPFR, contract: 257).passed)
    }

    @Test("Oracle vs IEEE754Spec verification catches bogus spec entries even when Swift matches the spec")
    func verifyOracleChecksIEEE754Spec() {
        let ok = SIMDAuditExecutor.verifyIEEE754SpecOracle(
            input: UnaryAuditInput.self,
            output: SingleAuditOutput.self,
            cases: [(-0.0, ExpectedIEEE754Result.negativeInfinity), (0.0, ExpectedIEEE754Result.positiveInfinity)]
        ) { x in 1.0 / x }
        #expect(ok.mismatches == 0 && ok.firstFailure == nil)

        let bad = SIMDAuditExecutor.verifyIEEE754SpecOracle(
            input: UnaryAuditInput.self,
            output: SingleAuditOutput.self,
            cases: [(-0.0, ExpectedIEEE754Result.positiveInfinity)]
        ) { x in 1.0 / x }
        #expect(bad.mismatches == 1 && (bad.firstFailure?.contains("SPEC_DRIFT") ?? false))
    }
}

extension SIMDAuditScoringAndFaultInjectionTests {
    @Test("Binary, ternary, and dual-unary fault injection catches SIMD2, SIMD4, ULP, and special-value bugs")
    func verifyMultiArityFaultInjectionCatchesSIMD2AndULPBugs() async {
        let binProfile = SIMDBinaryAuditProfile(
            maxULP: 0,
            referenceEvaluator: { a, b in a + b },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let binSIMD2Fail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "bin_simd2_fault",
            items: [(1.0, 2.0), (3.0, 4.0)],
            profile: binProfile,
            evaluators: SIMDBinaryAuditEvaluators(
                eval1: { a, b in a + b },
                eval2: { a, b in a + b + SIMD2(1.0, 0.0) },
                eval4: { a, b in a + b },
                eval8: { a, b in a + b }
            )
        )
        #expect(!binSIMD2Fail.passed && binSIMD2Fail.crossWidthMismatchCount == 1)

        let binScalarFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "bin_scalar_fault",
            items: [(1.0, 2.0), (3.0, 4.0)],
            profile: binProfile,
            evaluators: SIMDBinaryAuditEvaluators(
                eval1: { a, b in a + b + 1.0 },
                eval2: { a, b in a + b },
                eval4: { a, b in a + b },
                eval8: { a, b in a + b }
            )
        )
        #expect(!binScalarFail.passed && binScalarFail.crossWidthMismatchCount == 2)

        let ternProfile = SIMDTernaryAuditProfile(
            maxULP: 0,
            referenceEvaluator: { x, lo, hi in x + lo + hi },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let ternSIMD2Fail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "tern_simd2_fault",
            items: [(1.0, 2.0, 3.0), (4.0, 5.0, 6.0)],
            profile: ternProfile,
            evaluators: SIMDTernaryAuditEvaluators(
                eval1: { x, lo, hi in x + lo + hi },
                eval2: { x, lo, hi in x + lo + hi + SIMD2(0.0, 1.0) },
                eval4: { x, lo, hi in x + lo + hi },
                eval8: { x, lo, hi in x + lo + hi }
            )
        )
        #expect(!ternSIMD2Fail.passed && ternSIMD2Fail.crossWidthMismatchCount == 1)

        let ternScalarFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "tern_scalar_fault",
            items: [(1.0, 2.0, 3.0), (4.0, 5.0, 6.0)],
            profile: ternProfile,
            evaluators: SIMDTernaryAuditEvaluators(
                eval1: { x, lo, hi in x + lo + hi + 1.0 },
                eval2: { x, lo, hi in x + lo + hi },
                eval4: { x, lo, hi in x + lo + hi },
                eval8: { x, lo, hi in x + lo + hi }
            )
        )
        #expect(!ternScalarFail.passed && ternScalarFail.crossWidthMismatchCount == 2)

        let dualProfile = SIMDDualUnaryAuditProfile(
            maxULP: 0,
            referenceEvaluator: { (first: $0, second: -$0) },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let dualSIMD2Fail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "dual_simd2_fault",
            items: [1.0, 2.0],
            profile: dualProfile,
            evaluators: SIMDDualUnaryAuditEvaluators(
                eval1: { (first: $0, second: -$0) },
                eval2: { (first: $0, second: -$0 + SIMD2(0.0, 1.0)) },
                eval4: { (first: $0, second: -$0) },
                eval8: { (first: $0, second: -$0) }
            )
        )
        #expect(!dualSIMD2Fail.passed && dualSIMD2Fail.crossWidthMismatchCount == 1)

        let dualScalarFail = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "dual_scalar_fault",
            items: [1.0, 2.0],
            profile: dualProfile,
            evaluators: SIMDDualUnaryAuditEvaluators(
                eval1: { (first: $0, second: -$0 + 1.0) },
                eval2: { (first: $0, second: -$0) },
                eval4: { (first: $0, second: -$0) },
                eval8: { (first: $0, second: -$0) }
            )
        )
        #expect(!dualScalarFail.passed && dualScalarFail.crossWidthMismatchCount == 2)
    }
}

@Suite("SIMDAuditExecutor: Live Catalog & End-to-End Accuracy Audit")
struct SIMDAuditLiveEndToEndTests {
    @Test("Dynamic catalog count, category audit dispatch, and live accuracy audit pass cleanly")
    func verifyDynamicCountAndLiveEndToEndAudit() async {
        var auditedCount = 0
        for category in SIMDOperationCategory.allCases {
            let cards = await SIMDAuditExecutor.auditCategory(category, samplesPerOp: 64)
            #expect(cards.count == category.operationCount)
            auditedCount += cards.count
            for card in cards {
                #expect(
                    card.passed, "Operation \(card.operationName) failed accuracy audit: maxULP=\(card.observedMaxULP)")
            }
        }
        #expect(auditedCount == SIMDOperationCategory.totalOperationCount)
    }

    @Test("Every catalog operation binds an exclusive oracle matching spec.qualityBaseline")
    func verifyAuditProfileBaselinesMatchSpecs() {
        for op in SIMDOperation.allCases {
            switch op {
            case .unary(let u):
                #expect(u.auditProfile.qualityBaseline == u.spec.qualityBaseline)
                #expect((u.mpfrOracle != nil) == (u.spec.qualityBaseline == .mpfr))
                #expect((u.exactOracle != nil) == (u.spec.qualityBaseline == .exactIEEE754))
                #expect((u.boostOracle != nil) == (u.spec.qualityBaseline == .boostMPFR))

            case .binary(let b):
                #expect(b.auditProfile.qualityBaseline == b.spec.qualityBaseline)
                #expect((b.mpfrOracle != nil) == (b.spec.qualityBaseline == .mpfr))
                #expect((b.exactOracle != nil) == (b.spec.qualityBaseline == .exactIEEE754))
                #expect((b.boostOracle != nil) == (b.spec.qualityBaseline == .boostMPFR))

            case .ternary(let t):
                #expect(t.auditProfile.qualityBaseline == t.spec.qualityBaseline)
                #expect((t.mpfrOracle != nil) == (t.spec.qualityBaseline == .mpfr))
                #expect((t.exactOracle != nil) == (t.spec.qualityBaseline == .exactIEEE754))
                #expect((t.boostOracle != nil) == (t.spec.qualityBaseline == .boostMPFR))

            case .dualUnary(let d):
                #expect(d.auditProfile.qualityBaseline == d.spec.qualityBaseline)
                #expect((d.mpfrOracle != nil) == (d.spec.qualityBaseline == .mpfr))
                #expect((d.exactOracle != nil) == (d.spec.qualityBaseline == .exactIEEE754))
                #expect((d.boostOracle != nil) == (d.spec.qualityBaseline == .boostMPFR))
            }
        }
    }
}

@Suite("SIMDAuditExecutor: Chunked Parallelism")
struct SIMDAuditChunkedParityTests {
    @Test("Chunked parallel audit produces bit-identical scorecards to sequential evaluation")
    func verifyChunkedParallelParity() async {
        let profile = SIMDUnaryOperation.sin.auditProfile
        let inputs = profile.goldenAnchors + profile.sampleGenerator(100)
        let evaluators = SIMDUnaryAuditEvaluators(
            eval1: { SIMDUnaryOperation.sin.evaluate($0) },
            eval2: { SIMDUnaryOperation.sin.evaluate($0) },
            eval4: { SIMDUnaryOperation.sin.evaluate($0) },
            eval8: { SIMDUnaryOperation.sin.evaluate($0) }
        )
        let seq = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "sin",
            items: inputs,
            profile: profile,
            evaluators: evaluators,
            chunkSize: inputs.count
        )
        let chunked = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "sin",
            items: inputs,
            profile: profile,
            evaluators: evaluators,
            chunkSize: 16
        )
        #expect(chunked.totalEvaluations == seq.totalEvaluations)
        #expect(chunked.exactZeroULPCount == seq.exactZeroULPCount)
        #expect(chunked.observedMaxULP == seq.observedMaxULP)
        #expect(chunked.worstInputBitPatterns == seq.worstInputBitPatterns)
        #expect(chunked.topWorstInputBitPatterns == seq.topWorstInputBitPatterns)
    }

    @Test("Special-value mismatch latches worst input regardless of intra-chunk ordering with finite samples")
    func verifySpecialMismatchPriorityInsideChunk() async {
        let identityProfile = SIMDUnaryAuditProfile(
            maxULP: 2,
            referenceEvaluator: { $0 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let faulty: @Sendable (Double) -> Double = { value in
            if value == 0.0, value.sign == .minus { return 0.0 }
            if value == 2.0 { return value.nextUp.nextUp.nextUp }
            return value
        }

        for inputs in [[1.0, 2.0, -0.0], [-0.0, 1.0, 2.0]] {
            let card = await SIMDAuditExecutor.auditWithEvaluators(
                operationName: "special_priority",
                items: inputs,
                profile: identityProfile,
                evaluators: SIMDUnaryAuditEvaluators(
                    eval1: faulty,
                    eval2: { vec in SIMD2(faulty(vec[0]), faulty(vec[1])) },
                    eval4: { vec in SIMD4((0..<4).map { idx in faulty(vec[idx]) }) },
                    eval8: { vec in SIMD8((0..<8).map { idx in faulty(vec[idx]) }) }
                )
            )
            #expect(!card.passed)
            #expect(card.specialValueMismatchCount == 1)
            #expect(card.observedMaxULP == 3)
            #expect(card.worstInputBitPatterns == [(-0.0).bitPattern])
            #expect(card.worstInputDescription.hasPrefix("SPECIAL "))
        }
    }

    @Test("resolveOperationFilter resolves known operations across categories and reports unknowns")
    func verifyResolveOperationFilter() {
        let resolved = SIMDAuditExecutor.resolveOperationFilter([
            "exp", "regularizedIncompleteBetaInv", "bogus", "exp", "missing", "bogus"
        ])
        #expect(resolved.filter == Set(["exp", "regularizedIncompleteBetaInv"]))
        #expect(resolved.unknown == ["bogus", "missing"])
    }

    @Test("auditCategory respects operationFilter and skips non-matching categories")
    func verifyAuditCategoryOperationFilter() async {
        let filter = Set(["regularizedIncompleteBetaInv"])
        let unary = await SIMDAuditExecutor.auditCategory(.unary, samplesPerOp: 64, operationFilter: filter)
        let binary = await SIMDAuditExecutor.auditCategory(.binary, samplesPerOp: 64, operationFilter: filter)
        let ternary = await SIMDAuditExecutor.auditCategory(.ternary, samplesPerOp: 64, operationFilter: filter)
        let dual = await SIMDAuditExecutor.auditCategory(.dualUnary, samplesPerOp: 64, operationFilter: filter)
        #expect(unary.isEmpty)
        #expect(binary.isEmpty)
        #expect(dual.isEmpty)
        #expect(ternary.map(\.operationName) == ["regularizedIncompleteBetaInv"])
        #expect(ternary.first?.passed == true)
    }

    @Test("Multi-regime ULP failures populate topWorstRegimes and failingRegimes in descending order")
    func verifyMultiRegimeFailureReporting() async {
        let profile = SIMDUnaryAuditProfile(
            maxULP: 2,
            referenceEvaluator: { $0 },
            sampleGenerator: { _ in [] },
            goldenAnchors: []
        )
        let bump: @Sendable (Double) -> Double = { value in
            switch value {
            case 1.0:
                return value.nextUp.nextUp

            case 16.0:
                var out = value
                for _ in 0..<5 { out = out.nextUp }
                return out

            case 256.0:
                var out = value
                for _ in 0..<9 { out = out.nextUp }
                return out

            case -16.0:
                var out = value
                for _ in 0..<7 { out = out.nextUp }
                return out

            default:
                return value
            }
        }
        let card = await SIMDAuditExecutor.auditWithEvaluators(
            operationName: "multi_regime_fault",
            items: [1.0, 16.0, 256.0, -16.0],
            profile: profile,
            evaluators: SIMDUnaryAuditEvaluators(
                eval1: bump,
                eval2: { vec in SIMD2(bump(vec[0]), bump(vec[1])) },
                eval4: { vec in SIMD4((0..<4).map { bump(vec[$0]) }) },
                eval8: { vec in SIMD8((0..<8).map { bump(vec[$0]) }) }
            )
        )
        #expect(!card.passed)
        #expect(card.topWorstRegimes.count == 4)
        #expect(card.failingRegimes.count == 3)
        #expect(card.failingRegimes.map(\.ulp) == [9, 7, 5])
        #expect(
            card.failingRegimes.map(\.inputBitPatterns) == [
                [(256.0).bitPattern], [(-16.0).bitPattern], [(16.0).bitPattern]
            ])
        #expect(card.failingRegimes[0].inputDescription.contains("x=256.0"))
        #expect(!card.failingRegimes.contains { $0.inputBitPatterns == [(1.0).bitPattern] })
    }
}
