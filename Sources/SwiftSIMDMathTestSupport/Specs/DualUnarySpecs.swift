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
    private static let sincosSpec: SIMDDualUnarySpec = {
        let sinSpec = SIMDUnaryOperation.sin.spec
        return SIMDDualUnarySpec(
            maxULP: sinSpec.maxULP,
            regimeContract: sinSpec.regimeContract,
            ieee754Spec: DualUnaryIEEE754Spec(
                combining: sinSpec.ieee754Spec,
                second: SIMDUnaryOperation.cos.spec.ieee754Spec
            ),
            mathProperties: DualUnaryMathProperties(
                domain: sinSpec.mathProperties.domain,
                codomain: DualCodomain(
                    first: sinSpec.mathProperties.codomain,
                    second: SIMDUnaryOperation.cos.spec.mathProperties.codomain
                ),
                laws: [
                    .dualComponentConsistency(first: .sin, second: .cos),
                    .pythagoreanIdentity()
                ]
            )
        )
    }()

    private static let sincospiSpec: SIMDDualUnarySpec = {
        let sinpiSpec = SIMDUnaryOperation.sinpi.spec
        return SIMDDualUnarySpec(
            maxULP: sinpiSpec.maxULP,
            branchlessCutoffs: sinpiSpec.branchlessCutoffs,
            regimeContract: sinpiSpec.regimeContract,
            ieee754Spec: DualUnaryIEEE754Spec(
                combining: sinpiSpec.ieee754Spec,
                second: SIMDUnaryOperation.cospi.spec.ieee754Spec
            ),
            mathProperties: DualUnaryMathProperties(
                domain: sinpiSpec.mathProperties.domain,
                codomain: DualCodomain(
                    first: sinpiSpec.mathProperties.codomain,
                    second: SIMDUnaryOperation.cospi.spec.mathProperties.codomain
                ),
                laws: [
                    .dualComponentConsistency(first: .sinpi, second: .cospi),
                    .pythagoreanIdentity()
                ]
            )
        )
    }()
}
