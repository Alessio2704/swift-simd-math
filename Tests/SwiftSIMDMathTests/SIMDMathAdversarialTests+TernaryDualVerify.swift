import Foundation
import SwiftSIMDMathTestSupport
import Testing

extension SIMDMathAdversarialTests {
    @discardableResult
    func verifyTernaryAllWidths(
        _ op: SIMDTernaryOperation,
        triplets: [TernaryInput],
        oracle: (Double, Double, Double) -> Double,
        maxULP: UInt64,
        checkIdempotenceAndBounds: Bool
    ) -> Set<SIMDVectorWidth> {
        guard !triplets.isEmpty else { return [] }
        var coveredWidths: Set<SIMDVectorWidth> = []
        let count = triplets.count
        for base in stride(from: 0, to: count, by: 8) {
            let vx8 = SIMD8((0..<8).map { triplets[(base + $0) % count].x })
            let vl8 = SIMD8((0..<8).map { triplets[(base + $0) % count].lower })
            let vu8 = SIMD8((0..<8).map { triplets[(base + $0) % count].upper })
            let out8 = op.evaluate(vx8, vl8, vu8)
            for width in SIMDVectorWidth.allCases {
                coveredWidths.insert(width)
                switch width {
                case .lanes2:
                    let r2 = SIMD8<Double>(
                        lowHalf: SIMD4(
                            lowHalf: op.evaluate(vx8.lowHalf.lowHalf, vl8.lowHalf.lowHalf, vu8.lowHalf.lowHalf),
                            highHalf: op.evaluate(vx8.lowHalf.highHalf, vl8.lowHalf.highHalf, vu8.lowHalf.highHalf)),
                        highHalf: SIMD4(
                            lowHalf: op.evaluate(vx8.highHalf.lowHalf, vl8.highHalf.lowHalf, vu8.highHalf.lowHalf),
                            highHalf: op.evaluate(vx8.highHalf.highHalf, vl8.highHalf.highHalf, vu8.highHalf.highHalf))
                    )
                    for lane in 0..<8 {
                        #expect(
                            Self.bitIdenticalOrBothNaN(r2[lane], out8[lane]),
                            "\(op) SIMD2/SIMD8 mismatch at (\(vx8[lane]), \(vl8[lane]), \(vu8[lane]))")
                    }

                case .lanes4:
                    let r4 = SIMD8<Double>(
                        lowHalf: op.evaluate(vx8.lowHalf, vl8.lowHalf, vu8.lowHalf),
                        highHalf: op.evaluate(vx8.highHalf, vl8.highHalf, vu8.highHalf)
                    )
                    for lane in 0..<8 {
                        #expect(
                            Self.bitIdenticalOrBothNaN(r4[lane], out8[lane]),
                            "\(op) SIMD4/SIMD8 mismatch at (\(vx8[lane]), \(vl8[lane]), \(vu8[lane]))")
                    }

                case .lanes8:
                    let idem8 = checkIdempotenceAndBounds ? op.evaluate(out8, vl8, vu8) : out8
                    for lane in 0..<8 {
                        let ref = oracle(vx8[lane], vl8[lane], vu8[lane])
                        #expect(ExpectedIEEE754Result.fromOracle(ref, maxULP: maxULP).matches(out8[lane]))
                        if checkIdempotenceAndBounds {
                            #expect(idem8[lane] == out8[lane], "\(op) idempotence failed")
                            if vl8[lane] <= vu8[lane] {
                                #expect(out8[lane] >= vl8[lane] && out8[lane] <= vu8[lane], "\(op) bounds failed")
                            }
                        }
                    }
                }
            }
        }
        return coveredWidths
    }

    @discardableResult
    func verifyDualAllWidths(
        _ op: SIMDDualUnaryOperation,
        inputs: [Double],
        oracle: (Double) -> DualScalar,
        maxULP: UInt64,
        checkPythagorean: Bool,
        checkParity: Bool
    ) -> Set<SIMDVectorWidth> {
        guard !inputs.isEmpty else { return [] }
        var coveredWidths: Set<SIMDVectorWidth> = []
        let count = inputs.count
        for base in stride(from: 0, to: count, by: 8) {
            let v8 = SIMD8((0..<8).map { inputs[(base + $0) % count] })
            let (first8, second8) = op.evaluate(v8)
            for width in SIMDVectorWidth.allCases {
                coveredWidths.insert(width)
                switch width {
                case .lanes2:
                    let (f2, s2) = Self.assembleDual2(op, v8: v8)
                    for lane in 0..<8 {
                        #expect(Self.bitIdenticalOrBothNaN(f2[lane], first8[lane]), "\(op).first SIMD2/SIMD8 mismatch")
                        #expect(
                            Self.bitIdenticalOrBothNaN(s2[lane], second8[lane]), "\(op).second SIMD2/SIMD8 mismatch")
                    }

                case .lanes4:
                    let lo = op.evaluate(v8.lowHalf)
                    let hi = op.evaluate(v8.highHalf)
                    let f4 = SIMD8<Double>(lowHalf: lo.first, highHalf: hi.first)
                    let s4 = SIMD8<Double>(lowHalf: lo.second, highHalf: hi.second)
                    for lane in 0..<8 {
                        #expect(Self.bitIdenticalOrBothNaN(f4[lane], first8[lane]), "\(op).first SIMD4/SIMD8 mismatch")
                        #expect(
                            Self.bitIdenticalOrBothNaN(s4[lane], second8[lane]), "\(op).second SIMD4/SIMD8 mismatch")
                    }

                case .lanes8:
                    let (negFirst8, negSecond8) = checkParity ? op.evaluate(-v8) : (first8, second8)
                    for lane in 0..<8 {
                        let ref = oracle(v8[lane])
                        let expFirst = ExpectedIEEE754Result.fromOracle(ref.first, maxULP: maxULP)
                        let expSecond = ExpectedIEEE754Result.fromOracle(ref.second, maxULP: maxULP)
                        #expect(
                            expFirst.matches(first8[lane]),
                            "\(op).first(\(v8[lane])) -> \(first8[lane]) exp \(ref.first)")
                        #expect(
                            expSecond.matches(second8[lane]),
                            "\(op).second(\(v8[lane])) -> \(second8[lane]) exp \(ref.second)")
                        if checkPythagorean {
                            let norm2 = first8[lane] * first8[lane] + second8[lane] * second8[lane]
                            #expect(ieee754ULPDistance(norm2, 1.0) <= 4, "\(op) norm2=\(norm2) at x=\(v8[lane])")
                        }
                        if checkParity {
                            #expect(negFirst8[lane] == -first8[lane], "\(op) first odd parity failed at x=\(v8[lane])")
                            #expect(
                                negSecond8[lane] == second8[lane], "\(op) second even parity failed at x=\(v8[lane])")
                        }
                    }
                }
            }
        }
        return coveredWidths
    }

    private static func assembleDual2(
        _ op: SIMDDualUnaryOperation,
        v8: SIMD8<Double>
    ) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let ll = op.evaluate(v8.lowHalf.lowHalf)
        let lh = op.evaluate(v8.lowHalf.highHalf)
        let hl = op.evaluate(v8.highHalf.lowHalf)
        let hh = op.evaluate(v8.highHalf.highHalf)
        return (
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.first, highHalf: lh.first),
                highHalf: SIMD4(lowHalf: hl.first, highHalf: hh.first)),
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.second, highHalf: lh.second),
                highHalf: SIMD4(lowHalf: hl.second, highHalf: hh.second))
        )
    }

    private static func bitIdenticalOrBothNaN(_ lhs: Double, _ rhs: Double) -> Bool {
        (lhs.isNaN && rhs.isNaN) || lhs.bitPattern == rhs.bitPattern
    }
}
