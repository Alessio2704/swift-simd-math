import SwiftSIMDMathTestSupport

struct DualOutput: Sendable {
    let first: Double
    let second: Double
}

// MARK: - Width-Generic Batch Evaluation Adapters

extension SIMDUnaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [Double]) -> [Double] {
        switch width {
        case .scalar: return [evaluate(inputs[0])]

        case .vector(.lanes2):
            let r = evaluate(SIMD2(inputs[0], inputs[1]))
            return [r[0], r[1]]

        case .vector(.lanes4):
            let r = evaluate(SIMD4(inputs[0], inputs[1], inputs[2], inputs[3]))
            return [r[0], r[1], r[2], r[3]]

        case .vector(.lanes8):
            let r = evaluate(SIMD8((0..<8).map { inputs[$0] }))
            return (0..<8).map { r[$0] }
        }
    }
}

extension SIMDBinaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [BinaryInput]) -> [Double] {
        switch width {
        case .scalar: return [evaluate(inputs[0].a, inputs[0].b)]

        case .vector(.lanes2):
            let r = evaluate(SIMD2(inputs[0].a, inputs[1].a), SIMD2(inputs[0].b, inputs[1].b))
            return [r[0], r[1]]

        case .vector(.lanes4):
            let r = evaluate(
                SIMD4(inputs[0].a, inputs[1].a, inputs[2].a, inputs[3].a),
                SIMD4(inputs[0].b, inputs[1].b, inputs[2].b, inputs[3].b))
            return [r[0], r[1], r[2], r[3]]

        case .vector(.lanes8):
            let r = evaluate(SIMD8((0..<8).map { inputs[$0].a }), SIMD8((0..<8).map { inputs[$0].b }))
            return (0..<8).map { r[$0] }
        }
    }
}

extension SIMDTernaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [TernaryInput]) -> [Double] {
        switch width {
        case .scalar: return [evaluate(inputs[0].x, inputs[0].lower, inputs[0].upper)]

        case .vector(.lanes2):
            let r = evaluate(
                SIMD2(inputs[0].x, inputs[1].x),
                SIMD2(inputs[0].lower, inputs[1].lower),
                SIMD2(inputs[0].upper, inputs[1].upper))
            return [r[0], r[1]]

        case .vector(.lanes4):
            let r = evaluate(
                SIMD4((0..<4).map { inputs[$0].x }),
                SIMD4((0..<4).map { inputs[$0].lower }),
                SIMD4((0..<4).map { inputs[$0].upper }))
            return [r[0], r[1], r[2], r[3]]

        case .vector(.lanes8):
            let r = evaluate(
                SIMD8((0..<8).map { inputs[$0].x }),
                SIMD8((0..<8).map { inputs[$0].lower }),
                SIMD8((0..<8).map { inputs[$0].upper }))
            return (0..<8).map { r[$0] }
        }
    }
}

extension SIMDDualUnaryOperation {
    func evaluateLanes(at width: SIMDEvaluationWidth, inputs: [Double]) -> [DualOutput] {
        switch width {
        case .scalar:
            let r = evaluate(inputs[0])
            return [DualOutput(first: r.first, second: r.second)]

        case .vector(.lanes2):
            let r = evaluate(SIMD2(inputs[0], inputs[1]))
            return [
                DualOutput(first: r.first[0], second: r.second[0]),
                DualOutput(first: r.first[1], second: r.second[1])
            ]

        case .vector(.lanes4):
            let r = evaluate(SIMD4(inputs[0], inputs[1], inputs[2], inputs[3]))
            return (0..<4).map { DualOutput(first: r.first[$0], second: r.second[$0]) }

        case .vector(.lanes8):
            let r = evaluate(SIMD8((0..<8).map { inputs[$0] }))
            return (0..<8).map { DualOutput(first: r.first[$0], second: r.second[$0]) }
        }
    }
}
