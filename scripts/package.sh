#!/bin/sh
# Build the C distribution from the same Swift target a source client uses.
set -eu
# File modes and timestamps are recorded inside the static archive.
umask 022
export ZERO_AR_DATE=1
root=$(cd "$(dirname "$0")/.." && pwd)
version=${1:-dev}
case "$version" in
    *[!A-Za-z0-9._-]*) echo 'Invalid version' >&2; exit 2 ;;
esac
scratch=${AUXCU_BUILD_DIR:-"$root/.build/release-bundle"}
out=${AUXCU_OUTPUT_DIR:-"$root/dist"}
name="AuxComputerUseC-$version"
mkdir -p "$scratch" "$out"
scratch=$(cd "$scratch" && pwd)
out=$(cd "$out" && pwd)
stage=$(mktemp -d "$scratch/package.XXXXXX")
bundle="$stage/$name"
archive="$out/$name.zip"
if [ -e "$archive" ] || [ -e "$archive.sha256" ]; then
    echo "Choose a new version or output directory. $archive already exists." >&2
    exit 2
fi
mkdir "$bundle"
set -- --package-path "$root" --scratch-path "$scratch/build" --cache-path "$scratch/cache" \
    -c release --arch arm64 --product AuxComputerUseKit \
    -Xswiftc -gnone \
    -Xswiftc -file-prefix-map -Xswiftc "$root=." \
    -Xswiftc -debug-prefix-map -Xswiftc "$scratch=."
swift build "$@"
bin=$(swift build "$@" --show-bin-path)
# The linker debug map can still include absolute paths with -gnone.
lib="$stage/libAuxComputerUseKit.a"
xcrun strip -S -o "$lib" "$bin/libAuxComputerUseKit.a"
python3 "$root/scripts/check-source.py" --archive "$lib"
framework="$bundle/AuxComputerUseC.xcframework"
xcodebuild -create-xcframework -library "$lib" -headers "$root/include" -output "$framework"
cp "$root/LICENSE" "$root/NOTICE" "$root/Examples/inspect.c" "$root/C-API.md" "$bundle/"
(
    cd "$bundle"
    shasum -a 256 LICENSE NOTICE C-API.md inspect.c \
        AuxComputerUseC.xcframework/Info.plist AuxComputerUseC.xcframework/macos-arm64/*.a \
        AuxComputerUseC.xcframework/macos-arm64/Headers/* > SHA256SUMS
)
# Archive only the checksummed payload. Stable timestamps and ordering keep
# extraction independent of the packaging machine's clock and file modes.
python3 - "$bundle" <<'PYTHON'
import sys
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

bundle = Path(sys.argv[1])
manifest = bundle / "SHA256SUMS"
members = [manifest] + [bundle / line.split("  ", 1)[1] for line in manifest.read_text().splitlines()]
with ZipFile(bundle.parent / (bundle.name + ".zip"), "x") as target:
    for entry in sorted(members):
        if entry.is_symlink() or not entry.resolve().is_relative_to(bundle.resolve()):
            raise SystemExit("Invalid archive input")
        info = ZipInfo(str(entry.relative_to(bundle.parent)))
        info.external_attr = 0o100644 << 16
        target.writestr(info, entry.read_bytes(), compress_type=ZIP_DEFLATED)
PYTHON
(cd "$stage" && shasum -a 256 "$name.zip" > "$name.zip.sha256")
unzip -q "$stage/$name.zip" -d "$stage/unpacked"
extracted="$stage/unpacked/$name"
(cd "$extracted" && shasum -a 256 -c SHA256SUMS)
for document in LICENSE NOTICE C-API.md; do
    cmp "$root/$document" "$extracted/$document"
done
# Test exactly the public headers and archive in the resulting XCFramework.
slice="$extracted/AuxComputerUseC.xcframework/macos-arm64"
xcrun clang -target arm64-apple-macosx15.0 -std=c11 -Wall -Wextra -Werror \
    -I "$slice/Headers" -c "$extracted/inspect.c" -o "$stage/inspect.o"
xcrun swiftc -target arm64-apple-macosx15.0 "$stage/inspect.o" \
    "$slice/libAuxComputerUseKit.a" -o "$stage/inspect"
"$stage/inspect"
xcrun clang++ -x c++ -target arm64-apple-macosx15.0 -std=c++17 -Wall -Wextra -Werror \
    -I "$slice/Headers" -c "$extracted/inspect.c" -o "$stage/inspect-cxx.o"
xcrun swiftc -target arm64-apple-macosx15.0 "$stage/inspect-cxx.o" \
    "$slice/libAuxComputerUseKit.a" -lc++ -o "$stage/inspect-cxx"
"$stage/inspect-cxx"
xcrun clang -x objective-c -fobjc-arc -target arm64-apple-macosx15.0 -std=c11 -Wall -Wextra -Werror \
    -I "$slice/Headers" -c "$extracted/inspect.c" -o "$stage/inspect-objc.o"
xcrun swiftc -target arm64-apple-macosx15.0 "$stage/inspect-objc.o" \
    "$slice/libAuxComputerUseKit.a" -lobjc -o "$stage/inspect-objc"
"$stage/inspect-objc"
# Check the complete public symbol set, including APIs the sample does not call.
grep -Eo 'auxcu_v1_[a-z_]+[(]' "$slice/Headers/aux_computer_use.h" | tr -d '(' | sort > "$stage/header"
xcrun nm -gU "$slice/libAuxComputerUseKit.a" | awk '$NF ~ /^_auxcu_v1_/ {print substr($NF, 2)}' | sort > "$stage/symbols"
test -s "$stage/header"
diff -u "$stage/header" "$stage/symbols"
xcrun clang -target arm64-apple-macosx15.0 -std=c11 -Wall -Wextra -Werror \
    -I "$slice/Headers" -fsyntax-only "$root/scripts/abi-v1.c"
# Build outside the source package using only the extracted binary module.
cp -R "$root/Examples/BinaryClient" "$stage/client"
cp -R "$extracted/AuxComputerUseC.xcframework" "$stage/client/"
swift run --package-path "$stage/client" BinaryClient
cp "$stage/$name.zip" "$stage/$name.zip.sha256" "$out/"
(cd "$out" && shasum -a 256 -c "$name.zip.sha256")
printf '%s\n' "$archive"
