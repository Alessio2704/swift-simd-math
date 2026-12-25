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
    name: "mpfr-audit",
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
            name: "MPFRAuditCore",
            dependencies: [
                "CMPFRBridge",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SIMDIEEE754Testing", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "MPFRAudit",
            dependencies: [
                "CMPFRBridge",
                "MPFRAuditCore",
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "MPFRAuditTests",
            dependencies: [
                "CMPFRBridge",
                "MPFRAuditCore",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SIMDIEEE754Testing", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        )
    ]
)
