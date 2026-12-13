#!/bin/bash
# Build Mac Cleaner.app (release, universal arm64 + x86_64) vào thư mục ./build
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Mac Cleaner"
EXEC="MacCleaner"
OUT="${OUT_DIR:-build}/${APP_NAME}.app"
VERSION_RAW="${VERSION:-}"

if swift build -c release --arch arm64 --arch x86_64; then
    BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
else
    echo "Universal build failed, falling back to host architecture..."
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
fi

BIN="${BIN_DIR}/${EXEC}"
if [ ! -f "$BIN" ]; then
    echo "Error: compiled binary not found at $BIN" >&2
    exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN" "$OUT/Contents/MacOS/${EXEC}"
cp Resources/Info.plist "$OUT/Contents/Info.plist"

if [ -n "$VERSION_RAW" ]; then
    SHORT_VER="${VERSION_RAW#v}"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${SHORT_VER}" "$OUT/Contents/Info.plist"
fi

# Ký ad-hoc để macOS cho phép chạy & ghi nhớ quyền
codesign --force --deep --sign - "$OUT"

echo "✅ Đã tạo: $OUT"
echo "   Arch:  $(lipo -archs "$OUT/Contents/MacOS/${EXEC}" 2>/dev/null || uname -m)"
echo "   Chạy:  open \"$OUT\""
echo "   Cài:   cp -R \"$OUT\" /Applications/"
