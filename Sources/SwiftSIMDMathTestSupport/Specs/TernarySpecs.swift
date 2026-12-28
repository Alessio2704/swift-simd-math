import _SIMDTesting

// MARK: - Compile-Time Exhaustive Ternary Operation Specs (Zero default: Branches)

extension SIMDTernaryOperation {
    public var spec: SIMDTernarySpec {
        switch self {
        case .clamp: Self.clampSpec
        case .mix: Self.mixSpec
        case .smoothstep: Self.smoothstepSpec
        }
    }
}

// MARK: - Ternary Specs

extension SIMDTernaryOperation {
    private static let clampSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        domains: (.allFinite, .allFinite, .allFinite),
        codomain: .unbounded,
        coldPathContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(domains: (.allFinite, .allFinite, .allFinite)) { x, lo, hi in
            let ref = SIMDExactReferenceOracles.clamp(x, min: lo, max: hi)
            #if !arch(arm64)
                // LLVM's x86_64 lowering of `llvm.minimum`/`llvm.maximum` can pass through unquieted `sNaN`.
                if ref.isNaN, x.isSignalingNaN || lo.isSignalingNaN || hi.isSignalingNaN {
                    return .anyNaN
                }
            #endif
            return ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)
        }
    )

    private static let mixSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        domains: (.allFinite, .allFinite, .probabilityClosed),
        codomain: .unbounded,
        coldPathContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(
            domains: (.allFinite, .allFinite, .probabilityClosed),
            oracle: SIMDExactReferenceOracles.mix
        )
    )

    private static let smoothstepSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        domains: (.allFinite, .allFinite, .allFinite),
        codomain: .closed(0.0...1.0),
        coldPathContract: .branchless,
        ieee754Spec: TernaryIEEE754Spec(
            domains: (.allFinite, .allFinite, .allFinite),
            oracle: SIMDExactReferenceOracles.smoothstep
        )
    )
}
