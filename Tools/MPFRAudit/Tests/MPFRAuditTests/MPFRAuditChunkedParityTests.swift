import SwiftSIMDMathTestSupport
import Testing

@testable import MPFRAuditCore

@Suite("MPFRAuditExecutor: Chunked Parallelism")
struct MPFRAuditChunkedParityTests {
    @Test("Chunked parallel audit produces bit-identical scorecards to sequential evaluation")
    func verifyChunkedParallelParity() async {
        let profile = SIMDUnaryOperation.sin.mpfrAuditProfile
        let inputs = profile.goldenAnchors + profile.sampleGenerator(100)
        let seq = MPFRAuditExecutor.auditUnaryWithEvaluators(
            operationName: "sin",
            inputs: inputs,
            profile: profile,
            eval2: { SIMDUnaryOperation.sin.evaluate($0) },
            eval4: { SIMDUnaryOperation.sin.evaluate($0) },
            eval8: { SIMDUnaryOperation.sin.evaluate($0) }
        )
        let chunked = await MPFRAuditExecutor.runChunked(
            operationName: "sin", contractMaxULP: profile.maxULP, arity: 1, items: inputs, chunkSize: 16
        ) { slice in
            MPFRAuditExecutor.auditUnarySlice(
                inputs: slice,
                profile: profile,
                eval2: { SIMDUnaryOperation.sin.evaluate($0) },
                eval4: { SIMDUnaryOperation.sin.evaluate($0) },
                eval8: { SIMDUnaryOperation.sin.evaluate($0) }
            )
        }
        #expect(chunked.totalEvaluations == seq.totalEvaluations)
        #expect(chunked.exactZeroULPCount == seq.exactZeroULPCount)
        #expect(chunked.observedMaxULP == seq.observedMaxULP)
        #expect(chunked.worstInputBitPatterns == seq.worstInputBitPatterns)
        #expect(chunked.topWorstInputBitPatterns == seq.topWorstInputBitPatterns)
    }
}
