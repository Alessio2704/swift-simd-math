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

// MARK: - Wrap-Padded Lane Batching Helpers

extension SIMDEvaluationWidth {
    /// Iterates `inputs` in fixed-width batches of `laneCount`, wrapping tail lanes modulo `inputs.count`.
    /// Returns immediately without invoking `body` when `inputs` is empty.
    public func forEachWrappedBatch<T>(
        of inputs: [T],
        body: (_ batch: [T], _ indices: [Int]) -> Void
    ) {
        let count = inputs.count
        guard count > 0 else { return }
        let lanes = laneCount
        for base in stride(from: 0, to: count, by: lanes) {
            let indices = (0..<lanes).map { lane in (base + lane) % count }
            let batch = indices.map { idx in inputs[idx] }
            body(batch, indices)
        }
    }

    /// Runs `forEachWrappedBatch(of:body:)` across every `SIMDEvaluationWidth.allCases`.
    /// Returns immediately without invoking `body` when `inputs` is empty.
    public static func forEachWrappedBatchAllWidths<T>(
        of inputs: [T],
        body: (_ width: Self, _ batch: [T], _ indices: [Int]) -> Void
    ) {
        guard !inputs.isEmpty else { return }
        for width in Self.allCases {
            width.forEachWrappedBatch(of: inputs) { batch, indices in
                body(width, batch, indices)
            }
        }
    }
}
