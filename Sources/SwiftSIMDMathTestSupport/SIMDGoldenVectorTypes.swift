// MARK: - Certified Exact Bit-Pattern Golden Vector Types

/// Shared contract satisfied by every arity's certified golden vector type.
public protocol SIMDGoldenVector: Sendable {
    var maxULP: UInt64 { get }
    var label: String { get }
}

/// A single unary mathematical test vector certified against the configured accuracy oracle (exact IEEE-754 Binary64 bit patterns).
public struct UnaryGoldenVector: SIMDGoldenVector {
    public let inputBits: UInt64
    public let expectedBits: UInt64
    public let maxULP: UInt64
    public let label: String

    public init(inputBits: UInt64, expectedBits: UInt64, maxULP: UInt64, label: String) {
        self.inputBits = inputBits
        self.expectedBits = expectedBits
        self.maxULP = maxULP
        self.label = label
    }

    public var input: Double { Double(bitPattern: inputBits) }
}

/// A single binary mathematical test vector certified against the configured accuracy oracle (exact IEEE-754 Binary64 bit patterns).
public struct BinaryGoldenVector: SIMDGoldenVector {
    public let firstInputBits: UInt64
    public let secondInputBits: UInt64
    public let expectedBits: UInt64
    public let maxULP: UInt64
    public let label: String

    public init(
        firstInputBits: UInt64,
        secondInputBits: UInt64,
        expectedBits: UInt64,
        maxULP: UInt64,
        label: String
    ) {
        self.firstInputBits = firstInputBits
        self.secondInputBits = secondInputBits
        self.expectedBits = expectedBits
        self.maxULP = maxULP
        self.label = label
    }

    public var firstInput: Double { Double(bitPattern: firstInputBits) }
    public var secondInput: Double { Double(bitPattern: secondInputBits) }
}

/// A single ternary mathematical test vector certified against exact IEEE-754 Binary64 bit patterns.
public struct TernaryGoldenVector: SIMDGoldenVector {
    public let firstInputBits: UInt64
    public let secondInputBits: UInt64
    public let thirdInputBits: UInt64
    public let expectedBits: UInt64
    public let maxULP: UInt64
    public let label: String

    public init(
        firstInputBits: UInt64,
        secondInputBits: UInt64,
        thirdInputBits: UInt64,
        expectedBits: UInt64,
        maxULP: UInt64,
        label: String
    ) {
        self.firstInputBits = firstInputBits
        self.secondInputBits = secondInputBits
        self.thirdInputBits = thirdInputBits
        self.expectedBits = expectedBits
        self.maxULP = maxULP
        self.label = label
    }

    public var firstInput: Double { Double(bitPattern: firstInputBits) }
    public var secondInput: Double { Double(bitPattern: secondInputBits) }
    public var thirdInput: Double { Double(bitPattern: thirdInputBits) }
}

/// A single dual-output unary test vector certified against the configured accuracy oracle.
public struct DualUnaryGoldenVector: SIMDGoldenVector {
    public let inputBits: UInt64
    public let expectedFirstBits: UInt64
    public let expectedSecondBits: UInt64
    public let maxULP: UInt64
    public let label: String

    public init(
        inputBits: UInt64,
        expectedFirstBits: UInt64,
        expectedSecondBits: UInt64,
        maxULP: UInt64,
        label: String
    ) {
        self.inputBits = inputBits
        self.expectedFirstBits = expectedFirstBits
        self.expectedSecondBits = expectedSecondBits
        self.maxULP = maxULP
        self.label = label
    }

    public var input: Double { Double(bitPattern: inputBits) }
}
