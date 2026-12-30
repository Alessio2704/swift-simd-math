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
    name: "simd-coverage",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .target(
            name: "SIMDCoverageCore",
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "SIMDCoverage",
            dependencies: [
                "SIMDCoverageCore"
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SIMDCoverageTests",
            dependencies: [
                "SIMDCoverageCore"
            ],
            swiftSettings: swiftSettings
        )
    ]
)
