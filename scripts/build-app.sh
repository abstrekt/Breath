#!/bin/bash
# Builds build/Breath.app with the Xcode command-line tools.
#
#   scripts/build-app.sh            universal app (Apple silicon + Intel), ad-hoc signed
#   scripts/build-app.sh --release  same, plus dist/Breath-<version>.zip and its SHA-256
#
# Compiles with swiftc directly (no SwiftPM needed). scripts/toolchain.sh picks a
# macOS SDK the installed compiler can read.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
APP="$ROOT/build/Breath.app"
VERSION="1.0.0"
BUNDLE_ID="io.github.abstrekt.breath"
MODE="${1:-}"

source scripts/toolchain.sh

compile() { # $1 = arch (arm64 or x86_64)
  local out=".build/swiftc-release-$1"
  local flags=(-sdk "$SDKROOT" -target "$1-apple-macos14.0" -O)
  mkdir -p "$out"
  swiftc "${flags[@]}" -emit-module -emit-library -static -module-name BreathCore -parse-as-library \
    -o "$out/libBreathCore.a" -emit-module-path "$out/BreathCore.swiftmodule" Sources/BreathCore/*.swift
  swiftc "${flags[@]}" -module-name Breath -I "$out" -L "$out" -lBreathCore \
    -o "$out/Breath" Sources/Breath/*.swift
}

compile arm64
compile x86_64
echo "built universal binary with $SDKROOT"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create .build/swiftc-release-arm64/Breath .build/swiftc-release-x86_64/Breath \
  -output "$APP/Contents/MacOS/Breath"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>Breath</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>Breath</string>
  <key>CFBundleDisplayName</key><string>Breath</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict>
</plist>
PLIST
printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
codesign --verify --deep --strict "$APP"
echo "built $APP"

if [ "$MODE" = "--release" ]; then
  mkdir -p dist
  ZIP="dist/Breath-$VERSION.zip"
  rm -f "$ZIP"
  ditto -c -k --norsrc --noextattr --noqtn --keepParent "$APP" "$ZIP"
  (cd dist && shasum -a 256 "Breath-$VERSION.zip" | tee "Breath-$VERSION.zip.sha256")
fi
