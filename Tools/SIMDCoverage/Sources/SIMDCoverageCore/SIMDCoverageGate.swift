package import Foundation

// MARK: - CLI Options & Errors

package enum SIMDCoverageGateError: Error, Equatable, CustomStringConvertible {
    case missingArgument(String)
    case unknownOption(String)
    case invalidThreshold(flag: String, value: String)
    case emptyKernelCoverage

    package var description: String {
        switch self {
        case .missingArgument(let flag):
            "Missing required argument for \(flag)"

        case .unknownOption(let option):
            "Unknown option '\(option)'. Usage: SIMDCoverage --codecov-json <path> [--min-line <pct>] [--min-region <pct>]"

        case let .invalidThreshold(flag, value):
            "Invalid percentage '\(value)' for \(flag) (expected finite value in 0...100)"

        case .emptyKernelCoverage:
            "No kernel files found in llvm-cov export"
        }
    }
}

package struct SIMDCoverageCLIOptions: Sendable, Equatable {
    package static let defaultMinLinePercent: Double = 90.0
    package static let defaultMinRegionPercent: Double = 90.0

    package let codecovJSONPath: String
    package let minLinePercent: Double
    package let minRegionPercent: Double

    package static func parse(_ arguments: [String]) throws -> Self {
        var jsonPath: String?
        var minLine = Self.defaultMinLinePercent
        var minRegion = Self.defaultMinRegionPercent
        var index = 0

        while index < arguments.count {
            let arg = arguments[index]
            switch arg {
            case "--codecov-json":
                guard index + 1 < arguments.count else { throw SIMDCoverageGateError.missingArgument(arg) }
                jsonPath = arguments[index + 1]
                index += 2

            case "--min-line":
                guard index + 1 < arguments.count else { throw SIMDCoverageGateError.missingArgument(arg) }
                minLine = try Self.parseThreshold(flag: arg, raw: arguments[index + 1])
                index += 2

            case "--min-region":
                guard index + 1 < arguments.count else { throw SIMDCoverageGateError.missingArgument(arg) }
                minRegion = try Self.parseThreshold(flag: arg, raw: arguments[index + 1])
                index += 2

            default:
                throw SIMDCoverageGateError.unknownOption(arg)
            }
        }

        guard let path = jsonPath, !path.isEmpty else {
            throw SIMDCoverageGateError.missingArgument("--codecov-json")
        }
        return Self(codecovJSONPath: path, minLinePercent: minLine, minRegionPercent: minRegion)
    }

    private static func parseThreshold(flag: String, raw: String) throws -> Double {
        guard let value = Double(raw), value.isFinite, (0.0...100.0).contains(value) else {
            throw SIMDCoverageGateError.invalidThreshold(flag: flag, value: raw)
        }
        return value
    }
}

// MARK: - Coverage Report Models

package struct SIMDKernelFileCoverage: Sendable, Equatable {
    package let fileName: String
    package let linePercent: Double
    package let regionPercent: Double
    package let missedLines: Int
    package let passed: Bool
}

package struct SIMDUncoveredFunction: Sendable, Equatable {
    package let fileName: String
    package let mangledName: String
    package let displayName: String
}

package struct SIMDCoverageReport: Sendable, Equatable {
    package let files: [SIMDKernelFileCoverage]
    package let failedFiles: [SIMDKernelFileCoverage]
    package let unexecutedFunctions: [SIMDUncoveredFunction]
    package let minLinePercent: Double
    package let minRegionPercent: Double

    package var passed: Bool {
        self.failedFiles.isEmpty && self.unexecutedFunctions.isEmpty
    }
}

// MARK: - llvm-cov JSON Schema

private struct LLVMCodecovExport: Decodable {
    let data: [LLVMCodecovDataEntry]
}

private struct LLVMCodecovDataEntry: Decodable {
    let files: [LLVMCodecovFile]
    let functions: [LLVMCodecovFunction]

    private enum CodingKeys: String, CodingKey {
        case files
        case functions
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.files = try container.decode([LLVMCodecovFile].self, forKey: .files)
        self.functions = try container.decodeIfPresent([LLVMCodecovFunction].self, forKey: .functions) ?? []
    }
}

private struct LLVMCodecovFile: Decodable {
    let filename: String
    let summary: LLVMCodecovSummary
}

private struct LLVMCodecovSummary: Decodable {
    let lines: LLVMCodecovMetric
    let regions: LLVMCodecovMetric
}

private struct LLVMCodecovMetric: Decodable {
    let count: Int
    let covered: Int
    let percent: Double
}

private struct LLVMCodecovFunction: Decodable {
    let name: String
    let executionCount: Int
    let filenames: [String]

    private enum CodingKeys: String, CodingKey {
        case name
        case executionCount = "count"
        case filenames
    }
}

// MARK: - Kernel Coverage Gate Evaluator

package enum SIMDCoverageGate: Sendable {
    package static func evaluate(
        jsonData: Data,
        minLinePercent: Double,
        minRegionPercent: Double,
        demangle: @Sendable ([String]) -> [String: String] = Self.demangleWithSwift
    ) throws -> SIMDCoverageReport {
        let export = try JSONDecoder().decode(LLVMCodecovExport.self, from: jsonData)
        guard let entry = export.data.first else {
            throw SIMDCoverageGateError.emptyKernelCoverage
        }

        let rawKernels = entry.files
            .filter { Self.isKernelSourcePath($0.filename) }
            .sorted { Self.normalizePath($0.filename) < Self.normalizePath($1.filename) }

        guard !rawKernels.isEmpty else {
            throw SIMDCoverageGateError.emptyKernelCoverage
        }

        let files = rawKernels.map { file -> SIMDKernelFileCoverage in
            let lp = file.summary.lines.percent
            let rp = file.summary.regions.percent
            let missed = Swift.max(0, file.summary.lines.count - file.summary.lines.covered)
            let ok = lp >= minLinePercent && rp >= minRegionPercent
            return SIMDKernelFileCoverage(
                fileName: Self.baseName(of: file.filename),
                linePercent: lp,
                regionPercent: rp,
                missedLines: missed,
                passed: ok
            )
        }
        let failedFiles = files.filter { !$0.passed }

        let zeroEntries: [(fileName: String, mangledName: String)] = entry.functions.compactMap { fn in
            guard fn.executionCount == 0,
                Self.isNamedSwiftFunction(fn.name),
                let kernelFile = fn.filenames.first(where: { Self.isKernelSourcePath($0) })
            else {
                return nil
            }
            return (fileName: Self.baseName(of: kernelFile), mangledName: fn.name)
        }

        let demangledMap = zeroEntries.isEmpty ? [:] : demangle(zeroEntries.map(\.mangledName))
        let unexecuted = zeroEntries.map { item in
            let display = demangledMap[item.mangledName].flatMap { $0.isEmpty ? nil : $0 } ?? item.mangledName
            return SIMDUncoveredFunction(
                fileName: item.fileName,
                mangledName: item.mangledName,
                displayName: display
            )
        }
        .sorted { lhs, rhs in
            if lhs.fileName != rhs.fileName { return lhs.fileName < rhs.fileName }
            return lhs.displayName < rhs.displayName
        }

        return SIMDCoverageReport(
            files: files,
            failedFiles: failedFiles,
            unexecutedFunctions: unexecuted,
            minLinePercent: minLinePercent,
            minRegionPercent: minRegionPercent
        )
    }

    package static func isKernelSourcePath(_ path: String) -> Bool {
        let normalized = Self.normalizePath(path)
        return normalized.contains("/Sources/SwiftSIMDMath/Kernels/") && normalized.hasSuffix(".swift")
    }

    package static func isNamedSwiftFunction(_ mangled: String) -> Bool {
        let hasPrefix = mangled.hasPrefix("$s") || mangled.hasPrefix("_$s")
        let hasSuffix = mangled.hasSuffix("F") || mangled.hasSuffix("FZ")
        return hasPrefix && hasSuffix
    }

    package static func demangleWithSwift(_ mangledNames: [String]) -> [String: String] {
        guard !mangledNames.isEmpty, let swiftURL = Self.locateSwiftExecutable() else {
            return [:]
        }
        let process = Process()
        process.executableURL = swiftURL
        process.arguments = ["demangle", "--simplified"]

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            let inputData = Data(mangledNames.joined(separator: "\n").utf8)
            stdinPipe.fileHandleForWriting.write(inputData)
            try stdinPipe.fileHandleForWriting.close()
            let outputData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0,
                let text = String(data: outputData, encoding: .utf8)
            else {
                return [:]
            }
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
                line.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            var mapping: [String: String] = [:]
            for (mangled, demangled) in zip(mangledNames, lines) where !demangled.isEmpty {
                mapping[mangled] = demangled
            }
            return mapping
        } catch {
            return [:]
        }
    }

    private static func normalizePath(_ path: String) -> String {
        path.replacingOccurrences(of: "\\", with: "/")
    }

    private static func baseName(of path: String) -> String {
        let normalized = Self.normalizePath(path)
        if let idx = normalized.lastIndex(of: "/") {
            return String(normalized[normalized.index(after: idx)...])
        }
        return normalized
    }

    private static func locateSwiftExecutable() -> URL? {
        #if os(Windows)
            let separator: Character = ";"
            let binaryName = "swift.exe"
        #else
            let separator: Character = ":"
            let binaryName = "swift"
        #endif

        guard let pathEnv = ProcessInfo.processInfo.environment["PATH"] else {
            return nil
        }
        let fm = FileManager.default
        for entry in pathEnv.split(separator: separator) where !entry.isEmpty {
            let candidate = URL(fileURLWithPath: String(entry), isDirectory: true)
                .appendingPathComponent(binaryName)
            #if os(Windows)
                if fm.fileExists(atPath: candidate.path) { return candidate }
            #else
                if fm.isExecutableFile(atPath: candidate.path) { return candidate }
            #endif
        }
        return nil
    }
}

// MARK: - Coverage Report Formatting

extension SIMDCoverageGate {
    package static func formatSummary(_ report: SIMDCoverageReport) -> (stdout: String, stderr: String) {
        var outLines = [
            "",
            "--- SwiftSIMDMath Kernel Coverage Summary (IEEE-754 + Golden + Properties) ---",
            Self.padRight("Kernel File", to: 32)
                + " | " + Self.padLeft("Lines %", to: 8)
                + " | " + Self.padLeft("Regions %", to: 9)
                + " | " + Self.padLeft("Missed Lines", to: 12)
        ]

        for file in report.files {
            let lineStr = Self.formatPercent(file.linePercent, decimals: 2) + "%"
            let regionStr = Self.formatPercent(file.regionPercent, decimals: 2) + "%"
            let status = file.passed ? "OK" : "FAIL"
            outLines.append(
                Self.padRight(file.fileName, to: 32)
                    + " | " + Self.padLeft(lineStr, to: 8)
                    + " | " + Self.padLeft(regionStr, to: 9)
                    + " | " + Self.padLeft(String(file.missedLines), to: 12)
                    + "  [\(status)]"
            )
        }

        let minLineLabel = Self.formatPercent(report.minLinePercent, decimals: 0)
        let minRegionLabel = Self.formatPercent(report.minRegionPercent, decimals: 0)
        var errLines: [String] = []

        if !report.unexecutedFunctions.isEmpty {
            errLines.append("")
            errLines.append(
                "Unexecuted named kernel functions (must be covered via spec cold regimes or removed):"
            )
            for fn in report.unexecutedFunctions {
                errLines.append("  - \(fn.fileName): \(fn.displayName)")
            }
        }

        if !report.failedFiles.isEmpty {
            errLines.append("")
            errLines.append(
                "Coverage gate FAILED (floors: lines >= \(minLineLabel)%, regions >= \(minRegionLabel)%):"
            )
            for file in report.failedFiles {
                let lp = Self.formatPercent(file.linePercent, decimals: 2)
                let rp = Self.formatPercent(file.regionPercent, decimals: 2)
                errLines.append("  - \(file.fileName): lines=\(lp)%, regions=\(rp)%")
            }
        }

        if report.passed {
            outLines.append("")
            outLines.append(
                "✓ Kernel coverage gate passed (floors: lines >= \(minLineLabel)%, regions >= \(minRegionLabel)%, 0 unexecuted named functions)."
            )
        }

        let stdout = outLines.joined(separator: "\n") + "\n"
        let stderr = errLines.isEmpty ? "" : (errLines.joined(separator: "\n") + "\n")
        return (stdout: stdout, stderr: stderr)
    }

    private static func formatPercent(_ value: Double, decimals: Int) -> String {
        if decimals <= 0 {
            return String(Int(value.rounded()))
        }
        let factor = 100.0
        let scaled = Int((value * factor).rounded())
        let whole = scaled / 100
        let frac = Swift.abs(scaled % 100)
        let fracStr = frac < 10 ? "0\(frac)" : "\(frac)"
        return "\(whole).\(fracStr)"
    }

    private static func padRight(_ text: String, to width: Int) -> String {
        let delta = width - text.count
        return delta > 0 ? text + String(repeating: " ", count: delta) : text
    }

    private static func padLeft(_ text: String, to width: Int) -> String {
        let delta = width - text.count
        return delta > 0 ? String(repeating: " ", count: delta) + text : text
    }
}
