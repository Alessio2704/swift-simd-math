#if canImport(simd)
    import Foundation
    import SwiftSIMDMath
    public import SwiftSIMDMathTestSupport
    import simd

    extension SIMDBenchRunner {
        public static func runBinaryBenchmark(
            _ op: SIMDBinaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let b = minMaxB
            switch op {
            case .pow:
                let expV = powExp
                return runComparison(
                    label: op.rawValue, iters: 250_000, isQuick: isQuick, initV: powBase,
                    swift: { SIMDMath.pow($0, expV) }, apple: { simd.pow($0, expV) })

            case .atan2:
                return runComparison(
                    label: op.rawValue, iters: 500_000, isQuick: isQuick, initV: trigInput,
                    swift: { SIMDMath.atan2($0, b) }, apple: { simd.atan2($0, b) })

            case .hypot:
                return runComparison(
                    label: op.rawValue, iters: 1_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.hypot($0, b) }, apple: { simd.hypot($0, b) })

            case .min:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.min($0, b) }, apple: { appleMin($0, b) })

            case .max:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.max($0, b) }, apple: { appleMax($0, b) })

            case .minimum:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.minimum($0, b) }, apple: { appleMin($0, b) })

            case .maximum:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.maximum($0, b) }, apple: { appleMax($0, b) })

            case .step:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.step($0, edge: b) }, apple: { appleStep($0, edge: b) })
            }
        }

        public static func runTernaryBenchmark(
            _ op: SIMDTernaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            let lo = SIMD8<Double>(repeating: -3.0)
            let hi = SIMD8<Double>(repeating: 4.0)
            let t = unitTurns
            switch op {
            case .clamp:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.clamp($0, min: lo, max: hi) },
                    apple: { appleClamp($0, lo: lo, hi: hi) })

            case .clampPropagating:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.clampPropagating($0, min: lo, max: hi) },
                    apple: { appleClamp($0, lo: lo, hi: hi) })

            case .mix:
                return runComparison(
                    label: op.rawValue, iters: 5_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.mix($0, minMaxB, t: t) },
                    apple: { appleMix($0, minMaxB, t: t) })

            case .smoothstep:
                return runComparison(
                    label: op.rawValue, iters: 2_000_000, isQuick: isQuick, initV: expInput,
                    swift: { SIMDMath.smoothstep($0, edge0: lo, edge1: hi) },
                    apple: { appleSmoothstep($0, edge0: lo, edge1: hi) })
            }
        }

        public static func runDualUnaryBenchmark(
            _ op: SIMDDualUnaryOperation,
            isQuick: Bool = false
        ) -> SIMDBenchmarkOutcome {
            switch op {
            case .sincos:
                return runComparison(
                    label: op.rawValue, iters: 500_000, isQuick: isQuick, initV: trigInput,
                    maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincos(x)
                        return s + c
                    },
                    apple: { x in
                        let r = simd.sincos(x)
                        return r.sin + r.cos
                    })

            case .sincospi:
                return runComparison(
                    label: op.rawValue, iters: 500_000, isQuick: isQuick, initV: trigInput,
                    maxInitAbsTol: 1.0e-13,
                    swift: { x in
                        let (s, c) = SIMDMath.sincospi(x)
                        return s + c
                    },
                    apple: { x in
                        let r = simd.sincospi(x)
                        return r.sin + r.cos
                    })
            }
        }

        @inline(__always)
        private static func appleMin(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
        }

        @inline(__always)
        private static func appleMax(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
        }

        @inline(__always)
        private static func appleStep(_ x: SIMD8<Double>, edge: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.step(x.lowHalf, edge: edge.lowHalf),
                highHalf: simd.step(x.highHalf, edge: edge.highHalf)
            )
        }

        @inline(__always)
        private static func appleClamp(_ x: SIMD8<Double>, lo: SIMD8<Double>, hi: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.clamp(x.lowHalf, min: lo.lowHalf, max: hi.lowHalf),
                highHalf: simd.clamp(x.highHalf, min: lo.highHalf, max: hi.highHalf)
            )
        }

        @inline(__always)
        private static func appleMix(_ a: SIMD8<Double>, _ b: SIMD8<Double>, t: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.mix(a.lowHalf, b.lowHalf, t: t.lowHalf),
                highHalf: simd.mix(a.highHalf, b.highHalf, t: t.highHalf)
            )
        }

        @inline(__always)
        private static func appleSmoothstep(
            _ x: SIMD8<Double>,
            edge0: SIMD8<Double>,
            edge1: SIMD8<Double>
        ) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.smoothstep(x.lowHalf, edge0: edge0.lowHalf, edge1: edge1.lowHalf),
                highHalf: simd.smoothstep(x.highHalf, edge0: edge0.highHalf, edge1: edge1.highHalf)
            )
        }
    }
#endif
