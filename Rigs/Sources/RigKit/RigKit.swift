import CoreGraphics
import Foundation

/// The line protocol between a rig and the fixture app. The rig writes commands to the
/// fixture's standard input; the fixture writes one event per line to standard output.
public enum FixtureLine: Equatable, Sendable {
    /// Sent once the window is on screen. `window` is the CGWindowID.
    case ready(window: UInt32)
    case stamp
    case gift(Bool)
    /// A field's current text, sent in answer to `report`.
    case field(name: String, value: String)
    case stepper(Int)
    case moved(x: Int, y: Int)
    case resized(width: Int, height: Int)
    /// Ends a `report` answer.
    case end
    case other(String)

    public init(_ line: String) {
        let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        let number = { (index: Int) in parts.count > index ? Int(parts[index]) : nil }
        switch parts.first {
        case "ready" where parts.count == 2: self = UInt32(parts[1]).map { .ready(window: $0) } ?? .other(line)
        case "stamp" where parts.count == 1: self = .stamp
        case "gift" where parts.count == 2 && ["on", "off"].contains(parts[1]): self = .gift(parts[1] == "on")
        case "field" where parts.count == 3: self = .field(name: parts[1], value: Self.unescape(parts[2]))
        case "field" where parts.count == 2: self = .field(name: parts[1], value: "")
        case "stepper" where parts.count == 2: self = number(1).map { .stepper($0) } ?? .other(line)
        case "moved": if let x = number(1), let y = number(2) { self = .moved(x: x, y: y) } else { self = .other(line) }
        case "resized": if let w = number(1), let h = number(2) { self = .resized(width: w, height: h) } else { self = .other(line) }
        case "end" where parts.count == 1: self = .end
        default: self = .other(line)
        }
    }

    /// Field text travels on one line: backslash and newline are escaped.
    public static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\n", with: "\\n")
    }

    public static func unescape(_ text: String) -> String {
        var result = "", escaped = false
        for character in text {
            if escaped {
                result.append(character == "n" ? "\n" : character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else {
                result.append(character)
            }
        }
        return result
    }
}

/// Fixed names shared by the fixture and the rig.
public enum FixtureNames {
    public static let title = "Computer Use Rig Fixture"
    public static let stamp = "Stamp"
    public static let typeHere = "type here"
    public static let owner = "Owner"
    public static let password = "Password"
    public static let notes = "Notes"
    public static let gift = "Gift wrap"
    public static let codeWord = "marigold"
    /// A value the secure field holds. It must never appear in a snapshot.
    public static let secret = "correct-horse-battery"
    public static let orders = 400
}

public enum Layout {
    /// The control whose frame starts nearest to the right of `label` on the same row: a field named
    /// only by the text beside it.
    public static func beside(_ label: CGRect, candidates: [(index: Int, frame: CGRect)]) -> Int? {
        candidates
            .filter { $0.frame.minX >= label.maxX - 1 && abs($0.frame.midY - label.midY) <= max(label.height, $0.frame.height) / 2 }
            .min { $0.frame.minX - label.maxX < $1.frame.minX - label.maxX }?
            .index
    }
}

public enum Stress {
    /// Text of exactly `count` characters mixing accented Latin, CJK, Arabic, Hebrew, combining
    /// marks and emoji, for typing and read-back checks.
    public static func unicode(count: Int) -> String {
        let pieces = ["Crème brûlée façade ", "東京の朝 ", "مرحبا بالعالم ", "שלום עולם ", "e\u{301}a\u{308} ",
                      "👩🏽‍💻🚀 ", "Ωμέγα ", "한국어 문장 ", "naïve coöperate "]
        var text = "", index = 0
        while text.count < count {
            text += pieces[index % pieces.count]
            index += 1
        }
        return String(text.prefix(count))
    }
}

/// Metric summaries and comparison against a saved baseline.
public struct Summary: Codable, Equatable, Sendable {
    public let unit: String
    public let samples: [Double]
    public let median: Double
    public let p90: Double
    public let min: Double
    public let max: Double

    public init(unit: String, samples: [Double]) {
        precondition(!samples.isEmpty, "A metric needs at least one sample")
        self.unit = unit
        self.samples = samples
        median = Stats.quantile(samples, 0.5)
        p90 = Stats.quantile(samples, 0.9)
        min = samples.min()!
        max = samples.max()!
    }
}

public enum Stats {
    /// Linear interpolation between closest ranks.
    public static func quantile(_ values: [Double], _ q: Double) -> Double {
        precondition(!values.isEmpty && (0...1).contains(q))
        let sorted = values.sorted()
        let position = Double(sorted.count - 1) * q
        let lower = Int(position.rounded(.down)), upper = Int(position.rounded(.up))
        return sorted[lower] + (sorted[upper] - sorted[lower]) * (position - Double(lower))
    }

    public struct Regression: Equatable, Sendable {
        public let metric: String
        public let base: Double
        public let current: Double

        public init(metric: String, base: Double, current: Double) {
            self.metric = metric
            self.base = base
            self.current = current
        }
    }

    /// Lower is better for every rig metric. A regression is a median more than `ratio` above the
    /// baseline's and at least `floor` units worse, so timer noise on fast paths is ignored.
    public static func regressions(current: [String: Summary], base: [String: Summary], ratio: Double = 0.25,
                                   floor: Double = 5) -> [Regression] {
        current.keys.sorted().compactMap { name in
            guard let now = current[name], let before = base[name], now.unit == before.unit else { return nil }
            let worse = now.median - before.median
            return worse > before.median * ratio && worse >= floor
                ? Regression(metric: name, base: before.median, current: now.median) : nil
        }
    }
}

public struct BenchReport: Codable, Sendable {
    public static let schema = "aux-computer-use-microbench-v1"
    public let schema: String
    public let system: String
    public let repeats: Int
    public let metrics: [String: Summary]
    /// Facts about the run that are not timings, such as how many controls a walk returned.
    public let facts: [String: Int]

    public init(system: String, repeats: Int, metrics: [String: Summary], facts: [String: Int]) {
        self.schema = Self.schema
        self.system = system
        self.repeats = repeats
        self.metrics = metrics
        self.facts = facts
    }
}
