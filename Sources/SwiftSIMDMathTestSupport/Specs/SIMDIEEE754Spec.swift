public import _SIMDTesting

// MARK: - Generic IEEE-754 Spec Container

/// Generic IEEE-754 special-value expectation rule parameterized by input and expected-result types.
/// Probe inputs are derived lazily from the operation's single-source-of-truth `mathProperties.domain`.
public struct SIMDIEEE754Spec<Input: Sendable, Expected: IEEE754Expectation>: Sendable {
    public let expectation: @Sendable (Input) -> Expected

    public init(_ expectation: @escaping @Sendable (Input) -> Expected) {
        self.expectation = expectation
    }

    /// Materializes the IEEE-754 class matrix for `domain` using its `ieee754ProbeInputs`.
    public func classMatrixCases<Domain: SIMDDomainContract>(
        for domain: Domain
    ) -> [(Input, Expected)] where Domain.Input == Input {
        domain.ieee754ProbeInputs.map { ($0, expectation($0)) }
    }
}

public typealias UnaryIEEE754Spec = SIMDIEEE754Spec<Double, ExpectedIEEE754Result>
public typealias BinaryIEEE754Spec = SIMDIEEE754Spec<BinaryInput, ExpectedIEEE754Result>
public typealias TernaryIEEE754Spec = SIMDIEEE754Spec<TernaryInput, ExpectedIEEE754Result>
public typealias DualUnaryIEEE754Spec = SIMDIEEE754Spec<Double, DualExpectedIEEE754Result>

extension SIMDIEEE754Spec where Input == Double, Expected == ExpectedIEEE754Result {
    /// Derives an exact (`0`-ULP) IEEE-754 rule from a closed-form reference oracle.
    public init(oracle: @escaping @Sendable (Double) -> Double) {
        self.init { x in ExpectedIEEE754Result.fromOracle(oracle(x), maxULP: 0) }
    }
}

extension SIMDIEEE754Spec where Input == BinaryInput, Expected == ExpectedIEEE754Result {
    public init(_ expectation: @escaping @Sendable (Double, Double) -> ExpectedIEEE754Result) {
        self.init { input in expectation(input.a, input.b) }
    }

    /// Derives an exact (`0`-ULP) IEEE-754 rule from a closed-form reference oracle.
    public init(oracle: @escaping @Sendable (Double, Double) -> Double) {
        self.init { a, b in ExpectedIEEE754Result.fromOracle(oracle(a, b), maxULP: 0) }
    }
}

extension SIMDIEEE754Spec where Input == TernaryInput, Expected == ExpectedIEEE754Result {
    public init(_ expectation: @escaping @Sendable (Double, Double, Double) -> ExpectedIEEE754Result) {
        self.init { input in expectation(input.a, input.b, input.c) }
    }

    /// Derives an exact (`0`-ULP) IEEE-754 rule from a closed-form reference oracle.
    public init(oracle: @escaping @Sendable (Double, Double, Double) -> Double) {
        self.init { a, b, c in ExpectedIEEE754Result.fromOracle(oracle(a, b, c), maxULP: 0) }
    }
}

extension SIMDIEEE754Spec where Input == Double, Expected == DualExpectedIEEE754Result {
    public init(combining first: UnaryIEEE754Spec, second: UnaryIEEE754Spec) {
        self.init { x in
            DualExpectedIEEE754Result(first: first.expectation(x), second: second.expectation(x))
        }
    }
}
