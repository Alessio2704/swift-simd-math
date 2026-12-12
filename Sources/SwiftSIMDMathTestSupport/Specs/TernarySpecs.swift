// MARK: - Compile-Time Exhaustive Ternary Operation Specs (Zero default: Branches)

extension SIMDTernaryOperation {
    public var spec: SIMDTernarySpec {
        switch self {
        case .clamp: Self.clampSpec
        case .clampPropagating: Self.clampPropagatingSpec
        case .mix: Self.mixSpec
        case .smoothstep: Self.smoothstepSpec
        }
    }
}

// MARK: - Ternary Specs

extension SIMDTernaryOperation {
    private static let clampSpec = SIMDTernarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [(-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0), (.nan, -1.0, 1.0)],
        ieee754Spec: TernaryIEEE754Spec { SIMDExactReferenceOracles.clamp($0, min: $1, max: $2) }
    )

    private static let clampPropagatingSpec = SIMDTernarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [
            (-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0),
            (.nan, -1.0, 1.0), (0.0, .nan, 1.0), (0.0, -1.0, .nan)
        ],
        ieee754Spec: TernaryIEEE754Spec { SIMDExactReferenceOracles.clampPropagating($0, min: $1, max: $2) }
    )

    private static let mixSpec = SIMDTernarySpec(
        maxULP: 0,
        codomain: .unbounded,
        coldPathContract: .branchless,
        boundaryAnchors: [(1.0, 5.0, 0.0), (1.0, 5.0, 0.5), (1.0, 5.0, 1.0), (-10.0, 20.0, 0.25)],
        ieee754Spec: TernaryIEEE754Spec { SIMDExactReferenceOracles.mix($0, $1, t: $2) }
    )

    private static let smoothstepSpec = SIMDTernarySpec(
        maxULP: 0,
        codomain: .closed(0.0...1.0),
        coldPathContract: .branchless,
        boundaryAnchors: [(-1.0, 0.0, 1.0), (0.25, 0.0, 1.0), (0.5, 0.0, 1.0), (2.0, 0.0, 1.0)],
        ieee754Spec: TernaryIEEE754Spec { SIMDExactReferenceOracles.smoothstep($0, edge0: $1, edge1: $2) }
    )
}
