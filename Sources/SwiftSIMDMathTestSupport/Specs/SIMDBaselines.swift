// MARK: - Hardware Complexity, Platform & External Reference Baselines

/// Single-source-of-truth hardware complexity classification for every cataloged operation.
///
/// - `.hardwareTrivial`: lowers directly to a handful of native hardware/NEON instructions,
///   where `~1.00x` parity against vendor intrinsics is the physical ceiling and microbenchmark
///   jitter dominates ratios. Orthogonal to `maxULP` (numerical accuracy is enforced by each
///   operation's spec contract, not by hardware complexity).
/// - `.algorithmic`: non-trivial mathematical kernel (transcendental, polynomial, table-driven,
///   or iterative), where `SIMDBench` flags low headroom (`< 1.10x`) as `[WARN]`.
public enum SIMDHardwareComplexity: Sendable, Equatable, CaseIterable {
    case hardwareTrivial
    case algorithmic
}

/// Operating system platform targeted by external quality and performance baselines.
public enum SIMDTargetPlatform: String, Sendable, CaseIterable, Hashable {
    case macOS
    case linux
    case windows

    public static var current: Self {
        #if os(macOS)
            .macOS
        #elseif os(Linux)
            .linux
        #elseif os(Windows)
            .windows
        #else
            #error("Unsupported target platform")
        #endif
    }
}

/// Authoritative accuracy reference baseline used by `Tools/SIMDAudit` for a cataloged operation.
public enum SIMDQualityBaseline: String, Sendable, CaseIterable, Equatable {
    /// Raw GNU MPFR (`mpfr.h`, 256-bit rounding).
    case mpfr
    /// Boost.Math evaluated on a 50-digit (~166-bit) GNU MPFR multiprecision backend.
    case boostMPFR
    /// Exact algebraic / IEEE-754-2019 specification (`SIMDExactReferenceOracles`).
    case exactIEEE754

    public var displayTag: String {
        switch self {
        case .mpfr: "MPFR"
        case .boostMPFR: "Boost"
        case .exactIEEE754: "Exact"
        }
    }

    public var maxAllowedContractULP: UInt64 {
        switch self {
        case .exactIEEE754: 0
        case .mpfr: 2
        case .boostMPFR: 256
        }
    }
}

/// Whether a concrete performance baseline executes vectorized SIMD or scalar-only code.
public enum SIMDPerformanceBaselineVectorization: String, Sendable, Equatable {
    /// Native SIMD vector baseline (compared head-to-head per SIMD width `SIMD2`/`SIMD4`/`SIMD8`).
    case vectorized
    /// Scalar-only baseline (benchmarked scalar `Double` vs scalar C/C++, plus SIMD width scaling vs `Double`).
    case scalarOnly
}

/// Concrete external performance baseline resolved for a specific OS/architecture.
public enum SIMDPerformanceBaseline: String, Sendable, CaseIterable, Equatable {
    case appleSIMD = "Apple"
    case sleef = "SLEEF"
    case neon = "NEON"
    case avx2 = "AVX2"
    case boostMath = "Boost"

    public var vectorization: SIMDPerformanceBaselineVectorization {
        switch self {
        case .appleSIMD, .sleef, .neon, .avx2: .vectorized
        case .boostMath: .scalarOnly
        }
    }
}

/// Authoritative throughput baseline family used by `Tools/SIMDBench` for a cataloged operation.
public enum SIMDPerformanceBaselineFamily: String, Sendable, CaseIterable, Equatable {
    /// Apple `<simd/simd.h>` (macOS) or SLEEF inline headers (Linux/Windows).
    case vectorMath
    /// Apple `<simd/simd.h>` (macOS) or native NEON/AVX2 intrinsics (Linux/Windows).
    case hardwareIntrinsic
    /// Boost.Math C++ `double` reference implementations (scalar-only, cross-platform).
    case boostMath

    public func resolvedBaseline(for platform: SIMDTargetPlatform = .current) -> SIMDPerformanceBaseline {
        switch self {
        case .vectorMath:
            switch platform {
            case .macOS: .appleSIMD
            case .linux, .windows: .sleef
            }

        case .hardwareIntrinsic:
            switch platform {
            case .macOS:
                .appleSIMD

            case .linux, .windows:
                #if arch(x86_64)
                    .avx2
                #else
                    .neon
                #endif
            }

        case .boostMath:
            .boostMath
        }
    }
}
