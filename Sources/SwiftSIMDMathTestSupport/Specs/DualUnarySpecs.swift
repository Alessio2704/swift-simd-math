// MARK: - Compile-Time Exhaustive Dual-Unary Operation Specs (Zero default: Branches)

extension SIMDDualUnaryOperation {
    public var spec: SIMDDualUnarySpec {
        switch self {
        case .sincos: Self.sincosSpec
        case .sincospi: Self.sincospiSpec
        }
    }
}

// MARK: - Dual-Unary Specs

extension SIMDDualUnaryOperation {
    private static let sincosSpec = SIMDDualUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: (first: .closed(-1.0...1.0), second: .closed(-1.0...1.0)),
        coldPathContract: SIMDUnaryOperation.sin.spec.coldPathContract,
        boundaryAnchors: SIMDUnaryOperation.sin.spec.boundaryAnchors,
        ieee754Spec: DualUnaryIEEE754Spec(
            combining: SIMDUnaryOperation.sin.spec.ieee754Spec,
            second: SIMDUnaryOperation.cos.spec.ieee754Spec
        )
    )

    private static let sincospiSpec = SIMDDualUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: (first: .closed(-1.0...1.0), second: .closed(-1.0...1.0)),
        coldPathContract: .branchless,
        boundaryAnchors: SIMDSharedSpecAnchors.piTrigAnchors,
        ieee754Spec: DualUnaryIEEE754Spec(
            combining: SIMDUnaryOperation.sinpi.spec.ieee754Spec,
            second: SIMDUnaryOperation.cospi.spec.ieee754Spec
        )
    )
}
