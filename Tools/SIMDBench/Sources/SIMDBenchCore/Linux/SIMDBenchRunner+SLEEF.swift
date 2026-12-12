#if os(Linux)
    import CSLEEFBridge
    import SwiftSIMDMathTestSupport

    extension SIMDBenchRunner {
        static func makeUnaryRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDUnaryOperation, table: [V]
        ) -> SIMDBenchRefPlan<V> {
            let flat = V.flatten(table)
            func ref(
                baseline: SIMDBaselineKind = .sleef,
                _ cb: @escaping (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void
            ) -> SIMDBenchRefPlan<V> {
                Self.sleefUnaryRefPlan(baseline: baseline, flat: flat, cLoop: cb, as: V.self)
            }
            return switch op {
            case .exp: ref(sleef_bench_buf_exp)
            case .exp2: ref(sleef_bench_buf_exp2)
            case .exp10: ref(sleef_bench_buf_exp10)
            case .expm1: ref(sleef_bench_buf_expm1)
            case .log: ref(sleef_bench_buf_log)
            case .log2: ref(sleef_bench_buf_log2)
            case .log10: ref(sleef_bench_buf_log10)
            case .log1p: ref(sleef_bench_buf_log1p)
            case .sin: ref(sleef_bench_buf_sin)
            case .cos: ref(sleef_bench_buf_cos)
            case .tan: ref(sleef_bench_buf_tan)
            case .asin: ref(sleef_bench_buf_asin)
            case .acos: ref(sleef_bench_buf_acos)
            case .atan: ref(sleef_bench_buf_atan)
            case .sinpi: ref(sleef_bench_buf_sinpi)
            case .cospi: ref(sleef_bench_buf_cospi)
            case .tanpi: ref(sleef_bench_buf_tanpi)
            case .abs: ref(sleef_bench_buf_abs)
            case .cbrt: ref(sleef_bench_buf_cbrt)
            case .sign: ref(baseline: .neon, sleef_bench_buf_sign)
            case .fract: ref(baseline: .neon, sleef_bench_buf_fract)
            case .sinh: ref(sleef_bench_buf_sinh)
            case .cosh: ref(sleef_bench_buf_cosh)
            case .tanh: ref(sleef_bench_buf_tanh)
            case .asinh: ref(sleef_bench_buf_asinh)
            case .acosh: ref(sleef_bench_buf_acosh)
            case .atanh: ref(sleef_bench_buf_atanh)
            case .erf: ref(sleef_bench_buf_erf)
            case .erfc: ref(sleef_bench_buf_erfc)
            case .tgamma: ref(sleef_bench_buf_tgamma)
            case .lgamma: ref(sleef_bench_buf_lgamma)
            }
        }

        static func makeDualRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDDualUnaryOperation, table: [V]
        ) -> SIMDBenchDualRefPlan<V> {
            let flat = V.flatten(table)
            return switch op {
            case .sincos:
                Self.sleefDualUnaryRefPlan(flat: flat, cLoop: sleef_bench_buf_sincos, as: V.self)

            case .sincospi:
                Self.sleefDualUnaryRefPlan(flat: flat, cLoop: sleef_bench_buf_sincospi, as: V.self)
            }
        }

        static func makeBinaryRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDBinaryOperation, aTable: [V], bTable: [V]
        ) -> SIMDBenchRefPlan<V> {
            let aFlat = V.flatten(aTable)
            let bFlat = V.flatten(bTable)
            func ref(
                baseline: SIMDBaselineKind = .sleef,
                _ cb:
                    @escaping (
                        Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                    ) -> Void
            ) -> SIMDBenchRefPlan<V> {
                Self.sleefBinaryRefPlan(baseline: baseline, aFlat: aFlat, bFlat: bFlat, cLoop: cb, as: V.self)
            }
            return switch op {
            case .pow: ref(sleef_bench_buf_pow)
            case .atan2: ref(sleef_bench_buf_atan2)
            case .hypot: ref(sleef_bench_buf_hypot)
            case .min: ref(sleef_bench_buf_min)
            case .max: ref(sleef_bench_buf_max)
            case .minimum: ref(baseline: .neon, sleef_bench_buf_minimum)
            case .maximum: ref(baseline: .neon, sleef_bench_buf_maximum)
            case .step: ref(baseline: .neon, sleef_bench_buf_step)
            }
        }

        static func makeTernaryRefPlan<V: SIMDBenchDoubleVector>(
            _ op: SIMDTernaryOperation, aTable: [V], bTable: [V], cTable: [V]
        ) -> SIMDBenchRefPlan<V> {
            let aFlat = V.flatten(aTable)
            let bFlat = V.flatten(bTable)
            let cFlat = V.flatten(cTable)
            func ref(
                _ cb:
                    @escaping (
                        Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                        UnsafeMutablePointer<Double>
                    ) -> Void
            ) -> SIMDBenchRefPlan<V> {
                Self.sleefTernaryRefPlan(aFlat: aFlat, bFlat: bFlat, cFlat: cFlat, cLoop: cb, as: V.self)
            }
            return switch op {
            case .clamp: ref(sleef_bench_buf_clamp)
            case .clampPropagating: ref(sleef_bench_buf_clampPropagating)
            case .mix: ref(sleef_bench_buf_mix)
            case .smoothstep: ref(sleef_bench_buf_smoothstep)
            }
        }

        private static func sleefUnaryRefPlan<V: SIMDBenchDoubleVector>(
            baseline: SIMDBaselineKind,
            flat: [Double],
            cLoop: @escaping (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> SIMDBenchRefPlan<V> {
            let lanes = V.benchWidth.laneCount
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let refInit = Self.measureCBuf(lanes: lanes, iters: 1, mask: mask, flat: flat, cLoop: cLoop, as: V.self).0
            return SIMDBenchRefPlan(
                baseline: baseline,
                refInit: refInit
            ) { iters in
                Self.measureCBuf(lanes: lanes, iters: iters, mask: mask, flat: flat, cLoop: cLoop, as: V.self)
            }
        }

        private static func sleefBinaryRefPlan<V: SIMDBenchDoubleVector>(
            baseline: SIMDBaselineKind,
            aFlat: [Double],
            bFlat: [Double],
            cLoop:
                @escaping (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>
                ) -> Void,
            as _: V.Type
        ) -> SIMDBenchRefPlan<V> {
            let lanes = V.benchWidth.laneCount
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let refInit = Self.measureCBufBinary(
                lanes: lanes, iters: 1, mask: mask, aFlat: aFlat, bFlat: bFlat, cLoop: cLoop, as: V.self
            ).0
            return SIMDBenchRefPlan(
                baseline: baseline,
                refInit: refInit
            ) { iters in
                Self.measureCBufBinary(
                    lanes: lanes, iters: iters, mask: mask, aFlat: aFlat, bFlat: bFlat, cLoop: cLoop, as: V.self
                )
            }
        }

        private static func sleefTernaryRefPlan<V: SIMDBenchDoubleVector>(
            aFlat: [Double],
            bFlat: [Double],
            cFlat: [Double],
            cLoop:
                @escaping (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
            as _: V.Type
        ) -> SIMDBenchRefPlan<V> {
            let lanes = V.benchWidth.laneCount
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let refInit = Self.measureCBufTernary(
                lanes: lanes, iters: 1, mask: mask, aFlat: aFlat, bFlat: bFlat, cFlat: cFlat, cLoop: cLoop, as: V.self
            ).0
            return SIMDBenchRefPlan(
                baseline: .neon,
                refInit: refInit
            ) { iters in
                Self.measureCBufTernary(
                    lanes: lanes, iters: iters, mask: mask,
                    aFlat: aFlat, bFlat: bFlat, cFlat: cFlat, cLoop: cLoop, as: V.self
                )
            }
        }

        private static func sleefDualUnaryRefPlan<V: SIMDBenchDoubleVector>(
            flat: [Double],
            cLoop:
                @escaping (
                    Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>,
                    UnsafeMutablePointer<Double>
                ) -> Void,
            as _: V.Type
        ) -> SIMDBenchDualRefPlan<V> {
            let lanes = V.benchWidth.laneCount
            let mask = Int64(SIMDBenchDivergentTables.tableMask)
            let refInit = Self.measureCBufDual(lanes: lanes, iters: 1, mask: mask, flat: flat, cLoop: cLoop, as: V.self)
                .0
            return SIMDBenchDualRefPlan(
                baseline: .sleef,
                refInit: refInit
            ) { iters in
                Self.measureCBufDual(lanes: lanes, iters: iters, mask: mask, flat: flat, cLoop: cLoop, as: V.self)
            }
        }

        private static func measureCBufDual<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, flat: [Double],
            cLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>, UnsafeMutablePointer<Double>
            ) -> Void,
            as _: V.Type
        ) -> (SIMDBenchDualPair<V>, Double) {
            var outFirst = [Double](repeating: 0.0, count: lanes)
            var outSecond = [Double](repeating: 0.0, count: lanes)
            let start = Self.threadCPUTimeNanoseconds()
            flat.withUnsafeBufferPointer { ptr in
                outFirst.withUnsafeMutableBufferPointer { firstPtr in
                    outSecond.withUnsafeMutableBufferPointer { secondPtr in
                        guard let base = ptr.baseAddress,
                            let firstBase = firstPtr.baseAddress,
                            let secondBase = secondPtr.baseAddress
                        else { return }
                        cLoop(Int64(lanes), Int64(iters), mask, base, firstBase, secondBase)
                    }
                }
            }
            let end = Self.threadCPUTimeNanoseconds()
            return (
                SIMDBenchDualPair(first: V.fromArray(outFirst), second: V.fromArray(outSecond)),
                end > start ? Double(end - start) / 1.0e9 : 1.0e-9
            )
        }

        private static func measureCBuf<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, flat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafeMutablePointer<Double>) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = Self.threadCPUTimeNanoseconds()
            flat.withUnsafeBufferPointer { ptr in
                outArr.withUnsafeMutableBufferPointer { outPtr in
                    guard let base = ptr.baseAddress, let outBase = outPtr.baseAddress else { return }
                    cLoop(Int64(lanes), Int64(iters), mask, base, outBase)
                }
            }
            let end = Self.threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }

        private static func measureCBufBinary<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, aFlat: [Double], bFlat: [Double],
            cLoop: (Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafeMutablePointer<Double>) ->
                Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = Self.threadCPUTimeNanoseconds()
            aFlat.withUnsafeBufferPointer { aPtr in
                bFlat.withUnsafeBufferPointer { bPtr in
                    outArr.withUnsafeMutableBufferPointer { outPtr in
                        guard let ab = aPtr.baseAddress, let bb = bPtr.baseAddress, let ob = outPtr.baseAddress
                        else { return }
                        cLoop(Int64(lanes), Int64(iters), mask, ab, bb, ob)
                    }
                }
            }
            let end = Self.threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }

        private static func measureCBufTernary<V: SIMDBenchDoubleVector>(
            lanes: Int, iters: Int, mask: Int64, aFlat: [Double], bFlat: [Double], cFlat: [Double],
            cLoop: (
                Int64, Int64, Int64, UnsafePointer<Double>, UnsafePointer<Double>, UnsafePointer<Double>,
                UnsafeMutablePointer<Double>
            ) -> Void,
            as _: V.Type
        ) -> (V, Double) {
            var outArr = [Double](repeating: 0.0, count: lanes)
            let start = Self.threadCPUTimeNanoseconds()
            aFlat.withUnsafeBufferPointer { aPtr in
                bFlat.withUnsafeBufferPointer { bPtr in
                    cFlat.withUnsafeBufferPointer { cPtr in
                        outArr.withUnsafeMutableBufferPointer { outPtr in
                            guard let ab = aPtr.baseAddress, let bb = bPtr.baseAddress,
                                let cb = cPtr.baseAddress, let ob = outPtr.baseAddress
                            else { return }
                            cLoop(Int64(lanes), Int64(iters), mask, ab, bb, cb, ob)
                        }
                    }
                }
            }
            let end = Self.threadCPUTimeNanoseconds()
            return (V.fromArray(outArr), end > start ? Double(end - start) / 1.0e9 : 1.0e-9)
        }
    }

    extension SIMDBenchDoubleVector {
        static func flatten(_ t: [Self]) -> [Double] {
            let lanes = benchWidth.laneCount
            var flat: [Double] = []
            flat.reserveCapacity(t.count * lanes)
            for v in t {
                for lane in 0..<lanes { flat.append(v[lane]) }
            }
            return flat
        }

        static func fromArray(_ arr: [Double]) -> Self {
            var out = Self.zero
            for lane in 0..<benchWidth.laneCount { out[lane] = arr[lane] }
            return out
        }
    }
#endif
