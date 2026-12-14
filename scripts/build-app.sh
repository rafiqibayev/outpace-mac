#!/bin/bash
# Builds Outpace.app (universal: Apple Silicon + Intel) and packages it as a .dmg and .zip.
# Runs on macOS with Xcode command line tools. Output goes to ./dist
set -euo pipefail

VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Outpace.app"

cd "$ROOT"
echo "==> Compiling (release, universal)"
swift build -c release --arch arm64 --arch x86_64
BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"

echo "==> Assembling Outpace.app"
rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Outpace" "$APP/Contents/MacOS/Outpace"
cp Resources/logos/*.png "$APP/Contents/Resources/"
mkdir -p "$APP/Contents/Resources/Fonts"
cp Resources/Fonts/* "$APP/Contents/Resources/Fonts/"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD_NUMBER/" Resources/Info.plist > "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> App icon"
ICONSET="$DIST/AppIcon.iconset"
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z "$s" "$s" Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z "$d" "$d" Resources/AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"
# Liquid Glass icon (macOS 26+) compiled from the Icon Composer file; AppIcon.icns stays as the fallback.
ACT_OUT="$DIST/actool"
mkdir -p "$ACT_OUT"
if xcrun actool Resources/AppIcon.icon --compile "$ACT_OUT" --app-icon AppIcon \
     --platform macosx --target-device mac --minimum-deployment-target 14.0 \
     --output-partial-info-plist "$ACT_OUT/partial.plist" --output-format human-readable-text; then
  [ -f "$ACT_OUT/Assets.car" ] && cp "$ACT_OUT/Assets.car" "$APP/Contents/Resources/"
  [ -f "$ACT_OUT/AppIcon.icns" ] && cp "$ACT_OUT/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
  ls -la "$ACT_OUT"
else
  echo "warning: actool could not compile AppIcon.icon; using the flat AppIcon.icns"
fi
rm -rf "$ACT_OUT"

echo "==> Ad-hoc signing"
codesign --force --deep --sign - "$APP"
codesign --verify --verbose "$APP"
lipo -info "$APP/Contents/MacOS/Outpace"

echo "==> Packaging"
ditto -c -k --keepParent "$APP" "$DIST/Outpace.zip"
STAGE="$DIST/dmg"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Outpace" -srcfolder "$STAGE" -ov -format UDZO "$DIST/Outpace.dmg" >/dev/null
rm -rf "$STAGE"

echo "==> Done"
ls -la "$DIST"
