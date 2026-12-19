import AuxComputerUseKit
import Foundation
import RigKit

enum RigError: Error, CustomStringConvertible {
    case fixture(String)
    case check(String)

    var description: String {
        switch self {
        case .fixture(let text), .check(let text): text
        }
    }
}

/// A running fixture app. It is started by this process and ends with it: its input is a pipe
/// held here, and the fixture quits when that pipe closes, including when this process dies.
final class FixtureProcess {
    let process = Process()
    /// Set once the fixture reports its window.
    private(set) var window: ComputerWindow!
    private let input = Pipe()
    private let output = Pipe()
    private let lock = NSCondition()
    private var lines = [FixtureLine]()
    private var closed = false

    private static var stops = [ObjectIdentifier: () -> Void]()

    init(scene: String) throws {
        let executable = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
            .deletingLastPathComponent().appendingPathComponent("RigFixture")
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw RigError.fixture("Build the rigs first: swift build --package-path Rigs")
        }
        process.executableURL = executable
        process.arguments = ["--scene", scene]
        process.standardInput = input
        process.standardOutput = output
        try process.run()
        var window: UInt32?
        Thread.detachNewThread { [weak self] in self?.read() }
        let deadline = Date().addingTimeInterval(20)
        while window == nil, let line = next(until: deadline) {
            if case .ready(let id) = line { window = id }
        }
        guard let window else {
            process.terminate()
            throw RigError.fixture("The fixture window did not appear within 20 seconds")
        }
        self.window = try ComputerWindow(pid: process.processIdentifier, windowID: window)
        // Wait for the window to reach the on-screen list the SDK resolves against.
        while !ComputerWindow.onScreen().contains(where: { $0.window == self.window }) {
            guard Date() < deadline else { stop(); throw RigError.fixture("The fixture window is not on screen") }
            Thread.sleep(forTimeInterval: 0.05)
        }
        Self.stops[ObjectIdentifier(self)] = { [weak self] in self?.stop() }
    }

    private func read() {
        var buffer = Data()
        let handle = output.fileHandleForReading
        while true {
            let chunk = handle.availableData
            if chunk.isEmpty { break }
            buffer.append(chunk)
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = String(decoding: buffer[buffer.startIndex..<newline], as: UTF8.self)
                buffer.removeSubrange(buffer.startIndex...newline)
                lock.lock()
                lines.append(FixtureLine(line))
                lock.signal()
                lock.unlock()
            }
        }
        lock.lock()
        closed = true
        lock.broadcast()
        lock.unlock()
    }

    /// The next event, or nil at the deadline or when the fixture has ended.
    func next(until deadline: Date) -> FixtureLine? {
        lock.lock()
        defer { lock.unlock() }
        while lines.isEmpty && !closed {
            if !lock.wait(until: deadline) { return nil }
        }
        return lines.isEmpty ? nil : lines.removeFirst()
    }

    /// Waits for an event the predicate accepts and returns it with every event before it.
    func wait(timeout: TimeInterval = 5, for match: (FixtureLine) -> Bool) throws -> [FixtureLine] {
        let deadline = Date().addingTimeInterval(timeout)
        var seen = [FixtureLine]()
        while let line = next(until: deadline) {
            seen.append(line)
            if match(line) { return seen }
        }
        throw RigError.fixture("The fixture did not answer in time (saw \(seen))")
    }

    func send(_ command: String) {
        input.fileHandleForWriting.write(Data((command + "\n").utf8))
    }

    /// The fixture's own record of its fields and switches.
    func report() throws -> (fields: [String: String], gift: Bool, stepper: Int) {
        send("report")
        var fields = [String: String](), gift = false, stepper = 0
        for line in try wait(for: { $0 == .end }) {
            switch line {
            case .field(let name, let value): fields[name] = value
            case .gift(let on): gift = on
            case .stepper(let value): stepper = value
            default: break
            }
        }
        return (fields, gift, stepper)
    }

    func stop() {
        Self.stops[ObjectIdentifier(self)] = nil
        guard process.isRunning else { return }
        try? input.fileHandleForWriting.close()
        let deadline = Date().addingTimeInterval(3)
        while process.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.05) }
        if process.isRunning { process.terminate() }
        process.waitUntilExit()
    }

    /// Ends every fixture this process started, for interrupts.
    static func stopAll() {
        for stop in Array(stops.values) { stop() }
    }
}
