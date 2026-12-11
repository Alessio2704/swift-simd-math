import SwiftSIMDMathTestSupport

// MARK: - Exhaustive Cross-Width Parity Helpers (Scalar Double + SIMD2 / SIMD4 / SIMD8)

extension MPFRAuditExecutor {
    package struct UnaryEvaluators {
        package let eval1: (Double) -> Double
        package let eval2: (SIMD2<Double>) -> SIMD2<Double>
        package let eval4: (SIMD4<Double>) -> SIMD4<Double>
        package let eval8: (SIMD8<Double>) -> SIMD8<Double>

        package init(
            eval1: @escaping (Double) -> Double,
            eval2: @escaping (SIMD2<Double>) -> SIMD2<Double>,
            eval4: @escaping (SIMD4<Double>) -> SIMD4<Double>,
            eval8: @escaping (SIMD8<Double>) -> SIMD8<Double>
        ) {
            self.eval1 = eval1
            self.eval2 = eval2
            self.eval4 = eval4
            self.eval8 = eval8
        }
    }

    struct BinaryEvaluators {
        let eval1: (Double, Double) -> Double
        let eval2: (SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
        let eval4: (SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
        let eval8: (SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    }

    struct TernaryEvaluators {
        let eval1: (Double, Double, Double) -> Double
        let eval2: (SIMD2<Double>, SIMD2<Double>, SIMD2<Double>) -> SIMD2<Double>
        let eval4: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>) -> SIMD4<Double>
        let eval8: (SIMD8<Double>, SIMD8<Double>, SIMD8<Double>) -> SIMD8<Double>
    }

    struct DualEvaluators {
        let eval1: (Double) -> (first: Double, second: Double)
        let eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>)
        let eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>)
        let eval8: (SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>)
    }

    private static func countLaneMismatches(_ lhs: SIMD8<Double>, _ rhs: SIMD8<Double>, lanes: Int) -> Int {
        var errors = 0
        for lane in 0..<lanes where !ieee754BitIdenticalOrBothNaN(lhs[lane], rhs[lane]) {
            errors += 1
        }
        return errors
    }

    private static func countDualLaneMismatches(
        f8: SIMD8<Double>,
        s8: SIMD8<Double>,
        candFirst: SIMD8<Double>,
        candSecond: SIMD8<Double>,
        lanes: Int
    ) -> Int {
        var errors = 0
        for lane in 0..<lanes {
            let ok =
                ieee754BitIdenticalOrBothNaN(f8[lane], candFirst[lane])
                && ieee754BitIdenticalOrBothNaN(s8[lane], candSecond[lane])
            if !ok { errors += 1 }
        }
        return errors
    }

    static func countUnaryCrossWidthErrors(
        v8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        evaluators: UnaryEvaluators
    ) -> Int {
        var errors = 0
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for lane in 0..<lanes where !ieee754BitIdenticalOrBothNaN(out8[lane], evaluators.eval1(v8[lane])) {
                    errors += 1
                }

            case .vector(.lanes2):
                let r2 = SIMD8<Double>(
                    lowHalf: SIMD4(
                        lowHalf: evaluators.eval2(v8.lowHalf.lowHalf),
                        highHalf: evaluators.eval2(v8.lowHalf.highHalf)),
                    highHalf: SIMD4(
                        lowHalf: evaluators.eval2(v8.highHalf.lowHalf),
                        highHalf: evaluators.eval2(v8.highHalf.highHalf))
                )
                errors += Self.countLaneMismatches(out8, r2, lanes: lanes)

            case .vector(.lanes4):
                let r4 = SIMD8<Double>(
                    lowHalf: evaluators.eval4(v8.lowHalf),
                    highHalf: evaluators.eval4(v8.highHalf)
                )
                errors += Self.countLaneMismatches(out8, r4, lanes: lanes)

            case .vector(.lanes8):
                break
            }
        }
        return errors
    }

    static func countBinaryCrossWidthErrors(
        va8: SIMD8<Double>,
        vb8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        evaluators: BinaryEvaluators
    ) -> Int {
        var errors = 0
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for lane in 0..<lanes
                where !ieee754BitIdenticalOrBothNaN(out8[lane], evaluators.eval1(va8[lane], vb8[lane])) {
                    errors += 1
                }

            case .vector(.lanes2):
                let r2 = SIMD8<Double>(
                    lowHalf: SIMD4(
                        lowHalf: evaluators.eval2(va8.lowHalf.lowHalf, vb8.lowHalf.lowHalf),
                        highHalf: evaluators.eval2(va8.lowHalf.highHalf, vb8.lowHalf.highHalf)),
                    highHalf: SIMD4(
                        lowHalf: evaluators.eval2(va8.highHalf.lowHalf, vb8.highHalf.lowHalf),
                        highHalf: evaluators.eval2(va8.highHalf.highHalf, vb8.highHalf.highHalf))
                )
                errors += Self.countLaneMismatches(out8, r2, lanes: lanes)

            case .vector(.lanes4):
                let r4 = SIMD8<Double>(
                    lowHalf: evaluators.eval4(va8.lowHalf, vb8.lowHalf),
                    highHalf: evaluators.eval4(va8.highHalf, vb8.highHalf)
                )
                errors += Self.countLaneMismatches(out8, r4, lanes: lanes)

            case .vector(.lanes8):
                break
            }
        }
        return errors
    }

    static func countTernaryCrossWidthErrors(
        vx8: SIMD8<Double>,
        vl8: SIMD8<Double>,
        vu8: SIMD8<Double>,
        out8: SIMD8<Double>,
        lanes: Int,
        evaluators: TernaryEvaluators
    ) -> Int {
        var errors = 0
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for lane in 0..<lanes
                where !ieee754BitIdenticalOrBothNaN(out8[lane], evaluators.eval1(vx8[lane], vl8[lane], vu8[lane])) {
                    errors += 1
                }

            case .vector(.lanes2):
                let r2 = SIMD8<Double>(
                    lowHalf: SIMD4(
                        lowHalf: evaluators.eval2(vx8.lowHalf.lowHalf, vl8.lowHalf.lowHalf, vu8.lowHalf.lowHalf),
                        highHalf: evaluators.eval2(vx8.lowHalf.highHalf, vl8.lowHalf.highHalf, vu8.lowHalf.highHalf)),
                    highHalf: SIMD4(
                        lowHalf: evaluators.eval2(vx8.highHalf.lowHalf, vl8.highHalf.lowHalf, vu8.highHalf.lowHalf),
                        highHalf: evaluators.eval2(vx8.highHalf.highHalf, vl8.highHalf.highHalf, vu8.highHalf.highHalf))
                )
                errors += Self.countLaneMismatches(out8, r2, lanes: lanes)

            case .vector(.lanes4):
                let r4 = SIMD8<Double>(
                    lowHalf: evaluators.eval4(vx8.lowHalf, vl8.lowHalf, vu8.lowHalf),
                    highHalf: evaluators.eval4(vx8.highHalf, vl8.highHalf, vu8.highHalf)
                )
                errors += Self.countLaneMismatches(out8, r4, lanes: lanes)

            case .vector(.lanes8):
                break
            }
        }
        return errors
    }

    static func countDualCrossWidthErrors(
        v8: SIMD8<Double>,
        f8: SIMD8<Double>,
        s8: SIMD8<Double>,
        lanes: Int,
        evaluators: DualEvaluators
    ) -> Int {
        var errors = 0
        for width in SIMDEvaluationWidth.allCases {
            switch width {
            case .scalar:
                for lane in 0..<lanes {
                    let pair = evaluators.eval1(v8[lane])
                    let ok =
                        ieee754BitIdenticalOrBothNaN(f8[lane], pair.first)
                        && ieee754BitIdenticalOrBothNaN(s8[lane], pair.second)
                    if !ok { errors += 1 }
                }

            case .vector(.lanes2):
                let candidate = Self.assembleDualFromLanes2(v8, eval2: evaluators.eval2)
                errors += Self.countDualLaneMismatches(
                    f8: f8, s8: s8, candFirst: candidate.first, candSecond: candidate.second, lanes: lanes)

            case .vector(.lanes4):
                let candidate = Self.assembleDualFromLanes4(v8, eval4: evaluators.eval4)
                errors += Self.countDualLaneMismatches(
                    f8: f8, s8: s8, candFirst: candidate.first, candSecond: candidate.second, lanes: lanes)

            case .vector(.lanes8):
                break
            }
        }
        return errors
    }

    private static func assembleDualFromLanes2(
        _ v8: SIMD8<Double>,
        eval2: (SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>)
    ) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let ll = eval2(v8.lowHalf.lowHalf)
        let lh = eval2(v8.lowHalf.highHalf)
        let hl = eval2(v8.highHalf.lowHalf)
        let hh = eval2(v8.highHalf.highHalf)
        return (
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.first, highHalf: lh.first),
                highHalf: SIMD4(lowHalf: hl.first, highHalf: hh.first)),
            SIMD8(
                lowHalf: SIMD4(lowHalf: ll.second, highHalf: lh.second),
                highHalf: SIMD4(lowHalf: hl.second, highHalf: hh.second))
        )
    }

    private static func assembleDualFromLanes4(
        _ v8: SIMD8<Double>,
        eval4: (SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>)
    ) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
        let lo = eval4(v8.lowHalf)
        let hi = eval4(v8.highHalf)
        return (SIMD8(lowHalf: lo.first, highHalf: hi.first), SIMD8(lowHalf: lo.second, highHalf: hi.second))
    }
}
