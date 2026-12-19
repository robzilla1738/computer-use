// A disposable window for the rigs. It records what reaches its controls on standard output and
// takes commands on standard input (RigKit.FixtureLine). It never activates itself, so it stays
// behind the window you are using, and it quits when its input closes or after fifteen minutes.
//
//   RigFixture [--scene controls|orders]
import AppKit
import RigKit

setvbuf(stdout, nil, _IOLBF, 0)

func emit(_ line: String) {
    print(line)
}

final class Fixture: NSObject, NSApplicationDelegate, NSTableViewDataSource {
    let scene: String
    var window: NSWindow!
    var fields = [(name: String, field: NSTextField)]()
    let gift = NSButton(checkboxWithTitle: FixtureNames.gift, target: nil, action: nil)
    let stepper = NSStepper()

    init(scene: String) {
        self.scene = scene
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: NSRect(x: 160, y: 160, width: 560, height: 420),
                          styleMask: [.titled, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = FixtureNames.title
        window.isReleasedWhenClosed = false
        window.contentView = scene == "orders" ? orders() : controls()
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { emit("ready \(self.window.windowNumber)") }
        Thread.detachNewThread { self.listen() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 15 * 60) { NSApp.terminate(nil) }
    }

    private func field(_ name: String, label: String?, secure: Bool = false, value: String = "") -> NSTextField {
        let field = secure ? NSSecureTextField() : NSTextField()
        field.stringValue = value
        if let label { field.setAccessibilityLabel(label) }
        fields.append((name, field))
        return field
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.spacing = 8
        return stack
    }

    private func controls() -> NSView {
        let stamp = NSButton(title: FixtureNames.stamp, target: self, action: #selector(stamped))
        gift.target = self
        gift.action = #selector(gifted)
        stepper.minValue = 0
        stepper.maxValue = 99
        stepper.target = self
        stepper.action = #selector(stepped)
        stepper.setAccessibilityLabel("Copies")
        let typeHere = field("type-here", label: FixtureNames.typeHere)
        typeHere.placeholderString = FixtureNames.typeHere
        // Named only by the text beside it, as many forms are.
        let owner = field("owner", label: nil)
        let password = field("password", label: FixtureNames.password, secure: true, value: FixtureNames.secret)
        let filler = String(repeating: "Nothing in this sentence matters to the reader. ", count: 50)
        let notes = field("notes", label: FixtureNames.notes, value: filler + "The code word is \(FixtureNames.codeWord).")
        for each in [typeHere, owner, password, notes] {
            each.widthAnchor.constraint(equalToConstant: 320).isActive = true
        }
        let stack = NSStackView(views: [
            row([typeHere, stamp]),
            row([NSTextField(labelWithString: FixtureNames.owner), owner]),
            row([password]),
            row([notes]),
            row([gift, stepper]),
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        return stack
    }

    private func orders() -> NSView {
        let table = NSTableView()
        for (id, width) in [("order", 120.0), ("customer", 200.0), ("total", 120.0)] {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
            column.title = id.capitalized
            column.width = width
            table.addTableColumn(column)
        }
        table.dataSource = self
        table.setAccessibilityLabel("Orders")
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        return scroll
    }

    func numberOfRows(in tableView: NSTableView) -> Int { FixtureNames.orders }

    func tableView(_ tableView: NSTableView, objectValueFor column: NSTableColumn?, row: Int) -> Any? {
        switch column?.identifier.rawValue {
        case "order": return String(format: "SO-%05d", 10_000 + row)
        case "customer": return "Customer \(row % 37 + 1)"
        default: return String(format: "$%d.%02d", 10 + row * 7 % 900, row * 13 % 100)
        }
    }

    @objc func stamped() { emit("stamp") }
    @objc func gifted() { emit("gift \(gift.state == .on ? "on" : "off")") }
    @objc func stepped() { emit("stepper \(stepper.integerValue)") }

    private func report() {
        for (name, field) in fields where !(field is NSSecureTextField) {
            emit("field \(name) \(FixtureLine.escape(field.stringValue))")
        }
        emit("gift \(gift.state == .on ? "on" : "off")")
        emit("stepper \(stepper.integerValue)")
        emit("end")
    }

    /// Moves and resizes are the fixture's own, as if a person dragged the window.
    private func run(_ command: [Substring]) {
        let numbers = command.dropFirst().compactMap { Double($0) }
        switch (command.first, numbers.count) {
        case ("report", 0): report()
        case ("move", 2):
            var frame = window.frame
            frame.origin.x += numbers[0]
            frame.origin.y -= numbers[1]
            window.setFrame(frame, display: true)
            emit("moved \(Int(frame.origin.x)) \(Int(frame.origin.y))")
        case ("resize", 2):
            var frame = window.frame
            frame.origin.y += frame.height - numbers[1]
            frame.size = CGSize(width: numbers[0], height: numbers[1])
            window.setFrame(frame, display: true)
            emit("resized \(Int(frame.width)) \(Int(frame.height))")
        case ("quit", 0): NSApp.terminate(nil)
        default: emit("unknown \(command.joined(separator: " "))")
        }
    }

    private func listen() {
        while let line = readLine() {
            let command = line.split(separator: " ")
            DispatchQueue.main.sync { self.run(command) }
        }
        DispatchQueue.main.async { NSApp.terminate(nil) }
    }
}

let arguments = CommandLine.arguments.dropFirst()
let scene = arguments.first == "--scene" ? arguments.dropFirst().first ?? "" : "controls"
guard ["controls", "orders"].contains(scene) else {
    FileHandle.standardError.write(Data("RigFixture [--scene controls|orders]\n".utf8))
    exit(2)
}
let app = NSApplication.shared
let fixture = Fixture(scene: scene)
app.delegate = fixture
app.setActivationPolicy(.regular)
app.run()
