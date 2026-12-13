#!/bin/bash
# Build MacCleaner.app (release) vào thư mục ./build
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Mac Cleaner"
EXEC="MacCleaner"
OUT="build/${APP_NAME}.app"

swift build -c release --arch arm64 --arch x86_64 2>/dev/null || swift build -c release
BIN="$(swift build -c release --show-bin-path 2>/dev/null)/${EXEC}"
[ -f "$BIN" ] || BIN=".build/apple/Products/Release/${EXEC}"

rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN" "$OUT/Contents/MacOS/${EXEC}"
cp Resources/Info.plist "$OUT/Contents/Info.plist"

# Ký ad-hoc để macOS cho phép chạy & ghi nhớ quyền
codesign --force --deep --sign - "$OUT"

echo "✅ Đã tạo: $OUT"
echo "   Chạy:  open \"$OUT\""
echo "   Cài:   cp -R \"$OUT\" /Applications/"
