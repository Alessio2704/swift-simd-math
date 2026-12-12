// MARK: - Compile-Time Exhaustive Unary Operation Specs (Zero default: Branches)

extension SIMDUnaryOperation {
    public var spec: SIMDUnarySpec {
        switch self {
        case .exp: Self.expSpec
        case .exp2: Self.exp2Spec
        case .exp10: Self.exp10Spec
        case .expm1: Self.expm1Spec
        case .log: Self.logSpec
        case .log2: Self.log2Spec
        case .log10: Self.log10Spec
        case .log1p: Self.log1pSpec
        case .sin: Self.sinSpec
        case .cos: Self.cosSpec
        case .tan: Self.tanSpec
        case .asin: Self.asinSpec
        case .acos: Self.acosSpec
        case .atan: Self.atanSpec
        case .sinpi: Self.sinpiSpec
        case .cospi: Self.cospiSpec
        case .tanpi: Self.tanpiSpec
        case .abs: Self.absSpec
        case .cbrt: Self.cbrtSpec
        case .sign: Self.signSpec
        case .fract: Self.fractSpec
        case .sinh: Self.sinhSpec
        case .cosh: Self.coshSpec
        case .tanh: Self.tanhSpec
        case .asinh: Self.asinhSpec
        case .acosh: Self.acoshSpec
        case .atanh: Self.atanhSpec
        case .erf: Self.erfSpec
        case .erfc: Self.erfcSpec
        case .tgamma: Self.tgammaSpec
        case .lgamma: Self.lgammaSpec
        }
    }
}

// MARK: - Reusable IEEE-754 Helpers

extension SIMDUnaryOperation {
    private static let expIEEE754 = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .positiveZero
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
        case .positiveInfinity: .positiveInfinity
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let logIEEE754 = UnaryIEEE754Spec(
        extraPoles: [(-Double.leastNonzeroMagnitude, .nan)]
    ) { cls in
        switch cls {
        case .negativeInfinity, .negativeNormal, .negativeSubnormal, .quietNaN, .signalingNaN: .nan
        case .negativeZero, .positiveZero: .negativeInfinity
        case .positiveSubnormal, .positiveNormal: .anyFinite
        case .positiveInfinity: .positiveInfinity
        }
    }

    private static let sinIEEE754 = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeNormal, .positiveNormal: .anyFinite
        }
    }

    private static let cosIEEE754 = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
        case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
        case .negativeNormal, .positiveNormal: .anyFinite
        }
    }

    private static let sinhIEEE754 = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .negativeInfinity
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveInfinity: .positiveInfinity
        case .quietNaN, .signalingNaN: .nan
        }
    }

    private static let tanhIEEE754 = UnaryIEEE754Spec { cls in
        switch cls {
        case .negativeInfinity: .exact(-1.0)
        case .negativeNormal, .positiveNormal: .anyFinite
        case .negativeSubnormal, .positiveSubnormal: .anySubnormal
        case .negativeZero: .negativeZero
        case .positiveZero: .positiveZero
        case .positiveInfinity: .exact(1.0)
        case .quietNaN, .signalingNaN: .nan
        }
    }
}

// MARK: - Exponential & Logarithmic Specs

extension SIMDUnaryOperation {
    private static let expSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .nonNegative,
        coldPathContract: .finiteRegimes(cold: [
            .init(
                "expCold(|x| >= 708)",
                anchors: [
                    -746.0, -745.1332191019412, -715.785592, -708.3964185322641, -708.0,
                    708.0, 709.782712893384,
                    Double(bitPattern: 0x4086_2E42_FEFA_39EF),
                    Double(bitPattern: 0xC087_4910_D52D_3052)
                ]
            ) { Swift.abs($0) >= 708.0 }
        ]),
        boundaryAnchors: [-1.0, -0.0, 0.0, 1.0],
        ieee754Spec: expIEEE754
    )

    private static let exp2Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .nonNegative,
        coldPathContract: .finiteRegimes(cold: [
            .init(
                "exp2Cold(|x| >= 1022)",
                anchors: [-1075.0, -1074.0, -1022.0, 1022.0, 1023.0, 1023.9999999999999, 1024.0]
            ) { Swift.abs($0) >= 1022.0 }
        ]),
        boundaryAnchors: [-0.0, 0.0, 0.5],
        ieee754Spec: expIEEE754
    )

    private static let exp10Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .nonNegative,
        coldPathContract: .finiteRegimes(cold: [
            .init(
                "exp10Cold(|x| >= 307)",
                anchors: [-324.0, -323.3062153431158, -307.6526555685888, -307.0, 307.0, 308.2547155599167, 309.0]
            ) { Swift.abs($0) >= 307.0 }
        ]),
        boundaryAnchors: [-0.0, 0.0, 1.0, 22.0],
        ieee754Spec: expIEEE754
    )

    private static let expm1Spec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .atLeast(-1.0),
        coldPathContract: .finiteRegimes(cold: [
            .init("expCold(|x| >= 708)", anchors: [708.0, 709.782712893384]) { Swift.abs($0) >= 708.0 }
        ]),
        boundaryAnchors: [
            -40.0, -37.0, -0.35, -0.34657359027997264, -1.0e-12, -0.0, 0.0,
            1.0e-12, 0.34657359027997264, 0.3760586277533662, 0.69314718
        ],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity: .exact(-1.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .positiveInfinity
            case .quietNaN, .signalingNaN: .nan
            }
        }
    )

    private static let logSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .positive,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("logCold(subnormal)", anchors: [Double.leastNonzeroMagnitude]) { x in
                x > 0.0 && x < Double.leastNormalMagnitude
            }
        ]),
        boundaryAnchors: [
            Double.leastNormalMagnitude, 0.5, 0.7071067811865476, 1.0.nextDown, 1.0, 1.4142135623730951, 2.0, 10.0
        ],
        ieee754Spec: logIEEE754
    )

    private static let log2Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .positive,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("logCold(subnormal)", anchors: [Double.leastNonzeroMagnitude]) { x in
                x > 0.0 && x < Double.leastNormalMagnitude
            }
        ]),
        boundaryAnchors: [Double.leastNormalMagnitude, 0.5, 1.0.nextDown, 1.0, 2.0, 0x1.0p500],
        ieee754Spec: logIEEE754
    )

    private static let log10Spec = SIMDUnarySpec(
        maxULP: 1,
        domain: .positive,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("logCold(subnormal)", anchors: [Double.leastNonzeroMagnitude]) { x in
                x > 0.0 && x < Double.leastNormalMagnitude
            }
        ]),
        boundaryAnchors: [Double.leastNormalMagnitude, 0.1, 1.0.nextDown, 1.0, 10.0, 1.0e100],
        ieee754Spec: logIEEE754
    )

    private static let log1pSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .greaterThanMinusOne,
        codomain: .unbounded,
        coldPathContract: .nonFiniteOrOverflowOnly,
        boundaryAnchors: [
            -1.0.nextUp, -0.9999999999999999, -0.5, -0.2928932188134525,
            -0.0, 0.0, 0.4142135623730951, 1.0, Double.greatestFiniteMagnitude
        ],
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [(-1.0, .negativeInfinity), ((-1.0).nextDown, .nan)]
        ) { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveNormal: .anyFinite
            case .positiveInfinity: .positiveInfinity
            }
        }
    )
}

// MARK: - Trigonometric & Inverse Trigonometric Specs

extension SIMDUnaryOperation {
    private static let sinSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        coldPathContract: .finiteRegimes(cold: [
            .init("payneHanek(|x| >= 2^19)", anchors: SIMDSharedSpecAnchors.trigPayneHanekAnchors) { x in
                Swift.abs(x) >= 524_288.0
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.trigFastAnchors,
        ieee754Spec: sinIEEE754
    )

    private static let cosSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        coldPathContract: .finiteRegimes(cold: [
            .init("payneHanek(|x| >= 2^19)", anchors: SIMDSharedSpecAnchors.trigPayneHanekAnchors) { x in
                Swift.abs(x) >= 524_288.0
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.trigFastAnchors,
        ieee754Spec: cosIEEE754
    )

    private static let tanSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("payneHanek(|x| >= 2^19)", anchors: SIMDSharedSpecAnchors.trigPayneHanekAnchors) { x in
                Swift.abs(x) >= 524_288.0
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.trigFastAnchors,
        ieee754Spec: sinIEEE754
    )

    private static let sinpiSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        coldPathContract: .finiteRegimes(cold: [
            .init("piTrigCold(|x| >= 2^51)", anchors: SIMDSharedSpecAnchors.piTrigCold51Anchors) { x in
                Swift.abs(x) >= 0x1.0p51
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.piTrigFast51Anchors,
        ieee754Spec: sinIEEE754
    )

    private static let cospiSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        coldPathContract: .finiteRegimes(cold: [
            .init("piTrigCold(|x| >= 2^51)", anchors: SIMDSharedSpecAnchors.piTrigCold51Anchors) { x in
                Swift.abs(x) >= 0x1.0p51
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.piTrigFast51Anchors,
        ieee754Spec: cosIEEE754
    )

    private static let tanpiSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("tanpiCold(|x| >= 2^50)", anchors: SIMDSharedSpecAnchors.piTrigCold50Anchors) { x in
                Swift.abs(x) >= 0x1.0p50
            }
        ]),
        boundaryAnchors: SIMDSharedSpecAnchors.piTrigFast50Anchors,
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal: .negativeInfinity
            case .positiveNormal: .positiveInfinity
            }
        }
    )

    private static let asinSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .unitClosed,
        codomain: .closed((-Double.pi * 0.5)...(Double.pi * 0.5)),
        coldPathContract: .branchless,
        boundaryAnchors: [-1.0, -1.0.nextUp, -0.5, -0.0, 0.0, 0.5, 1.0.nextDown, 1.0],
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [((-1.0).nextDown, .nan), ((1.0).nextUp, .nan)]
        ) { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            }
        }
    )

    private static let acosSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .unitClosed,
        codomain: .closed(0.0...Double.pi),
        coldPathContract: .branchless,
        boundaryAnchors: [-1.0, -1.0.nextUp, -0.5, -0.0, 0.0, 0.5, 1.0.nextDown, 1.0],
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [((-1.0).nextDown, .nan), ((1.0).nextUp, .nan)]
        ) { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .anyFinite
            }
        }
    )

    private static let atanSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed((-Double.pi * 0.5)...(Double.pi * 0.5)),
        coldPathContract: .branchless,
        boundaryAnchors: [
            -Double.greatestFiniteMagnitude, -2.414213562373095, -0.414213562373095,
            -0.0, 0.0, 0.414213562373095, 2.414213562373095, 1.0e10, Double.greatestFiniteMagnitude
        ],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity: .finite(-Double.pi * 0.5, maxULP: 1)
            case .positiveInfinity: .finite(Double.pi * 0.5, maxULP: 1)
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .negativeSubnormal, .positiveSubnormal: .anySubnormal
            case .negativeNormal, .positiveNormal: .anyFinite
            case .quietNaN, .signalingNaN: .nan
            }
        }
    )
}

// MARK: - Algebraic, Hyperbolic & Special Function Specs

extension SIMDUnaryOperation {
    private static let absSpec = SIMDUnarySpec(
        maxULP: 0,
        domain: .allFinite,
        codomain: .nonNegative,
        coldPathContract: .branchless,
        boundaryAnchors: [-Double.greatestFiniteMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity: .positiveInfinity
            case .negativeZero, .positiveZero: .positiveZero

            case .negativeSubnormal, .positiveSubnormal, .negativeNormal, .positiveNormal:
                .exact(Swift.abs(cls.representative))

            case .quietNaN, .signalingNaN: .nan
            }
        }
    )

    private static let cbrtSpec = SIMDUnarySpec(
        maxULP: 1,
        domain: .allFinite,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init("cbrtCold(subnormal)", anchors: [-Double.leastNonzeroMagnitude]) { x in
                let ax = Swift.abs(x)
                return ax > 0.0 && ax < Double.leastNormalMagnitude
            }
        ]),
        boundaryAnchors: [
            -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -0.0, 0.0,
            Double.leastNormalMagnitude, 1.0, 2.0, 4.0, 8.0, 27.0, 64.0,
            0x1.0p300, 8.455e+266, 2.364e+284, 6.492e+298, Double.greatestFiniteMagnitude
        ],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity: .negativeInfinity
            case .negativeZero: .negativeZero
            case .positiveZero: .positiveZero
            case .positiveInfinity: .positiveInfinity
            case .negativeSubnormal, .positiveSubnormal, .negativeNormal, .positiveNormal: .anyFinite
            case .quietNaN, .signalingNaN: .nan
            }
        }
    )

    private static let signSpec = SIMDUnarySpec(
        maxULP: 0,
        domain: .allFinite,
        codomain: .discreteSet([-1.0, 0.0, 1.0]),
        coldPathContract: .branchless,
        boundaryAnchors: [
            -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0
        ],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .negativeSubnormal: .exact(-1.0)
            case .negativeZero, .positiveZero, .quietNaN, .signalingNaN: .positiveZero
            case .positiveSubnormal, .positiveNormal, .positiveInfinity: .exact(1.0)
            }
        }
    )

    private static let fractSpec = SIMDUnarySpec(
        maxULP: 0,
        domain: .allFinite,
        codomain: .halfOpenUpper(low: 0.0, high: 1.0),
        coldPathContract: .branchless,
        boundaryAnchors: [
            -0x1.0p52, -1.0, -1.0.nextUp, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0.nextDown, 1.0, 0x1.0p52
        ],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .quietNaN, .signalingNaN, .negativeSubnormal:
                .exact(0x1.FFFF_FFFF_FFFF_Fp-1)

            case .negativeZero, .positiveZero:
                .positiveZero

            case .positiveSubnormal, .negativeNormal, .positiveNormal:
                .exact(SIMDExactReferenceOracles.fract(cls.representative))
            }
        }
    )

    private static let sinhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        coldPathContract: .nonFiniteOrOverflowOnly,
        boundaryAnchors: [
            -711.0, -710.4758600739439, -708.0, -1.0, -0.8828125, -0.7982323160529248, -0.5,
            -0.0, 0.0, 0.34657359, 0.5, 0.7982323160529248, 0.8828125, 1.0, 22.0, 708.0, 709.78, 710.4758600739439
        ],
        ieee754Spec: sinhIEEE754
    )

    private static let coshSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .atLeast(1.0),
        coldPathContract: .nonFiniteOrOverflowOnly,
        boundaryAnchors: [
            -711.0, -710.4758600739439, -708.0, -1.0, -0.5, -0.0, 0.0, 0.5, 1.0, 708.0, 710.4758600739439
        ],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity: .positiveInfinity
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .quietNaN, .signalingNaN: .nan
            }
        }
    )

    private static let tanhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        coldPathContract: .finiteRegimes(cold: [
            .init("tanhCold(|x| >= 352)", anchors: [352.0]) { Swift.abs($0) >= 352.0 }
        ]),
        boundaryAnchors: [
            -25.0, -20.0, -0.5625, -0.5, -0.0, 0.0, 0.34657359, 0.5, 0.500000000000002,
            0.5625, 1.0, 19.5, 20.0, 25.0
        ],
        ieee754Spec: tanhIEEE754
    )

    private static let asinhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(cold: [
            .init(
                "asinhCold(|x| >= 2^28)",
                anchors: [-Double.greatestFiniteMagnitude, 0x1.0p28, 1.0e100, Double.greatestFiniteMagnitude]
            ) { Swift.abs($0) >= 0x1.0p28 }
        ]),
        boundaryAnchors: [-0.5, -0.0, 0.0, 0.125, 0.5, 1.0, 0x1.0p26],
        ieee754Spec: sinhIEEE754
    )

    private static let acoshSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .atLeastOne,
        codomain: .nonNegative,
        coldPathContract: .finiteRegimes(cold: [
            .init("acoshCold(x >= 2^28)", anchors: [0x1.0p28, 1.0e100, Double.greatestFiniteMagnitude]) { x in
                x >= 0x1.0p28
            }
        ]),
        boundaryAnchors: [1.0, 1.0.nextUp, 1.0001, 1.5, 2.0, 0x1.0p26],
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [(0.5, .nan), ((1.0).nextDown, .nan), (1.0, .positiveZero)]
        ) { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .negativeSubnormal,
                .negativeZero, .positiveZero, .positiveSubnormal, .quietNaN, .signalingNaN:
                .nan

            case .positiveNormal:
                .anyFinite

            case .positiveInfinity:
                .positiveInfinity
            }
        }
    )

    private static let atanhSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .unitOpen,
        codomain: .unbounded,
        coldPathContract: .nonFiniteOrOverflowOnly,
        boundaryAnchors: [-1.0.nextUp, -0.5, -Double.leastNonzeroMagnitude, -0.0, 0.0, 0.5, 1.0.nextDown],
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [
                ((-1.0).nextDown, .nan), (-1.0, .negativeInfinity),
                (1.0, .positiveInfinity), ((1.0).nextUp, .nan)
            ]
        ) { cls in
            switch cls {
            case .negativeInfinity, .negativeNormal, .positiveNormal, .positiveInfinity, .quietNaN, .signalingNaN:
                .nan

            case .negativeSubnormal, .positiveSubnormal:
                .anySubnormal

            case .negativeZero:
                .negativeZero

            case .positiveZero:
                .positiveZero
            }
        }
    )

    private static let erfSpec = SIMDUnarySpec(
        maxULP: 2,
        domain: .allFinite,
        codomain: .closed(-1.0...1.0),
        coldPathContract: .finiteRegimes(fast: [
            .init("small(|x| < 0.84375)", anchors: [-0.0, 0.0]) { Swift.abs($0) < 0.84375 },
            .init("mid(0.84375 <= |x| < 6)", anchors: [-1.84, -0.84375, 0.84375, 1.84, 4.5]) { x in
                let a = Swift.abs(x)
                return a >= 0.84375 && a < 6.0
            },
            .init("asymptotic(|x| >= 6)", anchors: [-6.5, -6.0, 6.0, 6.5]) { Swift.abs($0) >= 6.0 }
        ]),
        ieee754Spec: tanhIEEE754
    )

    private static let erfcSpec = SIMDUnarySpec(
        maxULP: 6,
        domain: .allFinite,
        codomain: .closed(0.0...2.0),
        coldPathContract: .finiteRegimes(
            cold: [
                .init("subnormalTail(26.5 <= x < 27.35)", anchors: [26.54, 27.1, 27.2]) { x in
                    x >= 26.5 && x < 27.35
                }
            ],
            fast: [
                .init("small(|x| < 0.84)", anchors: [0.0]) { Swift.abs($0) < 0.84 },
                .init("tail(0.84 <= x < 27.35)", anchors: [0.84375, 1.84, 4.5]) { x in
                    x >= 0.84 && x < 27.35
                }
            ]
        ),
        boundaryAnchors: [-6.0, -0.84375, 27.35],
        ieee754Spec: UnaryIEEE754Spec { cls in
            switch cls {
            case .negativeInfinity: .exact(2.0)
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero, .positiveZero, .positiveSubnormal: .exact(1.0)
            case .positiveInfinity: .positiveZero
            case .quietNaN, .signalingNaN: .nan
            }
        }
    )

    private static let tgammaSpec = SIMDUnarySpec(
        maxULP: 4,
        domain: .nonPoleReal,
        codomain: .unbounded,
        coldPathContract: .finiteRegimes(
            cold: [
                .init("tgammaCold(x < 0.5)", anchors: [-171.5, -170.5, -24.821860057464534, -10.5, -0.5]) { x in
                    x < 0.5
                }
            ],
            fast: [
                .init("fastPositive(0.5 <= x <= 171.624)", anchors: [0.5, 1.0, 8.0, 170.0, 171.624]) { x in
                    x >= 0.5 && x <= 171.624
                }
            ]
        ),
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [(-1.0, .nan), (-2.0, .nan), (-3.0, .nan), (-10.0, .nan)]
        ) { cls in
            switch cls {
            case .negativeInfinity, .quietNaN, .signalingNaN: .nan
            case .negativeNormal, .positiveNormal: .anyFinite
            case .negativeSubnormal, .negativeZero: .negativeInfinity
            case .positiveZero, .positiveSubnormal, .positiveInfinity: .positiveInfinity
            }
        }
    )

    private static let lgammaSpec = SIMDUnarySpec(
        maxULP: 4,
        domain: .nonPoleReal,
        codomain: .unbounded,
        nearZeroNegativeAbsTolerance: SIMDNearZeroNegativeAbsTolerance(
            absThreshold: 0.5, absTolerance: 4.0 * Double.ulpOfOne
        ),
        coldPathContract: .finiteRegimes(
            cold: [
                .init("lgammaCold(x <= 0)", anchors: [-100.5, -10.5, -2.7467848223885483, -1.5, -0.5]) { x in
                    x <= 0.0
                }
            ],
            fast: [
                .init("fastSmall(0 < x < 8)", anchors: [0.5, 1.0, 1.5, 2.0]) { $0 > 0.0 && $0 < 8.0 },
                .init("fastStirling(x >= 8)", anchors: [8.0, 1.0e100]) { $0 >= 8.0 }
            ]
        ),
        ieee754Spec: UnaryIEEE754Spec(
            extraPoles: [
                (-1.0, .positiveInfinity), (-2.0, .positiveInfinity),
                (-3.0, .positiveInfinity), (-10.0, .positiveInfinity)
            ]
        ) { cls in
            switch cls {
            case .negativeInfinity, .positiveInfinity, .negativeZero, .positiveZero: .positiveInfinity
            case .negativeNormal, .negativeSubnormal, .positiveSubnormal, .positiveNormal: .anyFinite
            case .quietNaN, .signalingNaN: .nan
            }
        }
    )
}
