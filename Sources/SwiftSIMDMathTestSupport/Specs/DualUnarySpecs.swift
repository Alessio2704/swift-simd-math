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
        ieee754Spec: DualUnaryIEEE754Spec { cls in
            DualExpectedResult(
                first: SIMDUnaryOperation.sin.spec.ieee754Spec.classExpectation(cls),
                second: SIMDUnaryOperation.cos.spec.ieee754Spec.classExpectation(cls)
            )
        }
    )

    private static let sincospiSpec = SIMDDualUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: (first: .closed(-1.0...1.0), second: .closed(-1.0...1.0)),
        coldPathContract: .finiteRegimes(cold: [
            .init("sincospiCold(|x| >= 2^50)", anchors: SIMDSharedSpecAnchors.piTrigCold50Anchors) { x in
                Swift.abs(x) >= 0x1.0p50
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.piTrigFast50Anchors,
        ieee754Spec: DualUnaryIEEE754Spec { cls in
            DualExpectedResult(
                first: SIMDUnaryOperation.sinpi.spec.ieee754Spec.classExpectation(cls),
                second: SIMDUnaryOperation.cospi.spec.ieee754Spec.classExpectation(cls)
            )
        }
    )
}
