# Live rigs

These rigs exercise AuxComputerUseKit against a real window on your Mac. Each run starts its own disposable fixture app, acts only on that app's window and reads every result back from the fixture's own record rather than from what the SDK reports. Nothing else on your desktop is inspected or touched.

| Target | What it does |
| --- | --- |
| `RigFixture` | A small AppKit window with a button, text fields (one named only by the label beside it, one secure, one holding a long text), a checkbox, a stepper, and a 400-row table scene. It logs what reaches its controls, moves and resizes itself on request, never activates itself and quits when the rig's pipe closes or after fifteen minutes. |
| `Rig check` | The session contract, live: press and replace text by name, a field found by its label's position, secure fields redacted with the secret absent from the snapshot, long values read whole, increment and toggle, IDs spent by a dispatch or a new snapshot, actions outside the session's grant refused, element actions that still land after the window moves or resizes, capture with on-device text recognition and coordinate mapping, cancel, a window that has gone, and close. |
| `Rig bench` | Latency of the hot paths: session open (cold and warm), the control walk, find by label, a press round trip to the fixture, replacing 2,000 characters of mixed-script text with exact read-back, a walk after the window moved, the 400-row table walk, capture and text recognition. Results are JSON (`aux-computer-use-microbench-v1`) with every sample, the median and the 90th percentile. |
| `RigKit` | The fixture's line protocol, label geometry, the stress text and the statistics, with offline tests. |

## Permissions

The rig reads the current grants with `PermissionStatus.current` and never requests them. Without Accessibility access it exits before starting the fixture and sends no input. Without Screen Recording it skips capture and text recognition and says so.

macOS attributes a command-line tool's access to the app that launched it, usually your terminal. Grant it in System Settings › Privacy & Security › Accessibility (and Screen Recording for capture) only for as long as you run the rigs, and remove it afterwards if you don't otherwise need it. The fixture itself needs no access.

## Run

From the package root on Apple silicon with macOS 15 or later:

```sh
swift test --package-path Rigs                      # offline: builds both apps, tests RigKit
swift run --package-path Rigs Rig check              # live session checks
swift run --package-path Rigs Rig check --pictures rig-pictures
swift run --package-path Rigs Rig bench --repeats 5 --out bench.json
swift run --package-path Rigs Rig bench --compare bench.json
```

`check` prints one line per check and exits non-zero if any failed. `bench --compare` exits non-zero when a metric's median is more than 25 percent and at least 5 ms slower than the baseline's. Compare runs from the same Mac, macOS version and power state only.

The fixture window appears behind your current window. Leave it alone while a run is going: a click or a drag of your own changes what the fixture records. Press Control-C to stop a run; the fixture quits with the rig.
