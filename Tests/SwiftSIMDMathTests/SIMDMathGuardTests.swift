import Foundation
import SwiftSIMDMathTestSupport
import Testing

// MARK: - Architecture & Tool Pipeline Guards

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

        #expect(
            checkBuild.contains("Tools/*/Package.swift"),
            "check-build.sh must dynamically discover Tools/*/Package.swift")
        #expect(
            checkBuild.contains("FORMAT_PATHS") && checkBuild.contains("$tool_rel/Sources")
                && checkBuild.contains("$tool_rel/Tests"),
            "check-build.sh must dynamically wire tool Sources and Tests into FORMAT_PATHS")
        #expect(
            checkBuild.contains("--package-path") && checkBuild.contains("-index-store-path")
                && checkBuild.contains("periphery scan"),
            "check-build.sh must build tools with --package-path/-index-store-path and run periphery scan")
        #expect(
            checkTest.contains("Tools/*/Package.swift") && checkTest.contains("--package-path"),
            "check-test.sh must dynamically discover Tools/*/Package.swift and build/test with --package-path")

        for toolName in toolPackages {
            let peripheryURL = root.appendingPathComponent("Tools/\(toolName)/.periphery.yml")
            #expect(
                FileManager.default.fileExists(atPath: peripheryURL.path),
                "Tools/\(toolName)/.periphery.yml is missing")
            let peripheryConfig = try String(contentsOf: peripheryURL, encoding: .utf8)
            #expect(
                peripheryConfig.contains("strict: true"),
                "Tools/\(toolName)/.periphery.yml must set strict: true")
            #expect(
                peripheryConfig.contains("report_include:") && peripheryConfig.contains("Sources/**")
                    && peripheryConfig.contains("Tests/**"),
                "Tools/\(toolName)/.periphery.yml must scope report_include to Sources/** and Tests/**")
        }
    }

    private static func repositoryRoot(testFilePath: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(testFilePath)")
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}

// MARK: - Public API to Operation Catalog Coverage Guard

@Suite("SIMDMath Public API to Operation Catalog Coverage Guard")
struct SIMDMathCatalogCoverageTests {
    struct DiscoveredOperation {
        var categories: Set<SIMDOperationCategory> = []
        var hasUnsupportedSignature = false
        var widths: Set<String> = []
        var unknownWidths: Set<String> = []
    }

    static let requiredWidths = Set(SIMDEvaluationWidth.allCases.map(\.swiftTypeName))

    @Test("Every public SIMDMath operation matches its catalog enum, category, and exact SIMDVectorWidth set")
    func verifyEveryPublicOperationIsCataloged() throws {
        let sourcesDir = Self.swiftSIMDMathSourcesDirectory()
        let swiftFiles = Self.collectSwiftSourceFiles(in: sourcesDir)
        #expect(!swiftFiles.isEmpty, "Expected Swift source files in \(sourcesDir.path)")

        let discovered = try Self.discoverPublicOperations(in: swiftFiles)
        #expect(!discovered.isEmpty, "Expected public SIMDMath operations in \(sourcesDir.path)")

        var catalogByCategory: [SIMDOperationCategory: Set<String>] = [:]
        var allCatalogNames: Set<String> = []
        var totalCatalogCases = 0
        for category in SIMDOperationCategory.allCases {
            let names = Self.catalogNames(for: category)
            #expect(!names.isEmpty, "Category '\(category.rawValue)' must declare at least one operation")
            catalogByCategory[category] = names
            allCatalogNames.formUnion(names)
            totalCatalogCases += names.count
        }
        #expect(allCatalogNames.count == totalCatalogCases, "Duplicate operation rawValue detected across catalogs")
        #expect(totalCatalogCases == SIMDOperationCategory.totalOperationCount)

        for (name, info) in discovered.sorted(by: { $0.key < $1.key }) {
            #expect(
                info.unknownWidths.isEmpty,
                "Public operation '\(name)' declares uncataloged lane width(s) \(info.unknownWidths.sorted()) — add to `SIMDVectorWidth` and implement across all operations"
            )
            #expect(
                info.widths == Self.requiredWidths,
                "Public operation '\(name)' must expose \(Self.requiredWidths.sorted()) overloads (found: \(info.widths.sorted()))"
            )
            if info.hasUnsupportedSignature {
                Issue.record(
                    "Public func '\(name)' uses an unsupported signature — add a new case to `SIMDOperationCategory` and its catalog enum"
                )
                continue
            }
            #expect(
                info.categories.count == 1,
                "Public operation '\(name)' has ambiguous/mixed categories: \(info.categories.map(\.rawValue).sorted())"
            )
            guard let category = info.categories.first, let names = catalogByCategory[category] else { continue }
            #expect(
                names.contains(name),
                "Uncataloged \(category.rawValue) public func '\(name)' — add `case \(name)` to its catalog enum"
            )
        }

        let missingFromSources = allCatalogNames.subtracting(discovered.keys).sorted()
        #expect(
            missingFromSources.isEmpty,
            "Catalog enum cases missing public static func definitions in Sources/SwiftSIMDMath: \(missingFromSources)"
        )
    }
}

extension SIMDMathCatalogCoverageTests {
    private static func catalogNames(for category: SIMDOperationCategory) -> Set<String> {
        switch category {
        case .unary: Set(SIMDUnaryOperation.allCases.map(\.rawValue))
        case .binary: Set(SIMDBinaryOperation.allCases.map(\.rawValue))
        case .ternary: Set(SIMDTernaryOperation.allCases.map(\.rawValue))
        case .dualUnary: Set(SIMDDualUnaryOperation.allCases.map(\.rawValue))
        }
    }

    private static func swiftSIMDMathSourcesDirectory(testFilePath: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(testFilePath)").deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/SwiftSIMDMath", isDirectory: true)
    }

    private static func collectSwiftSourceFiles(in directory: URL) -> [URL] {
        guard
            let enumerator = FileManager.default.enumerator(
                at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
            )
        else { return [] }
        return enumerator.compactMap { ($0 as? URL).flatMap { $0.pathExtension == "swift" ? $0 : nil } }
            .sorted { lhs, rhs in lhs.path < rhs.path }
    }

    private static func discoverPublicOperations(in files: [URL]) throws -> [String: DiscoveredOperation] {
        let sources = try files.map { file in
            (fileName: file.lastPathComponent, source: try String(contentsOf: file, encoding: .utf8))
        }
        return try Self.discoverPublicOperations(inSources: sources)
    }

    static func discoverPublicOperations(
        inSources sources: [(fileName: String, source: String)]
    ) throws -> [String: DiscoveredOperation] {
        let signatureRegex = try NSRegularExpression(
            pattern:
                #"(?:public\s+static|static\s+public|public)\s+func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)\s*->\s*([^{]+)"#,
            options: [.dotMatchesLineSeparators]
        )
        let anyPublicFuncRegex = try NSRegularExpression(
            pattern: #"(?:public\s+static|static\s+public|public)\s+func\s+([A-Za-z_][A-Za-z0-9_]*)"#
        )
        let widthRegex = try NSRegularExpression(pattern: #"SIMD\d+<\s*[A-Za-z0-9_]+\s*>"#)
        var ops: [String: DiscoveredOperation] = [:]

        for entryFile in sources {
            let stripped = try Self.stripComments(from: entryFile.source)
            let nsText = stripped as NSString
            let fullRange = NSRange(location: 0, length: nsText.length)

            let allMatches = anyPublicFuncRegex.matches(in: stripped, range: fullRange)
            let sigMatches = signatureRegex.matches(in: stripped, range: fullRange)
            #expect(
                allMatches.count == sigMatches.count,
                "Found public func in \(entryFile.fileName) without an explicit `-> ReturnType` SIMD signature"
            )

            for match in sigMatches {
                let name = nsText.substring(with: match.range(at: 1))
                let params = nsText.substring(with: match.range(at: 2))
                let ret = nsText.substring(with: match.range(at: 3)).trimmingCharacters(in: .whitespacesAndNewlines)

                var entry = ops[name] ?? DiscoveredOperation()
                if let category = Self.classifyCategory(params: params, returnType: ret) {
                    entry.categories.insert(category)
                } else {
                    entry.hasUnsupportedSignature = true
                }
                let foundWidths = Self.extractSIMDWidths(in: ret, regex: widthRegex)
                if foundWidths.isEmpty {
                    if Self.isScalarDoubleReturn(ret) {
                        entry.widths.insert("Double")
                    } else {
                        entry.unknownWidths.insert(ret)
                    }
                } else {
                    for width in foundWidths {
                        if Self.requiredWidths.contains(width) {
                            entry.widths.insert(width)
                        } else {
                            entry.unknownWidths.insert(width)
                        }
                    }
                }
                ops[name] = entry
            }
        }
        return ops
    }

    static func classifyCategory(params: String, returnType: String) -> SIMDOperationCategory? {
        let paramCount = topLevelElementCount(in: params)
        let isTuple = returnType.hasPrefix("(") && returnType.hasSuffix(")")
        let returnCount = isTuple ? topLevelElementCount(in: String(returnType.dropFirst().dropLast())) : 1
        switch (paramCount, returnCount) {
        case (1, 1): return .unary
        case (2, 1): return .binary
        case (3, 1): return .ternary
        case (1, 2): return .dualUnary
        default: return nil
        }
    }

    private static func topLevelElementCount(in list: String) -> Int {
        var count = 0
        var hasToken = false
        var depth = 0
        for ch in list {
            if ch == "(" || ch == "<" || ch == "[" {
                depth += 1
            } else if ch == ")" || ch == ">" || ch == "]" {
                depth = max(0, depth - 1)
            } else if ch == ",", depth == 0 {
                if hasToken { count += 1 }
                hasToken = false
                continue
            }
            if !ch.isWhitespace { hasToken = true }
        }
        return hasToken ? count + 1 : count
    }

    private static func extractSIMDWidths(in returnType: String, regex: NSRegularExpression) -> [String] {
        let nsRet = returnType as NSString
        return regex.matches(in: returnType, range: NSRange(location: 0, length: nsRet.length)).map { match in
            nsRet.substring(with: match.range).replacingOccurrences(of: " ", with: "")
        }
    }

    private static func isScalarDoubleReturn(_ returnType: String) -> Bool {
        let trimmed = returnType.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "Double" { return true }
        guard trimmed.hasPrefix("("), trimmed.hasSuffix(")") else { return false }
        let inner = String(trimmed.dropFirst().dropLast())
        let elements = inner.split(separator: ",").map { part in
            let seg = part.split(separator: ":").last ?? part
            return seg.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return !elements.isEmpty && elements.allSatisfy { $0 == "Double" }
    }

    private static func stripComments(from source: String) throws -> String {
        let blockRegex = try NSRegularExpression(pattern: #"/\*.*?\*/"#, options: [.dotMatchesLineSeparators])
        let lineRegex = try NSRegularExpression(pattern: #"//[^\n]*"#)
        let withoutBlocks = blockRegex.stringByReplacingMatches(
            in: source,
            range: NSRange(location: 0, length: (source as NSString).length),
            withTemplate: ""
        )
        return lineRegex.stringByReplacingMatches(
            in: withoutBlocks,
            range: NSRange(location: 0, length: (withoutBlocks as NSString).length),
            withTemplate: ""
        )
    }
}
