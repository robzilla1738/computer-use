import AuxComputerUseKit
import Foundation
import RigKit

/// Model-free latency of the SDK's hot paths against the fixture. Only the fixture's windows are touched.
struct Bench {
    let repeats: Int
    let capture: Bool
    private var samples = [String: [Double]]()
    private var facts = [String: Int]()

    init(repeats: Int, capture: Bool) {
        self.repeats = repeats
        self.capture = capture
    }

    private static func time<T>(_ body: () throws -> T) rethrows -> (T, Double) {
        let start = DispatchTime.now().uptimeNanoseconds
        let value = try body()
        return (value, Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
    }

    private static func time<T>(_ body: () async throws -> T) async rethrows -> (T, Double) {
        let start = DispatchTime.now().uptimeNanoseconds
        let value = try await body()
        return (value, Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
    }

    private mutating func add(_ metric: String, _ milliseconds: Double) {
        samples[metric, default: []].append(milliseconds)
    }

    mutating func run() async throws -> BenchReport {
        let text = Stress.unicode(count: 2_000)
        for round in 0..<repeats {
            let fixture = try FixtureProcess(scene: "controls")
            defer { fixture.stop() }
            let (session, open) = try Self.time {
                try ComputerSession(window: fixture.window, allowedActions: [.press, .replaceText], permitsCapture: capture)
            }
            defer { session.close() }
            add(round == 0 ? "sessionOpenColdMs" : "sessionOpenWarmMs", open)
            let (snapshot, walk) = try Self.time { try session.snapshot() }
            add("controlsSnapshotMs", walk)
            facts["controlsSnapshotCount"] = snapshot.controls.count

            let (_, find) = try Self.time { try WindowCheck.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton") }
            add("findByLabelMs", find)

            let stamp = try WindowCheck.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            let (_, press) = try Self.time {
                try session.perform(.press, on: stamp.id)
                _ = try fixture.wait(for: { $0 == .stamp })
            }
            add("pressRoundTripMs", press)

            let field = try WindowCheck.control(session.snapshot(), label: FixtureNames.typeHere)
            let (readBack, typing) = try Self.time { () throws -> String? in
                try session.perform(.replaceText, on: field.id, text: text)
                return try WindowCheck.control(session.snapshot(), label: FixtureNames.typeHere).value
            }
            guard readBack == text, try fixture.report().fields["type-here"] == text else {
                throw RigError.check("2,000 Unicode characters did not read back exactly")
            }
            add("replaceText2000UnicodeMs", typing)

            fixture.send("move 40 30")
            _ = try fixture.wait(for: { if case .moved = $0 { true } else { false } })
            let (_, moved) = try Self.time { try session.snapshot() }
            add("snapshotAfterMoveMs", moved)

            if capture {
                let (image, shot) = try await Self.time { try await session.capture(maxEdge: 1_280) }
                add("captureMs", shot)
                facts["capturePixels"] = image.image.width * image.image.height
                let (lines, ocr) = try Self.time { try image.recognizedText() }
                add("recognizeTextMs", ocr)
                facts["recognizedLines"] = lines.count
            }

            let orders = try FixtureProcess(scene: "orders")
            defer { orders.stop() }
            let table = try ComputerSession(window: orders.window)
            defer { table.close() }
            let (rows, tableWalk) = try Self.time { try table.snapshot(limit: 5_000) }
            add("orders400SnapshotMs", tableWalk)
            facts["orders400Controls"] = rows.controls.count
            facts["orders400Truncated"] = rows.truncated ? 1 : 0
        }
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let system = "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        return BenchReport(system: system, repeats: repeats,
                           metrics: samples.mapValues { Summary(unit: "ms", samples: $0) }, facts: facts)
    }
}
