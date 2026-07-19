#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
VERSION="$(/usr/bin/tr -d '[:space:]' < "$ROOT/VERSION")"
OUTPUT="${1:-$ROOT/release/Paletide.app}"
APP_NAME="$(/usr/bin/basename "$OUTPUT")"
CONTENTS="$OUTPUT/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
TMP="$(/usr/bin/mktemp -d /tmp/paletide-app.XXXXXX)"
SDK="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
trap '/bin/rm -rf "$TMP"' EXIT

BUILD_NODE="${NODE:-}"
if [ -z "$BUILD_NODE" ] || [ ! -x "$BUILD_NODE" ]; then
  for candidate in \
    "/Applications/ChatGPT.app/Contents/Resources/cua_node/bin/node" \
    "/Applications/Codex.app/Contents/Resources/cua_node/bin/node" \
    "$(/usr/bin/which node 2>/dev/null || true)"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then BUILD_NODE="$candidate"; break; fi
  done
fi
[ -n "$BUILD_NODE" ] || { printf 'Node.js is required to verify bundled assets.\n' >&2; exit 1; }
"$BUILD_NODE" "$ROOT/scripts/verify-assets.mjs" "$ROOT"

case "$OUTPUT" in
  *.app) ;;
  *) printf 'Output must end in .app: %s\n' "$OUTPUT" >&2; exit 1 ;;
esac

/bin/rm -rf "$OUTPUT"
/bin/mkdir -p "$MACOS_DIR" "$RESOURCES/engine" "$(/usr/bin/dirname "$OUTPUT")"

SOURCES=("$ROOT"/app/Sources/*.swift)
ARCH_BINARIES=()
for arch in arm64 x86_64; do
  binary="$TMP/Paletide-$arch"
  /usr/bin/xcrun swiftc \
    -swift-version 5 \
    -parse-as-library \
    -O \
    -whole-module-optimization \
    -target "$arch-apple-macos13.0" \
    -sdk "$SDK" \
    "${SOURCES[@]}" \
    -o "$binary"
  ARCH_BINARIES+=("$binary")
done
/usr/bin/lipo -create "${ARCH_BINARIES[@]}" -output "$MACOS_DIR/Paletide"
/bin/chmod 755 "$MACOS_DIR/Paletide"

# The GUI ships the proven runtime engine as app resources, then installs an
# atomic managed copy under ~/.codex on first use. Keep development and release
# artifacts out of the customer bundle.
for entry in \
  assets presets scripts VERSION LICENSE NOTICE.md README.md \
  PRIVACY.md THIRD_PARTY_NOTICES.md ASSET_LICENSES.md ASSET_MANIFEST.json; do
  [ -e "$ROOT/$entry" ] || continue
  /usr/bin/ditto "$ROOT/$entry" "$RESOURCES/engine/$entry"
done
/bin/mkdir -p "$RESOURCES/engine/references"
/usr/bin/ditto \
  "$ROOT/references/asset-provenance.md" \
  "$RESOURCES/engine/references/asset-provenance.md"
/bin/rm -f \
  "$RESOURCES/engine/scripts/build-macos-app.sh" \
  "$RESOURCES/engine/scripts/build-client-release.sh" \
  "$RESOURCES/engine/scripts/build-release.sh" \
  "$RESOURCES/engine/scripts/package-macos-app.sh" \
  "$RESOURCES/engine/scripts/prepare-standalone-docs.sh" \
  "$RESOURCES/engine/scripts/generate-dmg-background.swift" \
  "$RESOURCES/engine/scripts/layout-dmg.applescript" \
  "$RESOURCES/engine/scripts/install-menubar-macos.sh" \
  "$RESOURCES/engine/scripts/apply-from-menubar-macos.sh" \
  "$RESOURCES/engine/scripts/verify-assets.mjs"
/bin/chmod 755 "$RESOURCES/engine/scripts/"*.sh 2>/dev/null || true

/usr/bin/sed \
  -e "s/__VERSION__/$VERSION/g" \
  -e "s/__BUILD_VERSION__/$(/bin/date -u '+%Y%m%d%H%M')/g" \
  "$ROOT/app/Info.plist" > "$CONTENTS/Info.plist"

# Build the icon set from the dedicated, rights-reviewed application icon.
ICONSET="$TMP/AppIcon.iconset"
/bin/mkdir -p "$ICONSET"
ICON_SOURCE="$ROOT/app/AppIcon-1024.png"
[ -f "$ICON_SOURCE" ] || { printf 'App icon source is missing: %s\n' "$ICON_SOURCE" >&2; exit 1; }
for spec in \
  '16 icon_16x16.png' '32 icon_16x16@2x.png' \
  '32 icon_32x32.png' '64 icon_32x32@2x.png' \
  '128 icon_128x128.png' '256 icon_128x128@2x.png' \
  '256 icon_256x256.png' '512 icon_256x256@2x.png' \
  '512 icon_512x512.png' '1024 icon_512x512@2x.png'; do
  size="${spec%% *}"
  name="${spec#* }"
  /usr/bin/sips -z "$size" "$size" "$ICON_SOURCE" --out "$ICONSET/$name" >/dev/null
done
/usr/bin/iconutil -c icns "$ICONSET" -o "$RESOURCES/AppIcon.icns"

/usr/bin/xattr -cr "$OUTPUT"
if [ -n "${CODE_SIGN_IDENTITY:-}" ]; then
  /usr/bin/codesign --force --deep --options runtime --timestamp \
    --entitlements "$ROOT/app/Paletide.entitlements" \
    --sign "$CODE_SIGN_IDENTITY" "$OUTPUT"
else
  /usr/bin/codesign --force --deep --sign - "$OUTPUT"
fi
/usr/bin/codesign --verify --deep --strict "$OUTPUT"

printf 'Built %s (%s) at %s\n' "$APP_NAME" "$VERSION" "$OUTPUT"
