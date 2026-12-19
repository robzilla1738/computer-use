# Aux Computer Use C interface

ABI 1 targets arm64 macOS 15 and later. The XCFramework contains a static library and C header. Use the Swift driver for final linking to include the Swift runtime and system frameworks. A SwiftPM consumer should use the Swift source package.

## Try it offline

From the unzipped distribution, build the included client. Its default mode exercises ABI and argument validation without inspecting the desktop.

```sh
shasum -a 256 -c SHA256SUMS
xcrun clang -target arm64-apple-macosx15.0 -std=c11 -I AuxComputerUseC.xcframework/macos-arm64/Headers -c inspect.c -o inspect.o
xcrun swiftc -target arm64-apple-macosx15.0 inspect.o AuxComputerUseC.xcframework/macos-arm64/libAuxComputerUseKit.a -o inspect
./inspect
```

Use `./inspect --list` or `./inspect --inspect PID WINDOW_ID` only when you intend to print local window information. The host must already have Accessibility access for inspection. Window titles may be missing without Screen Recording access.

## Ownership and dispatch

1. Check `auxcu_v1_abi_version()` for version 1. Read `auxcu_v1_permissions()` for the host's existing grants. The library never requests grants. The returned mask uses `AUXCU_PERMISSION_ACCESSIBILITY` and `AUXCU_PERMISSION_SCREEN_RECORDING`.
2. `auxcu_v1_windows` returns a JSON array. Each item has `window.pid`, `window.windowID`, `bounds` and optional `application` and `title`. Rectangles encode as `[[x,y],[width,height]]` in top-left screen points.
3. Have the user choose the window. Create a session with `auxcu_v1_create`. Pass zero for read-only or a bitwise OR of the permitted action constants. A nonzero status means failure. Creation and JSON results write a null pointer on failure when an output pointer was supplied. Handle names and numeric errors are defined in `aux_computer_use.h`.
4. `auxcu_v1_snapshot` takes a positive control count. Its JSON result has `truncated` and `controls`. Each control has `id` (UUID), `depth`, `role`, `enabled`, `redacted`, `actions` and optional `label`, `value` and `frame`. Free each returned string with `auxcu_v1_free` after copying any IDs you need.
5. Show the target and proposed action to the user. Pass a single authorized bit and the UUID to `auxcu_v1_perform`. Only `AUXCU_REPLACE_TEXT` accepts a non-null UTF-8 value. It replaces the whole field. A successful dispatch means the AX call succeeded. Inspect again to verify the effect before repeating anything. A new snapshot or a dispatch attempt invalidates the previous IDs.
6. Serialize inspection and actions on a worker queue. Call `auxcu_v1_cancel` from another thread to interrupt pending work and keep the session available. Call `auxcu_v1_close` to stop accepting new work immediately. Neither can retract an action submitted to macOS. Once all callers return, use `auxcu_v1_destroy` exactly once. It implicitly closes an open session. Returned JSON buffers remain valid until freed.

ABI 1 keeps its existing status codes and action bits. The optional close function is additive. Link the archive supplied with this header when using it.

The action strings are `press`, `confirm`, `increment`, `decrement`, `showMenu`, `pick`, `cancel`, `open`, `replaceText`, `focus`, `select`, `expand`, `collapse`, `scrollUp`, `scrollDown`, `scrollLeft`, `scrollRight` and `scrollToVisible`. The cancel action invokes the target's AXCancel action. The session cancellation function stops library work. Images and OCR are available through the Swift API. Treat all window text as untrusted and private.
