import AuxComputerUseKit
import Foundation

func show<T: Encodable>(_ value: T) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    print(String(decoding: try encoder.encode(value), as: UTF8.self))
}

func inspect(_ arguments: [String]) throws {
    if arguments.isEmpty {
        let bounds = CGRect(x: 10, y: 10, width: 160, height: 90)
        let frame = FrameGeometry(windowBounds: bounds, region: CGRect(origin: .zero, size: bounds.size),
                                  pixels: CGSize(width: 320, height: 180))
        let point = try frame.windowPoints([CGPoint(x: 160, y: 90)], in: bounds)[0]
        precondition(point == CGPoint(x: 80, y: 45))
        print("Offline coordinate check passed. Use --list to select a window.")
        return
    }
    if arguments == ["--list"] {
        try show(ComputerWindow.onScreen())
        return
    }
    guard arguments.count == 3, ["--inspect", "--press"].contains(arguments[0]),
          let pid = Int32(arguments[1]), let id = UInt32(arguments[2]) else {
        print("Inspector [--list | --inspect PID WINDOW_ID | --press PID WINDOW_ID]")
        throw ComputerError.invalidArgument
    }
    let window = try ComputerWindow(pid: pid, windowID: id)
    let press = arguments[0] == "--press"
    let session = try ComputerSession(window: window, allowedActions: press ? [.press] : [])
    defer { session.close() }
    let snapshot = try session.snapshot()
    try show(snapshot)
    guard press else { return }
    print("Paste a pressable control's UUID. Return alone exits.")
    guard let line = readLine(), let token = UUID(uuidString: line),
          let control = snapshot.controls.first(where: { $0.id == token && $0.actions.contains(.press) })
    else { return }
    try show(control)
    print("Type PRESS to actuate this control in window \(id) of process \(pid).")
    guard readLine() == "PRESS" else { return }
    try session.perform(.press, on: token)
    print("Action dispatched. Inspect the window again to check the result.")
}

do {
    try inspect(Array(CommandLine.arguments.dropFirst()))
} catch {
    print("Inspector failed with \(error)")
    exit(1)
}
