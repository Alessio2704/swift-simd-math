#if canImport(simd)
    import simd

    // MARK: - Unary Apple <simd/simd.h> Kernels

    enum AppleBenchExp: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.exp(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.exp(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.exp(x) }
    }

    enum AppleBenchExp2: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.exp2(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.exp2(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.exp2(x) }
    }

    enum AppleBenchExp10: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.exp10(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.exp10(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.exp10(x) }
    }

    enum AppleBenchExpm1: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.expm1(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.expm1(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.expm1(x) }
    }

    enum AppleBenchLog: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.log(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.log(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.log(x) }
    }

    enum AppleBenchLog2: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.log2(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.log2(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.log2(x) }
    }

    enum AppleBenchLog10: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.log10(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.log10(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.log10(x) }
    }

    enum AppleBenchLog1p: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.log1p(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.log1p(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.log1p(x) }
    }

    enum AppleBenchSin: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.sin(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.sin(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.sin(x) }
    }

    enum AppleBenchCos: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.cos(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.cos(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.cos(x) }
    }

    enum AppleBenchTan: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.tan(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.tan(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.tan(x) }
    }

    enum AppleBenchAsin: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.asin(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.asin(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.asin(x) }
    }

    enum AppleBenchAcos: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.acos(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.acos(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.acos(x) }
    }

    enum AppleBenchAtan: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.atan(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.atan(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.atan(x) }
    }

    enum AppleBenchSinpi: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.sinpi(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.sinpi(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.sinpi(x) }
    }

    enum AppleBenchCospi: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.cospi(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.cospi(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.cospi(x) }
    }

    enum AppleBenchTanpi: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.tanpi(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.tanpi(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.tanpi(x) }
    }

    enum AppleBenchAbs: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.abs(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.abs(x) }
        @inline(__always)
        static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.abs(x.lowHalf), highHalf: simd.abs(x.highHalf))
        }
    }

    enum AppleBenchCbrt: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.cbrt(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.cbrt(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.cbrt(x) }
    }

    enum AppleBenchSign: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.sign(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.sign(x) }
        @inline(__always)
        static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.sign(x.lowHalf), highHalf: simd.sign(x.highHalf))
        }
    }

    enum AppleBenchFract: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.fract(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.fract(x) }
        @inline(__always)
        static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.fract(x.lowHalf), highHalf: simd.fract(x.highHalf))
        }
    }

    enum AppleBenchSinh: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.sinh(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.sinh(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.sinh(x) }
    }

    enum AppleBenchCosh: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.cosh(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.cosh(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.cosh(x) }
    }

    enum AppleBenchTanh: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.tanh(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.tanh(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.tanh(x) }
    }

    enum AppleBenchAsinh: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.asinh(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.asinh(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.asinh(x) }
    }

    enum AppleBenchAcosh: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.acosh(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.acosh(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.acosh(x) }
    }

    enum AppleBenchAtanh: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.atanh(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.atanh(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.atanh(x) }
    }

    enum AppleBenchErf: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.erf(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.erf(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.erf(x) }
    }

    enum AppleBenchErfc: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.erfc(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.erfc(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.erfc(x) }
    }

    enum AppleBenchTgamma: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.tgamma(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.tgamma(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.tgamma(x) }
    }

    enum AppleBenchLgamma: SIMDBenchUnaryKernel {
        @inline(__always) static func apply(_ x: SIMD2<Double>) -> SIMD2<Double> { simd.lgamma(x) }
        @inline(__always) static func apply(_ x: SIMD4<Double>) -> SIMD4<Double> { simd.lgamma(x) }
        @inline(__always) static func apply(_ x: SIMD8<Double>) -> SIMD8<Double> { simd.lgamma(x) }
    }

    // MARK: - Dual-Unary Apple <simd/simd.h> Kernels

    enum AppleBenchSincos: SIMDBenchDualUnaryKernel {
        @inline(__always)
        static func apply(_ x: SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>) {
            let r = simd.sincos(x)
            return (first: r.sin, second: r.cos)
        }

        @inline(__always)
        static func apply(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>) {
            let r = simd.sincos(x)
            return (first: r.sin, second: r.cos)
        }

        @inline(__always)
        static func apply(_ x: SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
            let r = simd.sincos(x)
            return (first: r.sin, second: r.cos)
        }
    }

    enum AppleBenchSincospi: SIMDBenchDualUnaryKernel {
        @inline(__always)
        static func apply(_ x: SIMD2<Double>) -> (first: SIMD2<Double>, second: SIMD2<Double>) {
            let r = simd.sincospi(x)
            return (first: r.sin, second: r.cos)
        }

        @inline(__always)
        static func apply(_ x: SIMD4<Double>) -> (first: SIMD4<Double>, second: SIMD4<Double>) {
            let r = simd.sincospi(x)
            return (first: r.sin, second: r.cos)
        }

        @inline(__always)
        static func apply(_ x: SIMD8<Double>) -> (first: SIMD8<Double>, second: SIMD8<Double>) {
            let r = simd.sincospi(x)
            return (first: r.sin, second: r.cos)
        }
    }

    // MARK: - Binary Apple <simd/simd.h> Kernels

    enum AppleBenchPow: SIMDBenchBinaryKernel {
        @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { simd.pow(a, b) }
        @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { simd.pow(a, b) }
        @inline(__always) static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { simd.pow(a, b) }
    }

    enum AppleBenchAtan2: SIMDBenchBinaryKernel {
        @inline(__always)
        static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { simd.atan2(a, b) }
        @inline(__always)
        static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { simd.atan2(a, b) }
        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { simd.atan2(a, b) }
    }

    enum AppleBenchHypot: SIMDBenchBinaryKernel {
        @inline(__always)
        static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { simd.hypot(a, b) }
        @inline(__always)
        static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { simd.hypot(a, b) }
        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> { simd.hypot(a, b) }
    }

    enum AppleBenchMin: SIMDBenchBinaryKernel {
        @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { simd.min(a, b) }
        @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { simd.min(a, b) }
        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.min(a.lowHalf, b.lowHalf), highHalf: simd.min(a.highHalf, b.highHalf))
        }
    }

    enum AppleBenchMax: SIMDBenchBinaryKernel {
        @inline(__always) static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { simd.max(a, b) }
        @inline(__always) static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { simd.max(a, b) }
        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(lowHalf: simd.max(a.lowHalf, b.lowHalf), highHalf: simd.max(a.highHalf, b.highHalf))
        }
    }

    enum AppleBenchStep: SIMDBenchBinaryKernel {
        @inline(__always)
        static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { simd.step(a, edge: b) }
        @inline(__always)
        static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>) -> SIMD4<Double> { simd.step(a, edge: b) }
        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.step(a.lowHalf, edge: b.lowHalf),
                highHalf: simd.step(a.highHalf, edge: b.highHalf)
            )
        }
    }

    // MARK: - Ternary Apple <simd/simd.h> Kernels

    enum AppleBenchClamp: SIMDBenchTernaryKernel {
        @inline(__always)
        static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double> {
            simd.clamp(a, min: b, max: c)
        }

        @inline(__always)
        static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double> {
            simd.clamp(a, min: b, max: c)
        }

        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.clamp(a.lowHalf, min: b.lowHalf, max: c.lowHalf),
                highHalf: simd.clamp(a.highHalf, min: b.highHalf, max: c.highHalf)
            )
        }
    }

    enum AppleBenchMix: SIMDBenchTernaryKernel {
        @inline(__always)
        static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double> {
            simd.mix(a, b, t: c)
        }

        @inline(__always)
        static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double> {
            simd.mix(a, b, t: c)
        }

        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.mix(a.lowHalf, b.lowHalf, t: c.lowHalf),
                highHalf: simd.mix(a.highHalf, b.highHalf, t: c.highHalf)
            )
        }
    }

    enum AppleBenchSmoothstep: SIMDBenchTernaryKernel {
        @inline(__always)
        static func apply(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> SIMD2<Double> {
            simd.smoothstep(a, edge0: b, edge1: c)
        }

        @inline(__always)
        static func apply(_ a: SIMD4<Double>, _ b: SIMD4<Double>, _ c: SIMD4<Double>) -> SIMD4<Double> {
            simd.smoothstep(a, edge0: b, edge1: c)
        }

        @inline(__always)
        static func apply(_ a: SIMD8<Double>, _ b: SIMD8<Double>, _ c: SIMD8<Double>) -> SIMD8<Double> {
            SIMD8(
                lowHalf: simd.smoothstep(a.lowHalf, edge0: b.lowHalf, edge1: c.lowHalf),
                highHalf: simd.smoothstep(a.highHalf, edge0: b.highHalf, edge1: c.highHalf)
            )
        }
    }
#endif
