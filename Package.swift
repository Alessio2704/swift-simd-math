// swift-tools-version: 6.0
import PackageDescription

let baseSwiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault")
]
#if compiler(>=6.1)
    let swiftSettings = baseSwiftSettings + [.enableUpcomingFeature("MemberImportVisibility")]
#else
    let swiftSettings = baseSwiftSettings
#endif

let package = Package(
    name: "swift-simd-math",
    products: [
        .library(name: "SwiftSIMDMath", targets: ["SwiftSIMDMath"]),
        // Zero-dependency IEEE-754 Binary64 and ULP neighborhood testing utilities.
        .library(name: "_SIMDIEEE754Testing", targets: ["_SIMDIEEE754Testing"]),
        // Internal testing/certification support consumed by Tools/MPFRAudit; not part of the public API.
        .library(name: "_SwiftSIMDMathTestSupport", targets: ["SwiftSIMDMathTestSupport"])
    ],
    targets: [
        .target(
            name: "SwiftSIMDMath",
            swiftSettings: swiftSettings
        ),
        .target(
            name: "_SIMDIEEE754Testing",
            swiftSettings: swiftSettings
        ),
        .target(
            name: "SwiftSIMDMathTestSupport",
            dependencies: ["SwiftSIMDMath", "_SIMDIEEE754Testing"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "_SIMDIEEE754TestingTests",
            dependencies: ["_SIMDIEEE754Testing"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SwiftSIMDMathTests",
            dependencies: ["SwiftSIMDMath", "SwiftSIMDMathTestSupport", "_SIMDIEEE754Testing"],
            swiftSettings: swiftSettings
        )
    ]
)
