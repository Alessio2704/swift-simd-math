#if !arch(arm64)
    #error("SwiftSIMDMath is only verified and supported on arm64.")
#endif

/// Namespace for pure-Swift, cross-platform IEEE-754 SIMD mathematical kernels.
public enum SIMDMath {}
