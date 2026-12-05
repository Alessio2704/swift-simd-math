// swift-tools-version: 6.0
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility")
]

#if os(Linux)
    let targets: [Target] = [
        .systemLibrary(
            name: "CSLEEF",
            pkgConfig: "sleef",
            providers: [
                .apt(["libsleef-dev"]),
                .brew(["sleef"])
            ]
        ),
        .target(
            name: "CSLEEFBridge",
            dependencies: ["CSLEEF"],
            linkerSettings: [.linkedLibrary("m", .when(platforms: [.linux]))]
        ),
        .target(
            name: "SIMDBenchCore",
            dependencies: [
                "CSLEEFBridge",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "SIMDBench",
            dependencies: [
                "SIMDBenchCore",
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SIMDBenchTests",
            dependencies: [
                "CSLEEFBridge",
                "SIMDBenchCore",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        )
    ]
#else
    let targets: [Target] = [
        .target(
            name: "SIMDBenchCore",
            dependencies: [
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "SIMDBench",
            dependencies: [
                "SIMDBenchCore",
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SIMDBenchTests",
            dependencies: [
                "SIMDBenchCore",
                .product(name: "SwiftSIMDMath", package: "swift-simd-math"),
                .product(name: "_SwiftSIMDMathTestSupport", package: "swift-simd-math")
            ],
            swiftSettings: swiftSettings
        )
    ]
#endif

let package = Package(
    name: "simd-bench",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(path: "../..")
    ],
    targets: targets
)
