// Live rigs for AuxComputerUseKit. Each run starts its own fixture window and touches nothing else.
//
//   swift run --package-path Rigs Rig check [--pictures FOLDER]
//   swift run --package-path Rigs Rig bench [--repeats N] [--out FILE] [--compare BASE.json]
//
// The process that runs the rig needs Accessibility access; capture and recognition also need
// Screen Recording. The rig only reads the current grants and never requests them.
import AuxComputerUseKit
import Foundation
import RigKit

let usage = """
    Rig check [--pictures FOLDER]
    Rig bench [--repeats N] [--out FILE] [--compare BASE.json]
    """

func option(_ name: String, in arguments: [String]) -> String? {
    guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
    return arguments[index + 1]
}

// A fixture never outlives the rig: an interrupt ends it before the rig exits.
let interrupts = [SIGINT, SIGTERM, SIGHUP].map { code in
    signal(code, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: code, queue: .global())
    source.setEventHandler {
        FixtureProcess.stopAll()
        exit(128 + code)
    }
    source.resume()
    return source
}

let arguments = Array(CommandLine.arguments.dropFirst())
let permissions = PermissionStatus.current
guard let command = arguments.first, ["check", "bench"].contains(command) else {
    print(usage)
    exit(2)
}
guard permissions.accessibility else {
    print("""
        This process has no Accessibility access, so no window is inspected and no input is sent.
        Allow the app that runs the rig (your terminal, or the Rig binary if you start it directly) in
        System Settings > Privacy & Security > Accessibility, then run it again. Screen Recording in the
        same pane adds the capture and text recognition checks.
        """)
    exit(2)
}
if !permissions.screenRecording {
    print("No Screen Recording access: capture and text recognition are skipped.")
}

do {
    if command == "check" {
        var check = WindowCheck(pictures: option("--pictures", in: arguments).map { URL(fileURLWithPath: $0) })
        try await check.run(capture: permissions.screenRecording)
        for result in check.results {
            print("\(result.passed ? "pass" : "FAIL")  \(result.name): \(result.detail)")
        }
        let failed = check.results.filter { !$0.passed }.count
        print(failed == 0 ? "All \(check.results.count) checks passed." : "\(failed) of \(check.results.count) checks failed.")
        exit(failed == 0 ? 0 : 1)
    }
    guard let repeats = Int(option("--repeats", in: arguments) ?? "3"), repeats > 0 else {
        print(usage)
        exit(2)
    }
    var bench = Bench(repeats: repeats, capture: permissions.screenRecording)
    let report = try await bench.run()
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let data = try encoder.encode(report)
    if let out = option("--out", in: arguments) {
        try (data + Data("\n".utf8)).write(to: URL(fileURLWithPath: out))
    }
    for (name, summary) in report.metrics.sorted(by: { $0.key < $1.key }) {
        print(String(format: "%-28@ median %8.2f ms   p90 %8.2f ms", name as NSString, summary.median, summary.p90))
    }
    for (name, value) in report.facts.sorted(by: { $0.key < $1.key }) {
        print("\(name) \(value)")
    }
    if let basePath = option("--compare", in: arguments) {
        let base = try JSONDecoder().decode(BenchReport.self, from: Data(contentsOf: URL(fileURLWithPath: basePath)))
        guard base.schema == BenchReport.schema else { throw RigError.check("\(basePath) is not a \(BenchReport.schema) report") }
        let regressions = Stats.regressions(current: report.metrics, base: base.metrics)
        for regression in regressions {
            print(String(format: "slower  %@: %.2f ms → %.2f ms", regression.metric, regression.base, regression.current))
        }
        exit(regressions.isEmpty ? 0 : 1)
    }
} catch {
    FixtureProcess.stopAll()
    print("Rig failed: \(error)")
    exit(1)
}
