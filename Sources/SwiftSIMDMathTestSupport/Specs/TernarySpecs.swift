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
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [
            (-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0),
            (.nan, -1.0, 1.0), (0.0, .nan, 1.0), (0.0, -1.0, .nan)
        ],
        ieee754Spec: TernaryIEEE754Spec { xCls, loCls, hiCls in
            let ref = SIMDExactReferenceOracles.clamp(
                xCls.representative, min: loCls.representative, max: hiCls.representative)
            #if !arch(arm64)
                // LLVM's x86_64 lowering of `llvm.minimum`/`llvm.maximum` can pass through unquieted `sNaN`.
                if ref.isNaN, xCls == .signalingNaN || loCls == .signalingNaN || hiCls == .signalingNaN {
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
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [(1.0, 5.0, 0.0), (1.0, 5.0, 0.5), (1.0, 5.0, 1.0), (-10.0, 20.0, 0.25)],
        ieee754Spec: TernaryIEEE754Spec(oracle: SIMDExactReferenceOracles.mix)
    )

    private static let smoothstepSpec = SIMDTernarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        codomain: .closed(0.0...1.0),
        coldPathContract: .branchless,
        boundaryAnchors: [(-1.0, 0.0, 1.0), (0.25, 0.0, 1.0), (0.5, 0.0, 1.0), (2.0, 0.0, 1.0)],
        ieee754Spec: TernaryIEEE754Spec(oracle: SIMDExactReferenceOracles.smoothstep)
    )
}
