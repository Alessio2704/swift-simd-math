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

#if os(macOS)
    let boostIncludeFlags = ["-isystem", "/opt/homebrew/include", "-isystem", "/usr/local/include"]
#else
    let boostIncludeFlags: [String] = []
#endif

let package = Package(
    name: "simd-audit",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(path: "../..")
    ],
    targets: [
        .systemLibrary(
            name: "CGMP",
            pkgConfig: "gmp",
            providers: [
                .brew(["gmp"]),
                .apt(["libgmp-dev"]),
                .yum(["gmp-devel"])
            ]
        ),
        .systemLibrary(
            name: "CMPFR",
            pkgConfig: "mpfr",
            providers: [
                .brew(["mpfr"]),
                .apt(["libmpfr-dev"]),
                .yum(["mpfr-devel"])
            ]
        ),
        .target(
            name: "CMPFRBridge",
            dependencies: ["CGMP", "CMPFR"],
            linkerSettings: [
                .linkedLibrary("mpfr", .when(platforms: [.windows])),
                .linkedLibrary("gmp", .when(platforms: [.windows]))
            ]
        ),
        .target(
            name: "CBoostMPFRBridge",
            dependencies: ["CGMP", "CMPFR"],
            cxxSettings: [
                .define("_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", .when(platforms: [.windows])),
                .unsafeFlags(["-O3"] + boostIncludeFlags)
            ],
            linkerSettings: [
                .linkedLibrary("mpfr", .when(platforms: [.windows])),
                .linkedLibrary("gmp", .when(platforms: [.windows])),
                .linkedLibrary("m", .when(platforms: [.linux]))
            ]
        ),
        .target(
            name: "SIMDAuditCore",
            dependencies: [
                "CMPFRBridge",
                "CBoostMPFRBridge",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SIMDTesting", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "SIMDAudit",
            dependencies: [
                "CMPFRBridge",
                "SIMDAuditCore",
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SIMDAuditTests",
            dependencies: [
                "CMPFRBridge",
                "CBoostMPFRBridge",
                "SIMDAuditCore",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SIMDTesting", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        )
    ],
    cxxLanguageStandard: .cxx17
)
