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
            domain: sinSpec.domain,
            codomain: (first: sinSpec.codomain, second: SIMDUnaryOperation.cos.spec.codomain),
            regimeContract: sinSpec.regimeContract,
            ieee754Spec: DualUnaryIEEE754Spec(
                combining: sinSpec.ieee754Spec,
                second: SIMDUnaryOperation.cos.spec.ieee754Spec
            ),
            invariantSpec: DualUnaryInvariantSpec(
                firstComponent: .sin,
                secondComponent: .cos,
                firstParity: .odd,
                secondParity: .even,
                pythagoreanSumIsOne: true
            )
        )
    }()

    private static let sincospiSpec: SIMDDualUnarySpec = {
        let sinpiSpec = SIMDUnaryOperation.sinpi.spec
        return SIMDDualUnarySpec(
            maxULP: sinpiSpec.maxULP,
            domain: sinpiSpec.domain,
            codomain: (first: sinpiSpec.codomain, second: SIMDUnaryOperation.cospi.spec.codomain),
            branchlessCutoffs: sinpiSpec.branchlessCutoffs,
            regimeContract: sinpiSpec.regimeContract,
            ieee754Spec: DualUnaryIEEE754Spec(
                combining: sinpiSpec.ieee754Spec,
                second: SIMDUnaryOperation.cospi.spec.ieee754Spec
            ),
            invariantSpec: DualUnaryInvariantSpec(
                firstComponent: .sinpi,
                secondComponent: .cospi,
                firstParity: .odd,
                secondParity: .even,
                pythagoreanSumIsOne: true
            )
        )
    }()
}
