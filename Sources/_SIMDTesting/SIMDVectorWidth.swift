// MARK: - SIMD Vector Lane & Evaluation Width Catalog

/// Exhaustive catalog of IEEE-754 Binary64 SIMD vector lane widths.
///
/// Adding a new lane width (for example, `lanes16`) triggers compile-time exhaustive `switch`
/// errors across downstream test harnesses and certification tools.
public enum SIMDVectorWidth: Int, CaseIterable, Sendable {
    case lanes2 = 2
    case lanes4 = 4
    case lanes8 = 8

    /// Number of IEEE-754 Binary64 lanes in this vector width.
    public var laneCount: Int { rawValue }

    /// Exact Swift type spelling for this vector width.
    public var swiftTypeName: String {
        switch self {
        case .lanes2: "SIMD2<Double>"
        case .lanes4: "SIMD4<Double>"
        case .lanes8: "SIMD8<Double>"
        }
    }
}

/// Exhaustive catalog of evaluation widths combining scalar `Double` with every `SIMDVectorWidth`.
public enum SIMDEvaluationWidth: CaseIterable, Hashable, Sendable {
    case scalar
    case vector(SIMDVectorWidth)

    public static let allCases: [Self] = [.scalar] + SIMDVectorWidth.allCases.map(Self.vector)

    /// Number of IEEE-754 Binary64 lanes in this evaluation width.
    public var laneCount: Int {
        switch self {
        case .scalar: 1
        case .vector(let width): width.laneCount
        }
    }

    /// Exact Swift type spelling for this evaluation width.
    public var swiftTypeName: String {
        switch self {
        case .scalar: "Double"
        case .vector(let width): width.swiftTypeName
        }
    }
}
