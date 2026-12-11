import CMPFRBridge
import Foundation
package import SwiftSIMDMathTestSupport

// MARK: - Compile-Time Exhaustive Unary MPFR Certification Profiles

extension SIMDUnaryOperation {
    /// Exhaustive MPFR certification profile for every unary operation (zero `default:` branches).
    /// Adding a new case to `SIMDUnaryOperation` causes a hard compile error here until certified.
    package var mpfrAuditProfile: MPFRUnaryAuditProfile {
        switch self {
        case .exp: Self.expProfile
        case .exp2: Self.exp2Profile
        case .exp10: Self.exp10Profile
        case .expm1: Self.expm1Profile
        case .log: Self.logProfile
        case .log2: Self.log2Profile
        case .log10: Self.log10Profile
        case .log1p: Self.log1pProfile
        case .sin: Self.sinProfile
        case .cos: Self.cosProfile
        case .tan: Self.tanProfile
        case .asin: Self.asinProfile
        case .acos: Self.acosProfile
        case .atan: Self.atanProfile
        case .sinpi: Self.sinpiProfile
        case .cospi: Self.cospiProfile
        case .tanpi: Self.tanpiProfile
        case .abs: Self.absProfile
        case .cbrt: Self.cbrtProfile
        case .sign: Self.signProfile
        case .fract: Self.fractProfile
        case .sinh: Self.sinhProfile
        case .cosh: Self.coshProfile
        case .tanh: Self.tanhProfile
        case .asinh: Self.asinhProfile
        case .acosh: Self.acoshProfile
        case .atanh: Self.atanhProfile
        case .erf: Self.erfProfile
        case .erfc: Self.erfcProfile
        case .tgamma: Self.tgammaProfile
        case .lgamma: Self.lgammaProfile
        }
    }

    private static let expProfile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_exp($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE001, count: count, low: -750.0, high: 715.0,
                anchors: [-745.1332191019412, -708.3964185322641, -0.0, 0.0, 709.782712893384]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE002, count: count / 4, minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: [-746.0, -745.1332191019412, -708.3964185322641, -1.0, -0.0, 0.0, 1.0, 709.782712893384]
    )

    private static let exp2Profile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_exp2($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE003, count: count, low: -1080.0, high: 1030.0,
                anchors: [-1074.0, -1022.0, 0.0, 1023.0, 1024.0]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE103, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: [-1075.0, -1074.0, -1022.0, -0.0, 0.0, 0.5, 1023.0, 1024.0]
    )

    private static let exp10Profile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_exp10($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE004, count: count, low: -326.0, high: 312.0,
                anchors: [-323.3062153431158, -307.6526555685888, 0.0, 308.2547155599167]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE104, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: [-324.0, -323.3, -307.65, -0.0, 0.0, 1.0, 308.2547155599167, 309.0]
    )

    private static let expm1Profile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_expm1($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE005, count: half, low: -45.0, high: 712.0,
                anchors: [-37.0, -0.34657359027997264, 0.34657359027997264, 709.782712893384]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE006, count: half, minExp: -1074, maxExp: 1023, signed: true, anchors: [0.0]
                )
        },
        goldenAnchors: [-40.0, -0.35, -1.0e-12, -0.0, 0.0, 1.0e-12, 0.3760586277533662, 709.782712893384]
    )

    private static let logProfile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_log($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE007, count: count, minExp: -1074, maxExp: 1023, signed: false,
                anchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.7071067811865476, 1.0]
            )
        },
        goldenAnchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.5, 1.0.nextDown, 1.0, 2.0]
    )

    private static let log2Profile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_log2($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE008, count: count, minExp: -1074, maxExp: 1023, signed: false,
                anchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0, 2.0]
            )
        },
        goldenAnchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.5, 1.0.nextDown, 1.0, 0x1.0p500]
    )

    private static let log10Profile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_log10($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE009, count: count, minExp: -1074, maxExp: 1023, signed: false,
                anchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 1.0, 10.0]
            )
        },
        goldenAnchors: [Double.leastNonzeroMagnitude, Double.leastNormalMagnitude, 0.1, 1.0.nextDown, 1.0, 1.0e100]
    )

    private static let log1pProfile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_log1p($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            var negRng = DeterministicSplitMix64(seed: 0xE10A)
            let negExps = (-1074...(-1)).map { -negRng.nextFiniteDouble(exponent: $0) }
            return negExps
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE00A, count: half, minExp: -1074, maxExp: 1023, signed: false,
                    anchors: [0.4142135623730951]
                )
                + MPFRDomainSamplers.uniformInterval(
                    seed: 0xE00B, count: half, low: -0.9999999999999999, high: 1.0,
                    anchors: [-0.9999999999999999, -0.2928932188134525, 0.0]
                )
        },
        goldenAnchors: [-1.0.nextUp, -0.2928932188134525, -0.0, 0.0, 0.4142135623730951, Double.greatestFiniteMagnitude]
    )

    private static let sinProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_sin($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE00C, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: MPFRDomainSamplers.trigCriticalAnchors
            )
        },
        goldenAnchors: MPFRDomainSamplers.trigCriticalAnchors
    )

    private static let cosProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_cos($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE00D, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: MPFRDomainSamplers.trigCriticalAnchors
            )
        },
        goldenAnchors: MPFRDomainSamplers.trigCriticalAnchors
    )

    private static let tanProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_tan($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE00E, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: MPFRDomainSamplers.trigCriticalAnchors
            )
        },
        goldenAnchors: MPFRDomainSamplers.trigCriticalAnchors
    )

    private static let asinProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_asin($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.unitIntervalAndEdges(
                seed: 0xE00F, count: count, includeEndpoints: true, anchors: [-1.0, -0.5, 0.0, 0.5, 1.0]
            )
        },
        goldenAnchors: [-1.0, -1.0.nextUp, -0.5, -0.0, 0.0, 0.5, 1.0.nextDown, 1.0]
    )

    private static let acosProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_acos($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.unitIntervalAndEdges(
                seed: 0xE010, count: count, includeEndpoints: true, anchors: [-1.0, -0.5, 0.0, 0.5, 1.0]
            )
        },
        goldenAnchors: [-1.0, -1.0.nextUp, -0.5, -0.0, 0.0, 0.5, 1.0.nextDown, 1.0]
    )

    private static let atanProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_atan($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE011, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: [-2.414213562373095, -0.414213562373095, 0.0, 0.414213562373095, 2.414213562373095]
            )
        },
        goldenAnchors: [
            -Double.greatestFiniteMagnitude, -2.414213562373095, -0.414213562373095,
            -0.0, 0.0, 0.414213562373095, 2.414213562373095, Double.greatestFiniteMagnitude
        ]
    )

    private static let sinpiProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_sinpi($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE012, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: MPFRDomainSamplers.piTrigCriticalAnchors
            )
        },
        goldenAnchors: MPFRDomainSamplers.piTrigCriticalAnchors
    )

    private static let cospiProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_cospi($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE013, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: MPFRDomainSamplers.piTrigCriticalAnchors
            )
        },
        goldenAnchors: MPFRDomainSamplers.piTrigCriticalAnchors
    )

    private static let tanpiProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_tanpi($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE014, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: MPFRDomainSamplers.piTrigCriticalAnchors
            )
        },
        goldenAnchors: MPFRDomainSamplers.piTrigCriticalAnchors
    )

    static let absProfile = MPFRUnaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { Swift.abs($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE015, count: count, minExp: -1074, maxExp: 1023, signed: true, anchors: [-0.0, 0.0]
            )
        },
        goldenAnchors: [-Double.greatestFiniteMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0]
    )

    private static let cbrtProfile = MPFRUnaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { mpfr_ieee754_cbrt($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE016, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: [
                    -Double.leastNormalMagnitude, 0.0, Double.leastNormalMagnitude, Double.greatestFiniteMagnitude
                ]
            )
        },
        goldenAnchors: [
            -Double.greatestFiniteMagnitude, -Double.leastNormalMagnitude, -Double.leastNonzeroMagnitude,
            -0.0, 0.0, 8.455e+266, 2.364e+284, 6.492e+298, Double.greatestFiniteMagnitude
        ]
    )

    private static let signProfile = MPFRUnaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { x in
            if x < 0.0 { return -1.0 }
            if x > 0.0 { return 1.0 }
            return 0.0
        },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE017, count: count, minExp: -1074, maxExp: 1023, signed: true, anchors: [-0.0, 0.0]
            )
        },
        goldenAnchors: [-Double.greatestFiniteMagnitude, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0]
    )

    private static let fractProfile = MPFRUnaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { x in
            SIMDExactReferenceOracles.ieeeMinimumNumber(x - x.rounded(.down), 0x1.FFFF_FFFF_FFFF_Fp-1)
        },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE018, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: [-1.0, 0.0, 1.0, 0x1.0p52]
            )
        },
        goldenAnchors: [-0x1.0p52, -1.0.nextUp, -Double.leastNonzeroMagnitude, -0.0, 0.0, 1.0.nextDown, 0x1.0p52]
    )

    private static let sinhProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_sinh($0) },
        sampleGenerator: { count in
            let third = Swift.max(64, (count + 2) / 3)
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE019, count: third, low: -712.0, high: 712.0,
                anchors: [-710.4758600739439, -708.0, -1.0, 1.0, 708.0, 710.4758600739439]
            )
                + MPFRDomainSamplers.uniformInterval(
                    seed: 0xE119, count: third, low: -20.0, high: 20.0,
                    anchors: [-1.0, -0.8828125, -0.7982323160529248, -0.5, 0.5, 0.7982323160529248, 0.8828125, 1.0]
                )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE01A, count: third, minExp: -1074, maxExp: 1023, signed: true, anchors: [0.0]
                )
        },
        goldenAnchors: [-711.0, -710.4758600739439, -1.0, -0.7982323160529248, -0.0, 0.0, 1.0, 710.4758600739439]
    )

    private static let coshProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_cosh($0) },
        sampleGenerator: { count in
            let half = Swift.max(64, (count + 1) / 2)
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE01B, count: half, low: -712.0, high: 712.0,
                anchors: [-710.4758600739439, -708.0, 0.0, 708.0, 710.4758600739439]
            )
                + MPFRDomainSamplers.uniformInterval(
                    seed: 0xE11B, count: half, low: -20.0, high: 20.0,
                    anchors: [-1.0, -0.5, 0.0, 0.5, 1.0]
                )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE21B, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: [-711.0, -710.4758600739439, -1.0, -0.0, 0.0, 1.0, 708.0, 710.4758600739439]
    )

    private static let tanhProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_tanh($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE01C, count: half, low: -25.0, high: 25.0,
                anchors: [-20.0, -0.5625, -0.5, 0.5, 0.500000000000002, 0.5625, 20.0]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE01D, count: half, minExp: -1074, maxExp: 1023, signed: true, anchors: [352.0]
                )
        },
        goldenAnchors: [-25.0, -0.5625, -0.0, 0.0, 0.500000000000002, 0.5625, 20.0, 352.0]
    )

    private static let asinhProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_asinh($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.stratifiedExponents(
                seed: 0xE01E, count: count, minExp: -1074, maxExp: 1023, signed: true,
                anchors: [-0.5, 0.0, 0.5, 0x1.0p26]
            )
        },
        goldenAnchors: [-Double.greatestFiniteMagnitude, -0.5, -0.0, 0.0, 0.5, Double.greatestFiniteMagnitude]
    )

    private static let acoshProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_acosh($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.acoshSamples(seed: 0xE01F, count: count, anchors: [1.0, 1.5, 2.0, 0x1.0p26])
        },
        goldenAnchors: [1.0, 1.0.nextUp, 1.0001, 1.5, 2.0, 0x1.0p26, Double.greatestFiniteMagnitude]
    )

    private static let atanhProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_atanh($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.unitIntervalAndEdges(
                seed: 0xE020, count: count, includeEndpoints: false,
                anchors: [-1.0.nextUp, -0.5, 0.0, 0.5, 1.0.nextDown]
            )
        },
        goldenAnchors: [-1.0.nextUp, -0.5, -Double.leastNonzeroMagnitude, -0.0, 0.0, 0.5, 1.0.nextDown]
    )

    private static let erfProfile = MPFRUnaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { mpfr_ieee754_erf($0) },
        sampleGenerator: { count in
            let half = (count + 1) / 2
            return MPFRDomainSamplers.uniformInterval(
                seed: 0xE021, count: half, low: -7.0, high: 7.0,
                anchors: [-6.0, -1.84, -0.84375, 0.84375, 1.84, 6.0]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE022, count: half, minExp: -1074, maxExp: 1023, signed: true, anchors: [0.0]
                )
        },
        goldenAnchors: [-6.5, -1.84, -0.84375, -0.0, 0.0, 0.84375, 1.84, 6.5]
    )

    private static let erfcProfile = MPFRUnaryAuditProfile(
        maxULP: 6,
        referenceEvaluator: { mpfr_ieee754_erfc($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.uniformInterval(
                seed: 0xE023, count: count, low: -7.0, high: 28.0,
                anchors: [-6.0, 0.0, 0.84375, 1.84, 4.5, 26.54, 27.2, 27.35]
            )
                + MPFRDomainSamplers.stratifiedExponents(
                    seed: 0xE123, count: Swift.max(1, count / 8), minExp: -1074, maxExp: 1023, signed: true, anchors: []
                )
        },
        goldenAnchors: [-6.0, 0.0, 0.84375, 1.84, 4.5, 26.54, 27.2, 27.35]
    )

    private static let tgammaProfile = MPFRUnaryAuditProfile(
        maxULP: 4,
        referenceEvaluator: { mpfr_ieee754_tgamma($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.gammaSamples(
                seed: 0xE024, count: count, minX: -175.0, maxX: 171.624,
                anchors: [-170.5, -10.5, -0.5, 0.5, 1.0, 8.0, 170.0, 171.624]
            )
        },
        goldenAnchors: [-171.5, -170.5, -24.821860057464534, -10.5, -0.5, 0.5, 1.0, 8.0, 171.624]
    )

    private static let lgammaProfile = MPFRUnaryAuditProfile(
        maxULP: 4,
        nearZeroAbsThreshold: 0.5,
        nearZeroAbsTolerance: 4.0 * Double.ulpOfOne,
        referenceEvaluator: { mpfr_ieee754_lgamma($0) },
        sampleGenerator: { count in
            MPFRDomainSamplers.gammaSamples(
                seed: 0xE025, count: count, minX: -200.0, maxX: 1.0e6,
                anchors: [-10.5, -2.7467848223885483, -1.5, -0.5, 0.5, 1.0, 1.5, 2.0, 8.0]
            )
        },
        goldenAnchors: [-100.5, -10.5, -1.5, -0.5, 0.5, 1.0, 1.5, 8.0, 1.0e100]
    )
}

// MARK: - Compile-Time Exhaustive Binary MPFR Audit Profiles (Zero default: Branches)

extension SIMDBinaryOperation {
    /// Exhaustive MPFR certification profile for every binary operation (zero `default:` branches).
    package var mpfrAuditProfile: MPFRBinaryAuditProfile {
        switch self {
        case .pow: Self.powProfile
        case .atan2: Self.atan2Profile
        case .hypot: Self.hypotProfile
        case .min: Self.minProfile
        case .max: Self.maxProfile
        case .minimum: Self.minimumProfile
        case .maximum: Self.maximumProfile
        case .step: Self.stepProfile
        }
    }

    private static let powProfile = MPFRBinaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { x, y in
            if x.isSignalingNaN || y.isSignalingNaN { return .nan }
            return mpfr_ieee754_pow(x, y)
        },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB001)
            var pairs: [(Double, Double)] = []
            pairs.reserveCapacity(count + 256)
            for idx in 0..<256 {
                let mid = 1.0 + (Double(idx) + 0.5) / 256.0
                let target = rng.nextSignedUnitDouble() * 1018.0
                let lm = Foundation.log2(mid)
                if lm != 0.0 { pairs.append((mid, target / lm)) }
                let exp = Int(rng.nextUInt64() % 2046) - 1022
                let carry = Double(sign: .plus, exponent: exp, significand: 2.0 - (1.0 / 512.0) * rng.nextUnitDouble())
                let lc = Foundation.log2(carry)
                if lc != 0.0 { pairs.append((carry, target / lc)) }
            }
            for _ in 0..<(count / 4) {
                let x = 0.01 + rng.nextUnitDouble() * 100.0
                if x == 1.0 { continue }
                pairs.append((x, (rng.nextSignedUnitDouble() * 1076.0) / Foundation.log2(x)))
            }
            for _ in 0..<(count / 4) {
                let x = 1.0 + rng.nextSignedUnitDouble() * 0.02
                if x <= 0.0 || x == 1.0 { continue }
                pairs.append((x, (rng.nextSignedUnitDouble() * 1076.0) / Foundation.log2(x)))
            }
            for _ in 0..<(count / 5) {
                let x = -(0.01 + rng.nextUnitDouble() * 10.0)
                switch rng.nextUInt64() % 3 {
                case 0:
                    pairs.append((x, Double(Int64(rng.nextUInt64() % 2000) - 1000)))

                case 1:
                    let nearNegOne = -(0.9999999999999 + rng.nextUnitDouble() * 2.0e-13)
                    pairs.append((nearNegOne, Double((1 << 52) + Int64(rng.nextUInt64() % 1000))))

                default:
                    pairs.append((x, Double(Int64(rng.nextUInt64() % 100) - 50) + 0.25))
                }
            }
            while pairs.count < count {
                pairs.append(
                    (
                        rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: false),
                        rng.nextSignedUnitDouble() * 4.0
                    ))
            }
            return pairs
        },
        goldenAnchors: [
            (2.0, 1023.0), (2.0, -1074.0), (1.0.nextUp, 1.0e18), (-2.0, -3.0),
            (1.0, Double(bitPattern: 0x7FF0_0000_0000_0001)),
            (Double(bitPattern: 0x7FF0_0000_0000_0001), 0.0),
            (1.0, Double(bitPattern: 0x7FF8_0000_0000_0042))
        ]
    )

    private static let atan2Profile = MPFRBinaryAuditProfile(
        maxULP: 2,
        referenceEvaluator: { y, x in mpfr_ieee754_atan2(y, x) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB002)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [
            (1.0, 1.0), (-1.0, -1.0), (0.0, -0.0), (-0.0, -0.0),
            (-4.0 * Double.leastNonzeroMagnitude, 2.0 * Double.leastNonzeroMagnitude),
            (Double.greatestFiniteMagnitude, Double.greatestFiniteMagnitude),
            (1.0e-300, 1.0e300)
        ]
    )

    private static let hypotProfile = MPFRBinaryAuditProfile(
        maxULP: 1,
        referenceEvaluator: { x, y in mpfr_ieee754_hypot(x, y) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB003)
            return (0..<count).map { idx in
                if idx.isMultiple(of: 2) {
                    let exp = Int(rng.nextUInt64() % 2098) - 1074
                    let a = Double(sign: .plus, exponent: exp, significand: 1.0 + rng.nextUnitDouble())
                    let b = Double(sign: .plus, exponent: exp, significand: 1.0 + rng.nextUnitDouble())
                    return ((rng.nextUInt64() & 1) == 0 ? a : -a, (rng.nextUInt64() & 2) == 0 ? b : -b)
                }
                return (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [
            (3.0, 4.0), (0x1.0p500, 0x1.0p500), (0x1.0p-450, 0x1.0p-450),
            (1.0e308, 1.0e308), (Double.leastNonzeroMagnitude, Double.leastNonzeroMagnitude),
            (.infinity, .nan)
        ]
    )

    private static let minProfile = MPFRBinaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMinimumNumber($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB004)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0),
            (Double(bitPattern: 0x7FF0_0000_0000_0001), 3.0)
        ]
    )

    private static let maxProfile = MPFRBinaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMaximumNumber($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB005)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0),
            (Double(bitPattern: 0x7FF0_0000_0000_0001), 3.0)
        ]
    )

    private static let minimumProfile = MPFRBinaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMinimum($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB007)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (3.0, .nan),
            (Double(bitPattern: 0x7FF0_0000_0000_0001), 3.0)
        ]
    )

    private static let maximumProfile = MPFRBinaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { SIMDExactReferenceOracles.ieeeMaximum($0, $1) },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB008)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [
            (-5.0, 0.0), (-0.0, 0.0), (0.0, -0.0), (.nan, 3.0), (3.0, .nan),
            (Double(bitPattern: 0x7FF0_0000_0000_0001), 3.0)
        ]
    )

    private static let stepProfile = MPFRBinaryAuditProfile(
        maxULP: 0,
        referenceEvaluator: { x, edge in x < edge ? 0.0 : 1.0 },
        sampleGenerator: { count in
            var rng = DeterministicSplitMix64(seed: 0xB006)
            return (0..<count).map { _ in
                (
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true),
                    rng.nextExponentDouble(minExp: -1074, maxExp: 1023, signed: true)
                )
            }
        },
        goldenAnchors: [(1.0.nextDown, 1.0), (1.0, 1.0), (1.0.nextUp, 1.0), (-0.0, 0.0), (.nan, 0.0)]
    )
}

// MARK: - Compile-Time Exhaustive Ternary & Dual-Unary MPFR Audit Profiles (Zero default: Branches)

extension SIMDTernaryOperation {
    /// Exhaustive certification profile for every ternary operation (zero `default:` branches).
    package var mpfrAuditProfile: MPFRTernaryAuditProfile {
        switch self {
        case .clamp:
            MPFRTernaryAuditProfile(
                maxULP: 0,
                referenceEvaluator: { x, lo, hi in
                    SIMDExactReferenceOracles.ieeeMinimumNumber(
                        SIMDExactReferenceOracles.ieeeMaximumNumber(x, lo), hi
                    )
                },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC001, count: count) },
                goldenAnchors: [(-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0), (.nan, -1.0, 1.0)]
            )

        case .clampPropagating:
            MPFRTernaryAuditProfile(
                maxULP: 0,
                referenceEvaluator: { x, lo, hi in
                    SIMDExactReferenceOracles.ieeeMinimum(
                        SIMDExactReferenceOracles.ieeeMaximum(x, lo), hi
                    )
                },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC004, count: count) },
                goldenAnchors: [
                    (-15.0, -10.0, 10.0), (0.0, -10.0, 10.0), (15.0, -10.0, 10.0),
                    (.nan, -1.0, 1.0), (0.0, .nan, 1.0), (0.0, -1.0, .nan)
                ]
            )

        case .mix:
            MPFRTernaryAuditProfile(
                maxULP: 0,
                referenceEvaluator: { a, b, t in a.addingProduct(t, b - a) },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC002, count: count) },
                goldenAnchors: [(1.0, 5.0, 0.0), (1.0, 5.0, 0.5), (1.0, 5.0, 1.0), (-10.0, 20.0, 0.25)]
            )

        case .smoothstep:
            MPFRTernaryAuditProfile(
                maxULP: 0,
                referenceEvaluator: { x, e0, e1 in
                    let raw = (x - e0) / (e1 - e0)
                    let u = SIMDExactReferenceOracles.ieeeMinimumNumber(
                        SIMDExactReferenceOracles.ieeeMaximumNumber(raw, 0.0), 1.0
                    )
                    return u * u * 3.0.addingProduct(-2.0, u)
                },
                sampleGenerator: { count in Self.ternarySamples(seed: 0xC003, count: count) },
                goldenAnchors: [(-1.0, 0.0, 1.0), (0.25, 0.0, 1.0), (0.5, 0.0, 1.0), (2.0, 0.0, 1.0)]
            )
        }
    }

    private static func ternarySamples(seed: UInt64, count: Int) -> [(Double, Double, Double)] {
        var rng = DeterministicSplitMix64(seed: seed)
        return (0..<count).map { _ in
            let a = rng.nextSignedUnitDouble() * 100.0
            let b = a + rng.nextUnitDouble() * 100.0
            let swap = (rng.nextUInt64() & 3) == 0
            let lo = swap ? b : a
            let hi = swap ? a : b
            let x = a + (rng.nextUnitDouble() * 3.0 - 1.0) * (b - a)
            return (x, lo, hi)
        }
    }
}

extension SIMDDualUnaryOperation {
    /// Exhaustive MPFR certification profile for every dual-output unary operation (zero `default:` branches).
    package var mpfrAuditProfile: MPFRDualUnaryAuditProfile {
        switch self {
        case .sincos:
            MPFRDualUnaryAuditProfile(
                maxULP: 2,
                referenceEvaluator: { x in
                    var sinOut = 0.0
                    var cosOut = 0.0
                    mpfr_ieee754_sincos(x, &sinOut, &cosOut)
                    return (first: sinOut, second: cosOut)
                },
                sampleGenerator: { count in
                    MPFRDomainSamplers.stratifiedExponents(
                        seed: 0xD001, count: count, minExp: -1074, maxExp: 1023, signed: true,
                        anchors: MPFRDomainSamplers.trigCriticalAnchors
                    )
                },
                goldenAnchors: MPFRDomainSamplers.trigCriticalAnchors
            )

        case .sincospi:
            MPFRDualUnaryAuditProfile(
                maxULP: 2,
                referenceEvaluator: { x in
                    var sinOut = 0.0
                    var cosOut = 0.0
                    mpfr_ieee754_sincospi(x, &sinOut, &cosOut)
                    return (first: sinOut, second: cosOut)
                },
                sampleGenerator: { count in
                    MPFRDomainSamplers.stratifiedExponents(
                        seed: 0xD002, count: count, minExp: -1074, maxExp: 1023, signed: true,
                        anchors: MPFRDomainSamplers.piTrigCriticalAnchors
                    )
                },
                goldenAnchors: MPFRDomainSamplers.piTrigCriticalAnchors
            )
        }
    }
}
