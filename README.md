<h1 align="center">Aux Computer Use</h1>

<p align="center">
  <a href="https://github.com/robzilla1738/computer-use/actions/workflows/check.yml"><img src="https://github.com/robzilla1738/computer-use/actions/workflows/check.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue" alt="Apache 2.0 license"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-black?logo=apple" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/Swift%20%C2%B7%20C-API-orange?logo=swift&logoColor=white" alt="Swift and C interfaces">
</p>

Inspect a Mac window and interact with its controls from your own app. Each session targets one window in one process. Your app chooses which actions to allow and when to close the session.

The library runs locally with your app’s permissions. It works independently of the Aux browser and needs no account, service, model or third-party package.

| If you use | Start here |
| --- | --- |
| Swift | [Package setup](#add-the-swift-package) and [Inspector example](Examples/Inspector/) |
| C, C++ or Objective-C | [C interface](C-API.md) and [example client](Examples/inspect.c) |
| A prebuilt XCFramework | [Verify the archive](#build-the-c-distribution) and [link the binary](#use-the-compiled-c-module-from-swift) |

Both interfaces support Accessibility inspection and actions. The Swift API also supports window capture and on-device text recognition.

## Try it without desktop access

Use an Apple silicon Mac with macOS 15 or later and Swift 6 tools. Packaging requires full Xcode and Python 3.11 or later. The library uses Swift 5 language mode and the example uses Swift 6.

Run these commands from the package root. They exercise synthetic windows, an independent Swift client and the C distribution without requesting permissions or dispatching input.

```sh
python3 scripts/check-source.py
swift test
swift run --package-path Examples/Inspector Inspector
./scripts/package.sh dev
```

## Add the Swift package

To use the SDK directly from GitHub, pin a reviewed commit. For example, the following dependency includes the C session handle fix.

```swift
// Package dependencies
.package(url: "https://github.com/robzilla1738/computer-use.git",
         revision: "376a8b7a5edcb7660492420963462f80775fc9fb")
// Target dependencies
.product(name: "AuxComputerUseKit", package: "computer-use")
```

### Local development

Add this checkout as a local package in Xcode, or put it in a folder named `computer-use` beside your Swift package. Add the following entries to the corresponding arrays in your `Package.swift`.

```swift
// In your Package.swift dependencies
.package(name: "AuxComputerUseKit", path: "../computer-use")
// In your target dependencies
.product(name: "AuxComputerUseKit", package: "AuxComputerUseKit")
```

## Select a window, then inspect it

Use `ComputerWindow.onScreen()` to populate your app's window picker. Titles can be absent. Keep the returned process and window IDs together. The library requires a single Accessibility window of that process matching the selected bounds to within one point.

The [Inspector example](Examples/Inspector/Sources/Inspector/main.swift) implements a complete host flow. The commands below print local window metadata or control contents to the terminal. Replace `PID` and `WINDOW_ID` with IDs you selected from the list.

```sh
swift run --package-path Examples/Inspector Inspector --list
swift run --package-path Examples/Inspector Inspector --inspect PID WINDOW_ID
```

To try a real button on a disposable document, run the example with `--press PID WINDOW_ID`. You must enter a control UUID and confirm the specific press. A press can change another app's state.

## Use the Swift API

Here the host supplies a window and a selection callback. Keep any AppKit presentation on your main actor. With no allowed actions the session is read-only. Call synchronous Accessibility methods on a worker queue.

```swift
import AuxComputerUseKit

func pressButton(in window: ComputerWindow, choose: ([Control]) -> Control?) throws {
    let session = try ComputerSession(window: window, allowedActions: [.press])
    defer { session.close() }
    let snapshot = try session.snapshot()
    let candidates = snapshot.controls.filter { $0.actions.contains(.press) }
    guard let selected = choose(candidates) else { return }
    try session.perform(.press, on: selected.id)
    // Inspect again to verify the application's response.
}
```

Each control has a role, depth, UUID, enabled state and permitted actions, with optional label, value and screen rectangle. A walk returns up to 2,000 controls by default. Check `truncated` for skipped or missing descendants and pass a different positive `limit` as needed.

Supported actions include press, confirm, cancel, open, pick, show menu, increment, decrement, focus, select, expand, collapse, page scrolling in four directions, scroll into view and whole-field text replacement. Actual availability depends on the target. The host controls authorization. Review the requested control and effect before sending input. New snapshots and dispatch attempts invalidate earlier IDs. The session checks window ownership, control identity, current availability and secure input before dispatch.

To opt in to images, pass `permitsCapture: true` when creating the session. Use `try await session.capture(maxEdge: 1280)` and `try image.recognizedText()` for local OCR. `image.geometry.windowPoints(_:in:)` translates image pixels to window-local points and rejects resized windows.

## Permissions and lifetime

- Check `PermissionStatus.current` without prompting. Your host owns Accessibility and Screen Recording permission requests, user consent, action previews and visible stop controls. Test under your actual signed app identity.
- Sessions require Accessibility access. Capture additionally requires Screen Recording access. Secure controls omit labels, values and child content. Images, OCR and other apps' metadata can still contain sensitive material. Treat text as untrusted and avoid retaining it unnecessarily.
- `cancel()` signals pending work. A dispatched action cannot be recalled. `close()` stops future work immediately. A pending macOS call retains the target until it returns. A cancelled session can accept future calls. A closed session cannot. The library installs no app delegate or event tap.
- The low-level `Accessibility` functions serve hosts with their own targeting and policy checks. The session checks apply to `ComputerSession` operations. Window overlays, background pointer synthesis and browser-specific transports stay in the Aux app.

## Check a live window

The [live rigs](Rigs/) drive the library against a disposable fixture app of their own: session checks and a latency benchmark. They need Accessibility access for the process that runs them, and Screen Recording for capture. They never request either.

```sh
swift run --package-path Rigs Rig check
swift run --package-path Rigs Rig bench --out bench.json
```

## Build the C distribution

Run `./scripts/package.sh 0.1.0` with a unique version. It builds an arm64 static XCFramework, checks for local paths, verifies all extracted checksums, runs C, C++ and Objective-C clients and writes the ZIP and SHA-256 file under `dist/`. It leaves existing archives intact. Use `AUXCU_BUILD_DIR` and `AUXCU_OUTPUT_DIR` to place build products elsewhere. Packaging runs locally and does not publish anything.

Before extracting a received archive, compare its checksum with the value supplied by the release owner through a trusted channel. From the directory containing both files, use the actual release version.

```sh
shasum -a 256 -c AuxComputerUseC-0.1.0.zip.sha256
unzip AuxComputerUseC-0.1.0.zip
cd AuxComputerUseC-0.1.0
shasum -a 256 -c SHA256SUMS
```

Then follow the included `C-API.md` instructions. An adjacent checksum detects corruption but does not establish who produced an archive.

## Use the compiled C module from Swift

The [binary client](Examples/BinaryClient/) shows how to link the static XCFramework with SwiftPM. Copy that example into an empty directory outside this checkout, then put the verified AuxComputerUseC.xcframework beside its Package.swift. From the copied directory run `swift run BinaryClient`. It checks the ABI without inspecting other apps. The [Inspector](Examples/Inspector/) uses the full Swift source API, including OCR.

## Prepare an unsigned release

The maintainer prepares releases with the manual **Prepare Computer Use release** workflow or, locally from a clean commit, `python3 -B scripts/release.py VERSION ../candidate` (full Xcode, Python 3.11.4 or later and Gitleaks 8.30.1). It builds the C distribution twice from one source archive, compares the bytes and writes checksums. It creates no release or tag.

## Project information

[Contributing](CONTRIBUTING.md) · [Governance](GOVERNANCE.md) · [Security](SECURITY.md) · [Apache License 2.0](LICENSE) · [Notice](NOTICE)
