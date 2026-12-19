import AuxComputerUseKit
import CoreGraphics
import Foundation
import ImageIO
import RigKit
import UniformTypeIdentifiers

/// The SDK's whole session contract against a live window: every result is read back from the
/// fixture's own record, not from what the SDK reports.
struct WindowCheck {
    let pictures: URL?
    private(set) var results = [(name: String, passed: Bool, detail: String)]()

    init(pictures: URL?) {
        self.pictures = pictures
    }

    mutating func record(_ name: String, _ body: () throws -> String) {
        do {
            results.append((name, true, try body()))
        } catch {
            results.append((name, false, "\(error)"))
        }
    }

    mutating func record(_ name: String, _ body: () async throws -> String) async {
        do {
            results.append((name, true, try await body()))
        } catch {
            results.append((name, false, "\(error)"))
        }
    }

    static func require(_ condition: Bool, _ message: @autoclosure () -> String) throws {
        if !condition { throw RigError.check(message()) }
    }

    static func expect(_ code: ComputerError, _ body: () throws -> Void) throws {
        do {
            try body()
        } catch let error as ComputerError where error == code {
            return
        }
        throw RigError.check("expected \(code)")
    }

    static func control(_ snapshot: Snapshot, label: String, role: String? = nil) throws -> Control {
        guard let match = snapshot.controls.first(where: { $0.label == label && (role == nil || $0.role == role) }) else {
            throw RigError.check("no control labelled \(label)")
        }
        return match
    }

    static func stamps(_ lines: [FixtureLine]) -> Int { lines.filter { $0 == .stamp }.count }

    mutating func run(capture: Bool) async throws {
        let fixture = try FixtureProcess(scene: "controls")
        defer { fixture.stop() }
        let allowed: Set<ControlAction> = [.press, .replaceText, .increment]
        let session = try ComputerSession(window: fixture.window, allowedActions: allowed, permitsCapture: capture)
        defer { session.close() }

        record("press by name") {
            for _ in 0..<3 {
                let stamp = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
                try session.perform(.press, on: stamp.id)
                _ = try fixture.wait(for: { $0 == .stamp })
            }
            return "Stamp pressed three times; the fixture logged three"
        }
        record("an ID is spent by its dispatch") {
            let stamp = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            try session.perform(.press, on: stamp.id)
            _ = try fixture.wait(for: { $0 == .stamp })
            try Self.expect(.staleControl) { try session.perform(.press, on: stamp.id) }
            return "a second press with the same ID was refused"
        }
        record("a new snapshot spends earlier IDs") {
            let first = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            _ = try session.snapshot()
            try Self.expect(.staleControl) { try session.perform(.press, on: first.id) }
            return "refused"
        }
        record("replace text") {
            let field = try Self.control(session.snapshot(), label: FixtureNames.typeHere)
            try session.perform(.replaceText, on: field.id, text: "aux works")
            let value = try fixture.report().fields["type-here"]
            try Self.require(value == "aux works", "the field holds \(value ?? "nothing")")
            return "the fixture's field reads 'aux works'"
        }
        record("a field named by the text beside it") {
            let snapshot = try session.snapshot()
            guard let label = snapshot.controls.first(where: { $0.role == "AXStaticText" && $0.value == FixtureNames.owner }),
                  let frame = label.frame else { throw RigError.check("no Owner label") }
            let fields = snapshot.controls.enumerated().filter { $0.element.actions.contains(.replaceText) && $0.element.frame != nil }
            guard let index = Layout.beside(frame, candidates: fields.map { ($0.offset, $0.element.frame!) }) else {
                throw RigError.check("no field beside the Owner label")
            }
            try session.perform(.replaceText, on: snapshot.controls[index].id, text: "Ada")
            let value = try fixture.report().fields["owner"]
            try Self.require(value == "Ada", "the Owner field holds \(value ?? "nothing")")
            return "Owner reads 'Ada'"
        }
        record("secure fields stay redacted") {
            let snapshot = try session.snapshot()
            let secure = snapshot.controls.filter(\.redacted)
            try Self.require(!secure.isEmpty, "no redacted control")
            try Self.require(secure.allSatisfy { $0.label == nil && $0.value == nil && $0.actions.isEmpty }, "a redacted control kept text or actions")
            let encoded = String(decoding: try JSONEncoder().encode(snapshot), as: UTF8.self)
            try Self.require(!encoded.contains(FixtureNames.secret), "the secret reached the snapshot")
            return "\(secure.count) redacted, secret absent from the snapshot"
        }
        record("read a long value whole") {
            let notes = try Self.control(session.snapshot(), label: FixtureNames.notes)
            try Self.require(notes.value?.hasSuffix("The code word is \(FixtureNames.codeWord).") == true, "the value was cut")
            return "\(notes.value?.count ?? 0) characters, code word at the end"
        }
        record("increment") {
            let before = try fixture.report().stepper
            let copies = try Self.control(session.snapshot(), label: "Copies")
            try session.perform(.increment, on: copies.id)
            _ = try fixture.wait(for: { if case .stepper = $0 { true } else { false } })
            let after = try fixture.report().stepper
            try Self.require(after == before + 1, "stepper went from \(before) to \(after)")
            return "stepper \(before) → \(after)"
        }
        record("toggle") {
            let gift = try Self.control(session.snapshot(), label: FixtureNames.gift)
            try session.perform(.press, on: gift.id)
            let lines = try fixture.wait(for: { if case .gift = $0 { true } else { false } })
            try Self.require(lines.last == .gift(true), "the checkbox did not turn on")
            return "Gift wrap on"
        }
        record("actions outside the session's grant") {
            let snapshot = try session.snapshot()
            let field = try Self.control(snapshot, label: FixtureNames.typeHere)
            try Self.expect(.actionDenied) { try session.perform(.confirm, on: field.id) }
            let stamp = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            try Self.expect(.actionUnavailable) { try session.perform(.increment, on: stamp.id) }
            try Self.expect(.invalidArgument) { try session.perform(.press, on: stamp.id, text: "x") }
            return "denied, unavailable and invalid requests refused"
        }
        record("the window moved by its owner") {
            fixture.send("move 140 60")
            _ = try fixture.wait(for: { if case .moved = $0 { true } else { false } })
            let stamp = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            try session.perform(.press, on: stamp.id)
            _ = try fixture.wait(for: { $0 == .stamp })
            return "found and pressed after the move"
        }
        record("the window resized after a snapshot") {
            let stamp = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            fixture.send("resize 620 460")
            _ = try fixture.wait(for: { if case .resized = $0 { true } else { false } })
            try session.perform(.press, on: stamp.id)
            _ = try fixture.wait(for: { $0 == .stamp })
            return "an element action still reaches its control after a resize"
        }
        if capture {
            let pictures = self.pictures
            await record("capture and recognize") {
                let image = try await session.capture(maxEdge: 1_280)
                let text = try image.recognizedText()
                try Self.require(text.contains { $0.contains(FixtureNames.stamp) }, "OCR did not find \(FixtureNames.stamp)")
                let centre = CGPoint(x: Double(image.image.width) / 2, y: Double(image.image.height) / 2)
                let bounds = image.geometry.windowBounds
                let point = try image.geometry.windowPoints([centre], in: bounds)[0]
                try Self.require(abs(point.x - bounds.width / 2) < 1 && abs(point.y - bounds.height / 2) < 1, "centre maps to \(point)")
                if let pictures {
                    try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
                    let url = pictures.appendingPathComponent("fixture.png")
                    guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
                        throw RigError.check("cannot write \(url.path)")
                    }
                    CGImageDestinationAddImage(file, image.image, nil)
                    try Self.require(CGImageDestinationFinalize(file), "cannot write \(url.path)")
                }
                return "\(image.image.width)×\(image.image.height), \(text.count) lines recognized"
            }
        }
        record("cancel, then carry on") {
            session.cancel()
            _ = try session.snapshot()
            return "a cancelled session accepts new work"
        }
        record("a window that has gone") {
            let stamp = try Self.control(session.snapshot(), label: FixtureNames.stamp, role: "AXButton")
            fixture.stop()
            try Self.expect(.staleWindow) { try session.perform(.press, on: stamp.id) }
            try Self.expect(.staleWindow) { _ = try session.snapshot() }
            return "press and snapshot refused once the fixture quit"
        }
        record("close") {
            session.close()
            try Self.expect(.closed) { _ = try session.snapshot() }
            return "a closed session admits nothing"
        }
    }
}
