import Foundation
import Testing

@Suite("SIMDMath Architecture & Tool Pipeline Guards")
struct SIMDMathArchitectureGuardTests {
    @Test("Every tool package under Tools/ is wired into check-build.sh and check-test.sh")
    func verifyAllToolsAreWiredIntoBuildAndTestScripts() throws {
        let root = Self.repositoryRoot()
        let toolsDir = root.appendingPathComponent("Tools", isDirectory: true)
        let entries = try FileManager.default.contentsOfDirectory(
            at: toolsDir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        )
        let toolPackages = entries.filter { dir in
            FileManager.default.fileExists(atPath: dir.appendingPathComponent("Package.swift").path)
        }.map(\.lastPathComponent).sorted()
        #expect(!toolPackages.isEmpty, "Expected at least one tool package under Tools/")

        let checkBuild = try String(contentsOf: root.appendingPathComponent("scripts/check-build.sh"), encoding: .utf8)
        let checkTest = try String(contentsOf: root.appendingPathComponent("scripts/check-test.sh"), encoding: .utf8)
        for toolName in toolPackages {
            let relPath = "Tools/\(toolName)"
            #expect(checkBuild.contains("\(relPath)/Sources"), "\(relPath) missing from FORMAT_PATHS in check-build.sh")
            #expect(
                checkBuild.contains("\(relPath)/Tests"), "\(relPath)/Tests missing from FORMAT_PATHS in check-build.sh")
            #expect(
                checkBuild.contains("--package-path \"$REPO_ROOT/\(relPath)\""),
                "\(relPath) missing build in check-build.sh")
            #expect(checkTest.contains(relPath), "\(relPath) missing from check-test.sh")
        }
    }

    @Test("SIMDBenchMain derives printed widths and evaluation counts dynamically from SIMDVectorWidth")
    func verifySIMDBenchMainHasNoHardcodedWidthBanner() throws {
        let root = Self.repositoryRoot()
        let mainPath = root.appendingPathComponent("Tools/SIMDBench/Sources/SIMDBench/SIMDBenchMain.swift")
        let source = try String(contentsOf: mainPath, encoding: .utf8)
        #expect(source.contains("SIMDVectorWidth.allCases"))
        #expect(
            !source.contains("Widths: 2, 4, 8"),
            "SIMDBenchMain must derive printed widths from SIMDVectorWidth.allCases")
        #expect(!source.contains("ops x 3"), "SIMDBenchMain must derive lane count from SIMDVectorWidth.allCases")
    }

    private static func repositoryRoot(testFilePath: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(testFilePath)")
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}
