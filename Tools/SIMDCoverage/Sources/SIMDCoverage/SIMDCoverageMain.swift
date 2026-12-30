import Foundation
import SIMDCoverageCore

#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(ucrt)
    import ucrt
#endif

@main
enum SIMDCoverageMain {
    static func main() {
        do {
            let options = try SIMDCoverageCLIOptions.parse(Array(CommandLine.arguments.dropFirst()))
            let data = try Data(contentsOf: URL(fileURLWithPath: options.codecovJSONPath))
            let report = try SIMDCoverageGate.evaluate(
                jsonData: data,
                minLinePercent: options.minLinePercent,
                minRegionPercent: options.minRegionPercent
            )
            let formatted = SIMDCoverageGate.formatSummary(report)
            if !formatted.stdout.isEmpty {
                FileHandle.standardOutput.write(Data(formatted.stdout.utf8))
            }
            if !formatted.stderr.isEmpty {
                FileHandle.standardError.write(Data(formatted.stderr.utf8))
            }
            if !report.passed {
                exit(1)
            }
        } catch {
            FileHandle.standardError.write(Data("error: \(error)\n".utf8))
            exit(1)
        }
    }
}
