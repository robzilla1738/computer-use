import CoreGraphics
import RigKit
import Testing

@Test func fixtureLinesRoundTrip() {
    #expect(FixtureLine("ready 4021") == .ready(window: 4021))
    #expect(FixtureLine("stamp") == .stamp)
    #expect(FixtureLine("gift on") == .gift(true))
    #expect(FixtureLine("stepper 3") == .stepper(3))
    #expect(FixtureLine("moved 300 -20") == .moved(x: 300, y: -20))
    #expect(FixtureLine("resized 620 460") == .resized(width: 620, height: 460))
    #expect(FixtureLine("field owner") == .field(name: "owner", value: ""))
    #expect(FixtureLine("ready soon") == .other("ready soon"))
    #expect(FixtureLine("gift maybe") == .other("gift maybe"))
    let text = "two\nlines with a \\ and spaces"
    #expect(FixtureLine("field notes " + FixtureLine.escape(text)) == .field(name: "notes", value: text))
}

@Test func fieldBesideItsLabel() {
    let label = CGRect(x: 20, y: 100, width: 50, height: 18)
    let candidates = [
        (index: 0, frame: CGRect(x: 80, y: 60, width: 200, height: 22)),   // the row above
        (index: 1, frame: CGRect(x: 300, y: 98, width: 200, height: 22)),  // further along the row
        (index: 2, frame: CGRect(x: 78, y: 98, width: 200, height: 22)),   // right beside it
        (index: 3, frame: CGRect(x: 0, y: 98, width: 15, height: 22)),     // to its left
    ]
    #expect(Layout.beside(label, candidates: candidates) == 2)
    #expect(Layout.beside(label, candidates: [candidates[0], candidates[3]]) == nil)
}

@Test func stressTextHasExactLength() {
    let text = Stress.unicode(count: 2_000)
    #expect(text.count == 2_000)
    #expect(text.unicodeScalars.contains { $0.properties.isEmojiPresentation })
    #expect(Stress.unicode(count: 7).count == 7)
}

@Test func quantilesInterpolate() {
    #expect(Stats.quantile([4, 1, 3, 2], 0.5) == 2.5)
    #expect(Stats.quantile([5], 0.9) == 5)
    #expect(Stats.quantile([0, 10], 0.9) == 9)
    let summary = Summary(unit: "ms", samples: [3, 1, 2])
    #expect(summary.median == 2 && summary.min == 1 && summary.max == 3)
}

@Test func regressionsIgnoreNoise() {
    let base = ["slow": Summary(unit: "ms", samples: [100]), "fast": Summary(unit: "ms", samples: [2]),
                "steady": Summary(unit: "ms", samples: [50])]
    let now = ["slow": Summary(unit: "ms", samples: [140]), "fast": Summary(unit: "ms", samples: [4]),
               "steady": Summary(unit: "ms", samples: [55]), "new": Summary(unit: "ms", samples: [9])]
    #expect(Stats.regressions(current: now, base: base) == [Stats.Regression(metric: "slow", base: 100, current: 140)])
}
