import Foundation
import SIMDCoverageCore
import Testing

@Suite("SIMDCoverageGate: Kernel Floors, Gate 3 & Path Normalization")
struct SIMDCoverageTests {
    @Test("CLI option parsing applies 90/90 defaults and rejects invalid arguments")
    func verifyCLIOptionsParsing() throws {
        let defaults = try SIMDCoverageCLIOptions.parse(["--codecov-json", "/tmp/cov.json"])
        #expect(defaults.codecovJSONPath == "/tmp/cov.json")
        #expect(defaults.minLinePercent == 90.0)
        #expect(defaults.minRegionPercent == 90.0)

        let custom = try SIMDCoverageCLIOptions.parse([
            "--codecov-json", "cov.json",
            "--min-line", "92.5",
            "--min-region", "88"
        ])
        #expect(custom.minLinePercent == 92.5)
        #expect(custom.minRegionPercent == 88.0)

        #expect(throws: SIMDCoverageGateError.missingArgument("--codecov-json")) {
            _ = try SIMDCoverageCLIOptions.parse([])
        }
        #expect(throws: SIMDCoverageGateError.missingArgument("--min-line")) {
            _ = try SIMDCoverageCLIOptions.parse(["--codecov-json", "a.json", "--min-line"])
        }
        #expect(throws: SIMDCoverageGateError.unknownOption("--bogus")) {
            _ = try SIMDCoverageCLIOptions.parse(["--codecov-json", "a.json", "--bogus"])
        }
        #expect(throws: SIMDCoverageGateError.invalidThreshold(flag: "--min-line", value: "101")) {
            _ = try SIMDCoverageCLIOptions.parse(["--codecov-json", "a.json", "--min-line", "101"])
        }
        #expect(throws: SIMDCoverageGateError.invalidThreshold(flag: "--min-region", value: "abc")) {
            _ = try SIMDCoverageCLIOptions.parse(["--codecov-json", "a.json", "--min-region", "abc"])
        }
    }

    @Test("Green case passes POSIX and Windows paths and ignores unexecuted compiler-synthesized symbols")
    func verifyGreenCaseAndPathNormalization() throws {
        let json = """
            {
              "data": [{
                "files": [
                  {
                    "filename": "/repo/Sources/SwiftSIMDMath/Kernels/SIMD+Exponential.swift",
                    "summary": {
                      "lines": { "count": 100, "covered": 100, "percent": 100.0 },
                      "regions": { "count": 50, "covered": 50, "percent": 100.0 }
                    }
                  },
                  {
                    "filename": "C:\\\\repo\\\\Sources\\\\SwiftSIMDMath\\\\Kernels\\\\SIMD+Gamma.swift",
                    "summary": {
                      "lines": { "count": 100, "covered": 91, "percent": 91.0 },
                      "regions": { "count": 100, "covered": 90, "percent": 90.0 }
                    }
                  }
                ],
                "functions": [
                  {
                    "name": "$s13SwiftSIMDMath3expVySdSdF",
                    "count": 10,
                    "filenames": ["/repo/Sources/SwiftSIMDMath/Kernels/SIMD+Exponential.swift"]
                  },
                  {
                    "name": "$s13SwiftSIMDMath5constSdvgZ",
                    "count": 0,
                    "filenames": ["C:\\\\repo\\\\Sources\\\\SwiftSIMDMath\\\\Kernels\\\\SIMD+Gamma.swift"]
                  },
                  {
                    "name": "$s13SwiftSIMDMath4fooVSb_XEfu_",
                    "count": 0,
                    "filenames": ["/repo/Sources/SwiftSIMDMath/Kernels/SIMD+Exponential.swift"]
                  },
                  {
                    "name": "$s13SwiftSIMDMath5CacheVySdtcfC",
                    "count": 0,
                    "filenames": ["C:\\\\repo\\\\Sources\\\\SwiftSIMDMath\\\\Kernels\\\\SIMD+Gamma.swift"]
                  }
                ]
              }]
            }
            """
        let report = try SIMDCoverageGate.evaluate(
            jsonData: Data(json.utf8),
            minLinePercent: 90.0,
            minRegionPercent: 90.0
        ) { _ in [:] }
        #expect(report.passed)
        #expect(report.files.count == 2)
        #expect(report.files.map(\.fileName) == ["SIMD+Exponential.swift", "SIMD+Gamma.swift"])
        #expect(report.failedFiles.isEmpty)
        #expect(report.unexecutedFunctions.isEmpty)
        let formatted = SIMDCoverageGate.formatSummary(report)
        #expect(formatted.stdout.contains("Kernel coverage gate passed"))
        #expect(formatted.stderr.isEmpty)
    }

    @Test("Red cases catch line floor, region floor, and Gate 3 unexecuted F/FZ functions")
    func verifyRedCases() throws {
        let lowLineJSON = Self.singleFileJSON(
            path: "/repo/Sources/SwiftSIMDMath/Kernels/SIMD+Beta.swift",
            linePercent: 89.9,
            regionPercent: 95.0,
            functions: "[]"
        )
        let lowLineReport = try SIMDCoverageGate.evaluate(
            jsonData: Data(lowLineJSON.utf8),
            minLinePercent: 90.0,
            minRegionPercent: 90.0
        ) { _ in [:] }
        #expect(!lowLineReport.passed)
        #expect(lowLineReport.failedFiles.map(\.fileName) == ["SIMD+Beta.swift"])
        #expect(SIMDCoverageGate.formatSummary(lowLineReport).stderr.contains("lines=89.90%"))

        let lowRegionJSON = Self.singleFileJSON(
            path: "/repo/Sources/SwiftSIMDMath/Kernels/SIMD+Beta.swift",
            linePercent: 95.0,
            regionPercent: 89.9,
            functions: "[]"
        )
        let lowRegionReport = try SIMDCoverageGate.evaluate(
            jsonData: Data(lowRegionJSON.utf8),
            minLinePercent: 90.0,
            minRegionPercent: 90.0
        ) { _ in [:] }
        #expect(!lowRegionReport.passed)
        #expect(lowRegionReport.failedFiles.map(\.fileName) == ["SIMD+Beta.swift"])
        #expect(SIMDCoverageGate.formatSummary(lowRegionReport).stderr.contains("regions=89.90%"))

        let deadFn1 = "$s13SwiftSIMDMath10deadHelperyyF"
        let deadFn2 = "_$s13SwiftSIMDMath16deadStaticHelperyyFZ"
        let gate3JSON = Self.singleFileJSON(
            path: "C:\\\\repo\\\\Sources\\\\SwiftSIMDMath\\\\Kernels\\\\SIMD+IncompleteGamma.swift",
            linePercent: 100.0,
            regionPercent: 100.0,
            functions: """
                [
                  { "name": "\(deadFn1)", "count": 0, "filenames": ["C:\\\\repo\\\\Sources\\\\SwiftSIMDMath\\\\Kernels\\\\SIMD+IncompleteGamma.swift"] },
                  { "name": "\(deadFn2)", "count": 0, "filenames": ["C:\\\\repo\\\\Sources\\\\SwiftSIMDMath\\\\Kernels\\\\SIMD+IncompleteGamma.swift"] }
                ]
                """
        )
        let gate3Report = try SIMDCoverageGate.evaluate(
            jsonData: Data(gate3JSON.utf8),
            minLinePercent: 90.0,
            minRegionPercent: 90.0
        ) { _ in
            [
                deadFn1: "SIMDMath.deadHelper()",
                deadFn2: "static SIMDMath.deadStaticHelper()"
            ]
        }
        #expect(!gate3Report.passed)
        #expect(gate3Report.failedFiles.isEmpty)
        #expect(gate3Report.unexecutedFunctions.count == 2)
        let stderr = SIMDCoverageGate.formatSummary(gate3Report).stderr
        #expect(stderr.contains("SIMDMath.deadHelper()"))
        #expect(stderr.contains("static SIMDMath.deadStaticHelper()"))
    }

    @Test("Empty kernel list throws emptyKernelCoverage")
    func verifyEmptyKernelCoverageThrows() {
        let json = """
            {
              "data": [{
                "files": [
                  {
                    "filename": "/repo/Sources/SwiftSIMDMath/SIMD.swift",
                    "summary": {
                      "lines": { "count": 10, "covered": 10, "percent": 100.0 },
                      "regions": { "count": 10, "covered": 10, "percent": 100.0 }
                    }
                  }
                ]
              }]
            }
            """
        #expect(throws: SIMDCoverageGateError.emptyKernelCoverage) {
            _ = try SIMDCoverageGate.evaluate(
                jsonData: Data(json.utf8),
                minLinePercent: 90.0,
                minRegionPercent: 90.0
            ) { _ in [:] }
        }
    }

    @Test("Live swift demangle resolves real mangled Swift kernel symbols")
    func verifyLiveSwiftDemangle() {
        let mangled = "$s13SwiftSIMDMath18SpecialMathHelpersO29lbetaOneLargeCancellationHiLoyAA7SIMD2DDVs0L0VySdG_AItFZ"
        let result = SIMDCoverageGate.demangleWithSwift([mangled])
        let demangled = result[mangled] ?? ""
        #expect(demangled.contains("lbetaOneLargeCancellationHiLo"), "Unexpected demangle output: '\(demangled)'")
    }
}

extension SIMDCoverageTests {
    private static func singleFileJSON(
        path: String,
        linePercent: Double,
        regionPercent: Double,
        functions: String
    ) -> String {
        """
        {
          "data": [{
            "files": [
              {
                "filename": "\(path)",
                "summary": {
                  "lines": { "count": 1000, "covered": \(Int((linePercent * 10.0).rounded())), "percent": \(linePercent) },
                  "regions": { "count": 1000, "covered": \(Int((regionPercent * 10.0).rounded())), "percent": \(regionPercent) }
                }
              }
            ],
            "functions": \(functions)
          }]
        }
        """
    }
}
