#!/usr/bin/env bash
# Builds "Scale Sales.app" into ./dist. Needs macOS 14+ and the Xcode
# Command Line Tools (xcode-select --install). Full Xcode is not required.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="Scale Sales"
BUNDLE_ID="gg.scale.salestopbar"
VERSION="${VERSION:-1.0.0}"
DIST="dist"
APP="$DIST/$APP_NAME.app"

# The SwiftPM build system that ships with some Command Line Tools fails to
# start; the native build system works everywhere.
BUILD_FLAGS=(-c release)
if swift build --help 2>/dev/null | grep -q -- "--build-system"; then
  BUILD_FLAGS+=(--build-system native)
fi
# Try a universal (Apple Silicon + Intel) build first; fall back to this Mac's arch.
if swift build "${BUILD_FLAGS[@]}" --arch arm64 --arch x86_64 2>/dev/null; then
  BUILD_FLAGS+=(--arch arm64 --arch x86_64)
else
  swift build "${BUILD_FLAGS[@]}"
fi
BIN="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path 2>/dev/null || true)/ScaleSalesTopbar"
[ -x "$BIN" ] || BIN="$(find .build -ipath '*release/ScaleSalesTopbar' -type f -perm -u+x | head -1)"
if [ -z "$BIN" ] || [ ! -x "$BIN" ]; then
  echo "error: could not find the built ScaleSalesTopbar binary" >&2
  exit 1
fi
echo "Using binary: $BIN ($(lipo -archs "$BIN" 2>/dev/null || echo unknown))"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ScaleSalesTopbar"

# App icon from the color Scale.gg mark (best effort).
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
TMP_PNG="$(mktemp -d)"
if qlmanage -t -s 1024 -o "$TMP_PNG" Resources/scale-mark.svg >/dev/null 2>&1; then
  SRC="$TMP_PNG/scale-mark.svg.png"
  for size in 16 32 128 256 512; do
    sips -z $size $size "$SRC" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) "$SRC" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns" || true
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>ScaleSalesTopbar</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict>
</plist>
PLIST

# Ad-hoc signature so macOS will run it locally. Use a Developer ID and
# notarization for public downloads (see README).
codesign --force --deep --sign "${SIGN_IDENTITY:--}" "$APP"

(cd "$DIST" && rm -f "Scale-Sales-mac.zip" && ditto -c -k --keepParent "$APP_NAME.app" "Scale-Sales-mac.zip")
echo "Built $APP and $DIST/Scale-Sales-mac.zip"
