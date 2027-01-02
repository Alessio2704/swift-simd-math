import Foundation
import SwiftSIMDMathTestSupport
import Testing
import _SIMDTesting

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

        let common = try String(contentsOf: root.appendingPathComponent("scripts/common.sh"), encoding: .utf8)
        let checkBuild = try String(contentsOf: root.appendingPathComponent("scripts/check-build.sh"), encoding: .utf8)
        let checkTest = try String(contentsOf: root.appendingPathComponent("scripts/check-test.sh"), encoding: .utf8)

        #expect(
            checkBuild.contains("common.sh") && checkBuild.contains("discover_tool_packages"),
            "check-build.sh must source common.sh and call discover_tool_packages")
        #expect(
            checkTest.contains("common.sh") && checkTest.contains("discover_tool_packages"),
            "check-test.sh must source common.sh and call discover_tool_packages")
        #expect(
            common.contains("Tools/*/Package.swift"),
            "scripts/common.sh must dynamically discover Tools/*/Package.swift")
        #expect(
            checkBuild.contains("FORMAT_PATHS") && checkBuild.contains("$tool_rel/Sources")
                && checkBuild.contains("$tool_rel/Tests"),
            "check-build.sh must dynamically wire tool Sources and Tests into FORMAT_PATHS")
        #expect(
            common.contains("--package-path") && common.contains("-index-store-path")
                && checkBuild.contains("build_package_with_index") && checkBuild.contains("periphery scan"),
            "check-build.sh must build tools via common.sh with --package-path/-index-store-path and run periphery scan"
        )
        #expect(
            checkTest.contains("build_package_with_index") && checkTest.contains("--package-path"),
            "check-test.sh must build tools via common.sh and test/run with --package-path")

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

    @Test("SIMDMathPropertyTests remains strictly spec-driven with no ad-hoc suites or magic float tables")
    func verifyPropertyTestsRemainSpecDriven() throws {
        let root = Self.repositoryRoot()
        let fileURL = root.appendingPathComponent("Tests/SwiftSIMDMathTests/SIMDMathPropertyTests.swift")
        let stripped = try SIMDMathCatalogCoverageTests.stripComments(
            from: String(contentsOf: fileURL, encoding: .utf8))
        let nsText = stripped as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)

        let suiteRegex = try NSRegularExpression(pattern: #"@Suite\s*\("#)
        #expect(
            suiteRegex.numberOfMatches(in: stripped, range: fullRange) == 1,
            "SIMDMathPropertyTests.swift must contain exactly one @Suite (no ad-hoc suites)"
        )

        let testAttrRegex = try NSRegularExpression(pattern: #"@Test\s*\("#)
        for match in testAttrRegex.matches(in: stripped, range: fullRange) {
            let start = match.range.location
            let tail = nsText.substring(from: start)
            let parenEnd = tail.firstIndex(of: ")") ?? tail.endIndex
            let header = String(tail[..<parenEnd])
            #expect(
                header.contains("arguments:"),
                "Every @Test in SIMDMathPropertyTests.swift must be parameterized with arguments:"
            )
        }

        let magicFloatArrayRegex = try NSRegularExpression(
            pattern: #":\s*\[(?:Double|\([^)]*Double[^)]*\))\]\s*=\s*\[\s*[^\]\s]"#
        )
        #expect(
            magicFloatArrayRegex.firstMatch(in: stripped, range: fullRange) == nil,
            "SIMDMathPropertyTests.swift must not embed hardcoded Double array literals"
        )
    }

    @Test("All inline Error-Free Transformations in Sources/SwiftSIMDMath use shared EFT helpers")
    func verifyNoInlineErrorFreeTransformationsOutsideCore() throws {
        let root = Self.repositoryRoot()
        let sourcesDir = root.appendingPathComponent("Sources/SwiftSIMDMath", isDirectory: true)
        let swiftFiles = SIMDMathCatalogCoverageTests.collectSwiftSourceFiles(in: sourcesDir)
        #expect(!swiftFiles.isEmpty, "Expected Swift source files in \(sourcesDir.path)")

        let twoProdRegex = try NSRegularExpression(pattern: #"\(-(\w+)\)\.addingProduct\("#)
        let knuthRegex = try NSRegularExpression(pattern: #"\([\w.\[\]]+\s*-\s*\([\w.\[\]]+\s*-\s*[\w.\[\]]+\)\)"#)
        let fastTwoSumARegex = try NSRegularExpression(
            pattern: #"\(([\w.\[\]]+)\s*-\s*([\w.\[\]]+)\)\s*\+\s*([\w.\[\]]+)"#)
        let fastTwoSumBRegex = try NSRegularExpression(
            pattern: #"([\w.\[\]]+)\s*-\s*\(([\w.\[\]]+)\s*-\s*([\w.\[\]]+)\)"#)
        var violations: [String] = []

        for fileURL in swiftFiles where fileURL.lastPathComponent != "SIMD+ErrorFreeTransforms.swift" {
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            let lines = content.components(separatedBy: "\n")
            for (index, rawLine) in lines.enumerated() {
                let code = rawLine.components(separatedBy: "//").first ?? ""
                let trimmed = code.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty { continue }
                let fullRange = NSRange(trimmed.startIndex..., in: trimmed)
                let lookback = lines[max(0, index - 4)..<index].joined(separator: "\n")

                if let match = twoProdRegex.firstMatch(in: trimmed, range: fullRange),
                    let varRange = Range(match.range(at: 1), in: trimmed)
                {
                    let prodVar = String(trimmed[varRange])
                    let assignRegex = try NSRegularExpression(pattern: #"\b\#(prodVar)\s*=\s*.*\*"#)
                    let lookRange = NSRange(lookback.startIndex..., in: lookback)
                    if assignRegex.firstMatch(in: lookback, range: lookRange) != nil {
                        violations.append("\(fileURL.lastPathComponent):\(index + 1) [twoProd]: \(trimmed)")
                    }
                }
                if knuthRegex.firstMatch(in: trimmed, range: fullRange) != nil {
                    violations.append("\(fileURL.lastPathComponent):\(index + 1) [twoSum/twoDiff]: \(trimmed)")
                }
                if let match = fastTwoSumARegex.firstMatch(in: trimmed, range: fullRange),
                    let aRange = Range(match.range(at: 1), in: trimmed),
                    let hiRange = Range(match.range(at: 2), in: trimmed),
                    let bRange = Range(match.range(at: 3), in: trimmed),
                    Self.lookbackDefinesSum(
                        lookback, hi: String(trimmed[hiRange]), a: String(trimmed[aRange]), b: String(trimmed[bRange]))
                {
                    violations.append("\(fileURL.lastPathComponent):\(index + 1) [fastTwoSum]: \(trimmed)")
                }
                if let match = fastTwoSumBRegex.firstMatch(in: trimmed, range: fullRange),
                    let bRange = Range(match.range(at: 1), in: trimmed),
                    let hiRange = Range(match.range(at: 2), in: trimmed),
                    let aRange = Range(match.range(at: 3), in: trimmed),
                    Self.lookbackDefinesSum(
                        lookback, hi: String(trimmed[hiRange]), a: String(trimmed[aRange]), b: String(trimmed[bRange]))
                {
                    violations.append("\(fileURL.lastPathComponent):\(index + 1) [fastTwoSum-B]: \(trimmed)")
                }
            }
        }

        #expect(
            violations.isEmpty,
            "Found inline EFT patterns outside Core/SIMD+ErrorFreeTransforms.swift:\n\(violations.joined(separator: "\n"))"
        )
    }

    private static func lookbackDefinesSum(_ lookback: String, hi: String, a: String, b: String) -> Bool {
        let escapedHi = NSRegularExpression.escapedPattern(for: hi)
        let escapedA = NSRegularExpression.escapedPattern(for: a)
        let escapedB = NSRegularExpression.escapedPattern(for: b)
        let pattern = #"\b\#(escapedHi)\s*=\s*(\#(escapedA)\s*\+\s*\#(escapedB)|\#(escapedB)\s*\+\s*\#(escapedA))\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: lookback, range: NSRange(lookback.startIndex..., in: lookback)) != nil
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

    @Test("Every operation's regimeContract matches source branch structure and pointsOfInterest")
    func verifyColdPathContractsMatchSourcesAndAnchors() throws {
        let sourcesDir = Self.swiftSIMDMathSourcesDirectory()
        let swiftFiles = Self.collectSwiftSourceFiles(in: sourcesDir)
        let discovery = try Self.discoverBranchedOperations(in: swiftFiles)
        try Self.verifyNoForgedThresholdsInSpecs(sourcesDir: sourcesDir)

        for op in SIMDOperation.allCases {
            let meta = op.specMetadata
            #expect(
                meta.maxULP <= meta.qualityBaseline.maxAllowedContractULP,
                "\(op.rawValue) maxULP (\(meta.maxULP)) exceeds \(meta.qualityBaseline.displayTag) ceiling (\(meta.qualityBaseline.maxAllowedContractULP))"
            )
        }

        for category in SIMDOperationCategory.allCases {
            switch category {
            case .unary:
                for op in SIMDUnaryOperation.allCases {
                    let domain = op.spec.mathProperties.domain
                    Self.verifyColdContract(
                        name: op.rawValue, contract: op.spec.regimeContract, discovery: discovery
                    ) { domain.sampleFullDomain(rng: &$0) }
                    let anchorBits = Set(op.spec.pointsOfInterest.map(\.bitPattern))
                    for probe in op.spec.allCutoffs.flatMap(\.probes) where domain.contains(probe) {
                        #expect(
                            anchorBits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid cutoff probe \(probe)"
                        )
                    }
                }

            case .binary:
                for op in SIMDBinaryOperation.allCases {
                    let domain = op.spec.mathProperties.domain
                    Self.verifyColdContract(
                        name: op.rawValue, contract: op.spec.regimeContract, discovery: discovery
                    ) { rng in
                        (domain.a.sampleFullDomain(rng: &rng), domain.b.sampleFullDomain(rng: &rng))
                    }
                    let aBits = Set(op.spec.pointsOfInterest.map(\.0.bitPattern))
                    let bBits = Set(op.spec.pointsOfInterest.map(\.1.bitPattern))
                    for probe in op.spec.allCutoffs.0.flatMap(\.probes) where domain.a.contains(probe) {
                        #expect(
                            aBits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid axis-0 cutoff probe \(probe)"
                        )
                    }
                    for probe in op.spec.allCutoffs.1.flatMap(\.probes) where domain.b.contains(probe) {
                        #expect(
                            bBits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid axis-1 cutoff probe \(probe)"
                        )
                    }
                }

            case .ternary:
                for op in SIMDTernaryOperation.allCases {
                    let domain = op.spec.mathProperties.domain
                    Self.verifyColdContract(
                        name: op.rawValue, contract: op.spec.regimeContract, discovery: discovery
                    ) { rng in
                        let v0 = domain.a.sampleFullDomain(rng: &rng)
                        let v1 = domain.b.sampleFullDomain(rng: &rng)
                        let v2 = domain.c.sampleFullDomain(rng: &rng)
                        return (v0, v1, v2)
                    }
                    let v0Bits = Set(op.spec.pointsOfInterest.map(\.0.bitPattern))
                    let v1Bits = Set(op.spec.pointsOfInterest.map(\.1.bitPattern))
                    let v2Bits = Set(op.spec.pointsOfInterest.map(\.2.bitPattern))
                    for probe in op.spec.allCutoffs.0.flatMap(\.probes) where domain.a.contains(probe) {
                        #expect(
                            v0Bits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid axis-0 cutoff probe \(probe)"
                        )
                    }
                    for probe in op.spec.allCutoffs.1.flatMap(\.probes) where domain.b.contains(probe) {
                        #expect(
                            v1Bits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid axis-1 cutoff probe \(probe)"
                        )
                    }
                    for probe in op.spec.allCutoffs.2.flatMap(\.probes) where domain.c.contains(probe) {
                        #expect(
                            v2Bits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid axis-2 cutoff probe \(probe)"
                        )
                    }
                }

            case .dualUnary:
                for op in SIMDDualUnaryOperation.allCases {
                    let domain = op.spec.mathProperties.domain
                    Self.verifyColdContract(
                        name: op.rawValue, contract: op.spec.regimeContract, discovery: discovery
                    ) { domain.sampleFullDomain(rng: &$0) }
                    let anchorBits = Set(op.spec.pointsOfInterest.map(\.bitPattern))
                    for probe in op.spec.allCutoffs.flatMap(\.probes) where domain.contains(probe) {
                        #expect(
                            anchorBits.contains(probe.bitPattern),
                            "\(op.rawValue) pointsOfInterest missing valid cutoff probe \(probe)"
                        )
                    }
                }
            }
        }
    }
}

extension SIMDMathCatalogCoverageTests {
    private static func verifyColdContract<Input>(
        name: String,
        contract: SIMDRegimeContract<Input>,
        discovery: (branchedOps: Set<String>, coldHelperOps: Set<String>, slowPathOps: Set<String>),
        sampleFullDomain: (inout DeterministicSplitMix64) -> Input
    ) {
        if discovery.branchedOps.contains(name) {
            #expect(
                !contract.isBranchless,
                "Operation '\(name)' contains a cold/regime branch in Sources/SwiftSIMDMath and cannot be .branchless"
            )
        } else {
            #expect(
                contract.isBranchless,
                "Operation '\(name)' has no cold/regime branch in Sources/SwiftSIMDMath and should be .branchless"
            )
        }
        if case .finiteRegimes = contract {
            let regimes = contract.allFiniteRegimes
            #expect(!regimes.isEmpty, "Operation '\(name)' finiteRegimes must not be empty")
            if !contract.cancellationRegimes.isEmpty {
                #expect(
                    !contract.coldRegimes.isEmpty,
                    "Operation '\(name)' cannot declare cancellation regimes without at least one cold regime"
                )
                Self.verifyCancellationRegimesAreRare(
                    name: name, contract: contract, sampleFullDomain: sampleFullDomain
                )
            }
            if discovery.coldHelperOps.contains(name) || discovery.slowPathOps.contains(name) {
                #expect(
                    !contract.coldRegimes.isEmpty,
                    "Operation '\(name)' defines a *Cold helper or _slowPath/@inline(never) path and must declare at least one cold regime"
                )
            }
            for regime in regimes {
                #expect(!regime.name.isEmpty, "Operation '\(name)' regime must be named")
                #expect(
                    !regime.representativeSamples.isEmpty,
                    "Operation '\(name)' regime '\(regime.name)' must derive at least one representative sample"
                )
                for sample in regime.representativeSamples {
                    #expect(
                        regime.matches(sample),
                        "Operation '\(name)' regime '\(regime.name)' sample \(sample) violates its own predicate"
                    )
                }
                var rng = DeterministicSplitMix64(seed: 0x5EED_6464)
                for _ in 0..<64 {
                    let drawn = regime.sample(&rng)
                    #expect(
                        regime.matches(drawn),
                        "Operation '\(name)' regime '\(regime.name)' sample \(drawn) violates its own predicate"
                    )
                }
            }
        }
    }
    private static func verifyCancellationRegimesAreRare<Input>(
        name: String,
        contract: SIMDRegimeContract<Input>,
        sampleFullDomain: (inout DeterministicSplitMix64) -> Input
    ) {
        guard case let .finiteRegimes(cold, fast, cancellation) = contract,
            !cancellation.isEmpty, !cold.isEmpty
        else { return }
        let fullBudget = 500_000
        let coldBudget = 250_000
        let fastBudget = 250_000
        let maxHitRate = 0.02
        var seed: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in "cancel-rarity:\(name)".utf8 {
            seed ^= UInt64(byte)
            seed &*= 0x0100_0000_01B3
        }
        var rng = DeterministicSplitMix64(seed: seed)
        for regime in cancellation {
            var fullHits = 0
            for _ in 0..<fullBudget where regime.matches(sampleFullDomain(&rng)) {
                fullHits += 1
            }
            var coldHits = 0
            for idx in 0..<coldBudget where regime.matches(cold[idx % cold.count].sample(&rng)) {
                coldHits += 1
            }
            var fastHits = 0
            if fast.isEmpty {
                for _ in 0..<fastBudget {
                    var drawn = sampleFullDomain(&rng)
                    for _ in 0..<16 where cold.contains(where: { $0.matches(drawn) }) {
                        drawn = sampleFullDomain(&rng)
                    }
                    if regime.matches(drawn) { fastHits += 1 }
                }
            } else {
                for idx in 0..<fastBudget where regime.matches(fast[idx % fast.count].sample(&rng)) {
                    fastHits += 1
                }
            }
            let fullRate = Double(fullHits) / Double(fullBudget)
            let coldFastRate = Double(coldHits + fastHits) / Double(coldBudget + fastBudget)
            let fullPct = String(format: "%.3f%%", fullRate * 100.0)
            let coldFastPct = String(format: "%.3f%%", coldFastRate * 100.0)
            #expect(
                fullRate < maxHitRate,
                "Operation '\(name)' cancellation regime '\(regime.name)' hit \(fullHits)/\(fullBudget) (\(fullPct)) of full domain (must be < 2%)"
            )
            #expect(
                coldFastRate < maxHitRate,
                "Operation '\(name)' cancellation regime '\(regime.name)' hit \(coldHits + fastHits)/\(coldBudget + fastBudget) (\(coldFastPct)) of cold+fast draws (cold: \(coldHits)/\(coldBudget), fast: \(fastHits)/\(fastBudget); must be < 2%)"
            )
        }
    }

    private static func verifyNoForgedThresholdsInSpecs(sourcesDir: URL) throws {
        let specsDir =
            sourcesDir
            .deletingLastPathComponent()
            .appendingPathComponent("SwiftSIMDMathTestSupport")
            .appendingPathComponent("Specs")
        for specFile in Self.collectSwiftSourceFiles(in: specsDir) {
            let source = try String(contentsOf: specFile, encoding: .utf8)
            let stripped = try Self.stripComments(from: source)
            #expect(
                !stripped.contains("SIMDThreshold("),
                "\(specFile.lastPathComponent) must reference kernel constants, not construct SIMDThreshold(...)"
            )
        }
    }

    private static func discoverBranchedOperations(
        in files: [URL]
    ) throws -> (branchedOps: Set<String>, coldHelperOps: Set<String>, slowPathOps: Set<String>) {
        let coldHelperRegex = try NSRegularExpression(pattern: #"static\s+func\s+([A-Za-z_][A-Za-z0-9_]*)Cold\s*\("#)
        let anyFuncRegex = try NSRegularExpression(
            pattern:
                #"(?:public|package|internal|private|fileprivate)?\s*(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:<[^>]*>)?\s*\("#
        )
        let branchRegex = try NSRegularExpression(
            pattern: #"_slowPath|if\s+any\s*\(|if\s+!all\s*\(|if\s+all\s*\(|while\s+any\s*\("#
        )
        let slowPathRegex = try NSRegularExpression(pattern: #"_slowPath"#)
        let noInlinePrefixRegex = try NSRegularExpression(pattern: #"@inline\s*\(\s*never\s*\)"#)
        let callRegex = try NSRegularExpression(pattern: #"([A-Za-z_][A-Za-z0-9_]*)\s*\("#)

        var coldHelperOps: Set<String> = []
        var branchedOps: Set<String> = []
        var slowPathOps: Set<String> = []
        var calleesByFunc: [String: Set<String>] = [:]

        for file in files {
            let stripped = try Self.stripComments(from: String(contentsOf: file, encoding: .utf8))
            let nsText = stripped as NSString
            let fullRange = NSRange(location: 0, length: nsText.length)

            for match in coldHelperRegex.matches(in: stripped, range: fullRange) {
                let opName = nsText.substring(with: match.range(at: 1))
                coldHelperOps.insert(opName)
                branchedOps.insert(opName)
            }

            for match in anyFuncRegex.matches(in: stripped, range: fullRange) {
                let funcName = nsText.substring(with: match.range(at: 1))
                guard let body = Self.extractBraceBody(in: nsText, startingAfter: match.range.upperBound) else {
                    continue
                }
                let prefixStart = max(0, match.range.location - 80)
                let prefix = nsText.substring(
                    with: NSRange(location: prefixStart, length: match.range.location - prefixStart))
                let nsBody = body as NSString
                let bodyRange = NSRange(location: 0, length: nsBody.length)
                if branchRegex.firstMatch(in: body, range: bodyRange) != nil {
                    branchedOps.insert(funcName)
                }
                if slowPathRegex.firstMatch(in: body, range: bodyRange) != nil
                    || noInlinePrefixRegex.firstMatch(
                        in: prefix, range: NSRange(location: 0, length: (prefix as NSString).length)) != nil
                {
                    slowPathOps.insert(funcName)
                }
                var callees = calleesByFunc[funcName] ?? []
                for callMatch in callRegex.matches(in: body, range: bodyRange) {
                    let callee = nsBody.substring(with: callMatch.range(at: 1))
                    if callee != funcName { callees.insert(callee) }
                }
                calleesByFunc[funcName] = callees
            }
        }

        var changed = true
        while changed {
            changed = false
            for (funcName, callees) in calleesByFunc {
                if !branchedOps.contains(funcName), !callees.isDisjoint(with: branchedOps) {
                    branchedOps.insert(funcName)
                    changed = true
                }
                if !slowPathOps.contains(funcName), !callees.isDisjoint(with: slowPathOps) {
                    slowPathOps.insert(funcName)
                    changed = true
                }
            }
        }
        return (branchedOps: branchedOps, coldHelperOps: coldHelperOps, slowPathOps: slowPathOps)
    }

    private static func extractBraceBody(in nsText: NSString, startingAfter offset: Int) -> String? {
        let searchRange = NSRange(location: offset, length: nsText.length - offset)
        let openRange = nsText.range(of: "{", options: [], range: searchRange)
        guard openRange.location != NSNotFound else { return nil }
        var depth = 0
        var idx = openRange.location
        while idx < nsText.length {
            let ch = nsText.character(at: idx)
            if ch == 0x7B {
                depth += 1
            } else if ch == 0x7D {
                depth -= 1
                if depth == 0 {
                    return nsText.substring(
                        with: NSRange(location: openRange.location, length: idx - openRange.location + 1))
                }
            }
            idx += 1
        }
        return nil
    }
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

    static func collectSwiftSourceFiles(in directory: URL) -> [URL] {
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

    static func stripComments(from source: String) throws -> String {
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
