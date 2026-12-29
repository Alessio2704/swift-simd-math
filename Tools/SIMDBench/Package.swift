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

#if (os(Linux) || os(Windows)) && arch(x86_64)
    let baselineCSettings: [CSetting] = [
        .unsafeFlags(["-mavx2", "-mfma"]),
        .unsafeFlags(["-O3"], .when(configuration: .release))
    ]
#else
    let baselineCSettings: [CSetting] = [
        .unsafeFlags(["-O3"], .when(configuration: .release))
    ]
#endif

#if os(macOS)
    let boostIncludeFlags = ["-isystem", "/opt/homebrew/include", "-isystem", "/usr/local/include"]
#else
    let boostIncludeFlags: [String] = []
#endif

let package = Package(
    name: "simd-bench",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(path: "../..")
    ],
    targets: [
        .target(
            name: "CBaselineBridge",
            cSettings: baselineCSettings,
            linkerSettings: [.linkedLibrary("m", .when(platforms: [.linux]))]
        ),
        .target(
            name: "CBoostBaselineBridge",
            cxxSettings: [
                .define("_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", .when(platforms: [.windows])),
                .unsafeFlags(["-O3"] + boostIncludeFlags)
            ],
            linkerSettings: [.linkedLibrary("m", .when(platforms: [.linux]))]
        ),
        .target(
            name: "SIMDBenchCore",
            dependencies: [
                "CBaselineBridge",
                "CBoostBaselineBridge",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SIMDTesting", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "SIMDBench",
            dependencies: [
                "SIMDBenchCore",
                .product(name: "_SIMDTesting", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SIMDBenchTests",
            dependencies: [
                "SIMDBenchCore",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SIMDTesting", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        )
    ],
    cxxLanguageStandard: .cxx17
)
