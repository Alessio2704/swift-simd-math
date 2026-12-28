import Foundation
import SwiftSIMDMath
import _SIMDTesting

// MARK: - Compile-Time Exhaustive Binary Operation Specs (Zero default: Branches)

extension SIMDBinaryOperation {
    public var spec: SIMDBinarySpec {
        switch self {
        case .pow: Self.powSpec
        case .atan2: Self.atan2Spec
        case .hypot: Self.hypotSpec
        case .min: Self.minSpec
        case .max: Self.maxSpec
        case .step: Self.stepSpec
        }
    }
}

// MARK: - Binary Specs

extension SIMDBinaryOperation {
    private static let powSpec = SIMDBinarySpec(
        maxULP: 2,
        domains: (.powerOperand, .powerOperand),
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            SIMDRegime(
                "powColdBase(x <= 0 or subnormal)",
                sample: { rng in
                    if (rng.nextUInt64() & 1) == 0 {
                        let base = -(0.05 + rng.nextUnitDouble() * 49.0)
                        let k = Int(rng.nextUInt64() % 9) - 4
                        return (base, Double(k == 0 ? 1 : k))
                    }
                    let sub = rng.nextFiniteDouble(exponent: -1023 - Int(rng.nextUInt64() % 50))
                    return (sub, 0.1 + rng.nextUnitDouble() * 0.4)
                },
                matches: { x, _ in x <= 0.0 || x < Double.leastNormalMagnitude }
            ),
            SIMDRegime(
                "powColdScale(|y*log2(x)| >= 1021)",
                cutoffs: [[], [.symmetric(PowConstants.exp2FastBound)]],
                sample: { rng in
                    let base = 0.05 + rng.nextUnitDouble() * 0.4
                    let span = -(PowConstants.exp2UnderflowLimit.value + PowConstants.exp2FastBound.value)
                    let target = PowConstants.exp2FastBound.value + rng.nextUnitDouble() * span
                    return (base, target / (-Foundation.log2(base)))
                },
                matches: { x, y in
                    x > 0.0 && Swift.abs(y * SIMDMath.log2(x)) >= PowConstants.exp2FastBound.value
                }
            )
        ]),
        ieee754Spec: BinaryIEEE754Spec(
            domains: (.powerOperand, .powerOperand),
            expectation: Self.powExpectation
        )
    )

    private static let atan2Spec = SIMDBinarySpec(
        maxULP: 2,
        domains: (.allFinite, .allFinite),
        codomain: .closed((-Double.pi)...Double.pi),
        kernelCutoffs: (
            [.symmetric(InverseTrigConstants.atan2ScaleUpBound), .symmetric(InverseTrigConstants.atan2ScaleDownBound)],
            [.symmetric(InverseTrigConstants.atan2ScaleUpBound), .symmetric(InverseTrigConstants.atan2ScaleDownBound)]
        ),
        coldPathContract: .nonFiniteOrOverflowOnly,
        ieee754Spec: BinaryIEEE754Spec(domains: (.allFinite, .allFinite), expectation: Self.atan2Expectation)
    )

    private static let hypotSpec = SIMDBinarySpec(
        maxULP: 1,
        domains: (.allFinite, .allFinite),
        codomain: .nonNegative,
        coldPathContract: .finiteRegimes(cold: [
            .maxAbsBelow(RootHypotConstants.hypotMinSafe, name: "hypotColdSmall(max < 2^-450)"),
            .maxAbsAtLeast(RootHypotConstants.hypotMaxSafe, name: "hypotColdLarge(max >= 2^500)")
        ]),
        ieee754Spec: BinaryIEEE754Spec(domains: (.allFinite, .allFinite), expectation: Self.hypotExpectation)
    )

    private static let minSpec = SIMDBinarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        domains: (.allFinite, .allFinite),
        codomain: .unbounded,
        coldPathContract: .branchless,
        ieee754Spec: Self.minMaxIEEE754Spec(oracle: SIMDExactReferenceOracles.ieeeMinimum)
    )

    private static let maxSpec = SIMDBinarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        domains: (.allFinite, .allFinite),
        codomain: .unbounded,
        coldPathContract: .branchless,
        ieee754Spec: Self.minMaxIEEE754Spec(oracle: SIMDExactReferenceOracles.ieeeMaximum)
    )

    private static let stepSpec = SIMDBinarySpec(
        maxULP: 0,
        hardwareComplexity: .hardwareTrivial,
        qualityBaseline: .exactIEEE754,
        performanceBaselineFamily: .hardwareIntrinsic,
        domains: (.allFinite, .allFinite),
        codomain: .discreteSet([0.0, 1.0]),
        coldPathContract: .branchless,
        ieee754Spec: BinaryIEEE754Spec(domains: (.allFinite, .allFinite), oracle: SIMDExactReferenceOracles.step)
    )
}

// MARK: - Binary IEEE-754 Special-Value Expectations

extension SIMDBinaryOperation {
    private static func minMaxIEEE754Spec(oracle: (Double, Double) -> Double) -> BinaryIEEE754Spec {
        BinaryIEEE754Spec(domains: (.allFinite, .allFinite)) { a, b in
            let ref = oracle(a, b)
            #if !arch(arm64)
                // LLVM's x86_64 lowering of `llvm.minimum`/`llvm.maximum` can pass through unquieted `sNaN`.
                if ref.isNaN, a.isSignalingNaN || b.isSignalingNaN { return .anyNaN }
            #endif
            return ExpectedIEEE754Result.fromOracle(ref, maxULP: 0)
        }
    }

    private static func isOddInteger(_ v: Double) -> Bool {
        guard v.isFinite else { return false }
        let half = v * 0.5
        return v == v.rounded(.down) && half != half.rounded(.down)
    }

    private static func isInteger(_ v: Double) -> Bool {
        v.isFinite && v == v.rounded(.down)
    }

    private static func powExpectation(_ x: Double, _ y: Double) -> ExpectedIEEE754Result {
        if x.isSignalingNaN || y.isSignalingNaN { return .nan }
        if y == 0.0 || x == 1.0 { return .exact(1.0) }
        if x.isNaN || y.isNaN { return .nan }
        if x == -1.0, y.isInfinite { return .exact(1.0) }
        if let special = Self.powInfinityOrZeroExpectation(x, y) { return special }
        let yIsInt = Self.isInteger(y)
        let yIsOddInt = Self.isOddInteger(y)
        if x < 0.0, !yIsInt { return .nan }
        return Self.powExtremeMagnitudeExpectation(x, y, isNegSign: x < 0.0 && yIsOddInt)
    }

    private static func powInfinityOrZeroExpectation(_ x: Double, _ y: Double) -> ExpectedIEEE754Result? {
        let yIsOddInt = Self.isOddInteger(y)
        if y == .infinity {
            if Swift.abs(x) == 1.0 { return .exact(1.0) }
            return Swift.abs(x) > 1.0 ? .positiveInfinity : .positiveZero
        }
        if y == -.infinity {
            if Swift.abs(x) == 1.0 { return .exact(1.0) }
            return Swift.abs(x) < 1.0 ? .positiveInfinity : .positiveZero
        }
        if x == 0.0 {
            let negSign = x.sign == .minus && yIsOddInt
            if y < 0.0 { return negSign ? .negativeInfinity : .positiveInfinity }
            return negSign ? .negativeZero : .positiveZero
        }
        if x.isInfinite {
            let negSign = x < 0.0 && yIsOddInt
            if y < 0.0 { return negSign ? .negativeZero : .positiveZero }
            return negSign ? .negativeInfinity : .positiveInfinity
        }
        return nil
    }

    private static func powExtremeMagnitudeExpectation(
        _ x: Double,
        _ y: Double,
        isNegSign: Bool
    ) -> ExpectedIEEE754Result {
        let ax = Swift.abs(x)
        let zero: ExpectedIEEE754Result = isNegSign ? .negativeZero : .positiveZero
        let inf: ExpectedIEEE754Result = isNegSign ? .negativeInfinity : .positiveInfinity
        if y >= 1.0e100 {
            if ax == 1.0 { return .exact(1.0) }
            return ax > 1.0 ? inf : zero
        }
        if y <= -1.0e100 {
            if ax == 1.0 { return .exact(1.0) }
            return ax < 1.0 ? inf : zero
        }
        if ax >= 1.0e100 {
            if y > 1.0 { return inf }
            if y < -1.0 { return zero }
        }
        if x.isSubnormal {
            if y > 1.0 { return zero }
            if y <= -1.0 { return inf }
        }
        return .anyFinite
    }

    private static func atan2Expectation(_ y: Double, _ x: Double) -> ExpectedIEEE754Result {
        if y.isNaN || x.isNaN { return .nan }
        if y == 0.0 {
            if x.sign == .minus {
                return y.sign == .minus ? .finite(-Double.pi, maxULP: 1) : .finite(Double.pi, maxULP: 1)
            }
            return y.sign == .minus ? .negativeZero : .positiveZero
        }
        if x == 0.0 {
            return y < 0.0 ? .finite(-Double.pi * 0.5, maxULP: 1) : .finite(Double.pi * 0.5, maxULP: 1)
        }
        if y.isInfinite, x.isInfinite {
            let base = x > 0.0 ? Double.pi * 0.25 : 3.0 * Double.pi * 0.25
            return .finite(y < 0.0 ? -base : base, maxULP: 1)
        }
        if y.isInfinite {
            return y < 0.0 ? .finite(-Double.pi * 0.5, maxULP: 1) : .finite(Double.pi * 0.5, maxULP: 1)
        }
        if x.isInfinite {
            if x > 0.0 { return y < 0.0 ? .negativeZero : .positiveZero }
            return y < 0.0 ? .finite(-Double.pi, maxULP: 1) : .finite(Double.pi, maxULP: 1)
        }
        return .anyFinite
    }

    private static func hypotExpectation(_ a: Double, _ b: Double) -> ExpectedIEEE754Result {
        if a.isSignalingNaN || b.isSignalingNaN { return .nan }
        if a.isInfinite || b.isInfinite { return .positiveInfinity }
        if a.isNaN || b.isNaN { return .nan }
        if a == 0.0, b == 0.0 { return .positiveZero }
        return .anyFinite
    }
}
