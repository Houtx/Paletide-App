#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
NODE="${NODE:-}"
if [ -z "$NODE" ] || [ ! -x "$NODE" ]; then
  for candidate in \
    "/Applications/ChatGPT.app/Contents/Resources/cua_node/bin/node" \
    "/Applications/Codex.app/Contents/Resources/cua_node/bin/node" \
    "$(/usr/bin/which node 2>/dev/null || true)"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then NODE="$candidate"; break; fi
  done
fi
[ -x "$NODE" ] || { printf 'Node.js is required to verify packaged assets.\n' >&2; exit 1; }
TMP="$(/usr/bin/mktemp -d /tmp/paletide-package-test.XXXXXX)"
APP="$TMP/Paletide.app"
ZIP="$TMP/Paletide.zip"
DMG="$TMP/Paletide.dmg"
DMG_MOUNT="$TMP/dmg-mount"
TEST_VOLUME_NAME="Paletide Test $$"
DMG_ATTACHED="false"
LAYOUT_LOCK="/tmp/com.feiaway.paletide-dmg-layout.lock"
TEST_LOCK_HELD="false"

cleanup() {
  if [ "$DMG_ATTACHED" = "true" ]; then
    /usr/bin/hdiutil detach "$DMG_MOUNT" -force -quiet >/dev/null 2>&1 || true
  fi
  if [ "$TEST_LOCK_HELD" = "true" ]; then
    /bin/rm -f "$LAYOUT_LOCK"
  fi
  /bin/rm -rf "$TMP"
}
trap cleanup EXIT

fail() {
  printf 'package-macos-app test failed: %s\n' "$1" >&2
  exit 1
}

visible_items() {
  /usr/bin/find "$1" -mindepth 1 -maxdepth 1 ! -name '.*' -print | \
    while IFS= read -r item; do /usr/bin/basename "$item"; done | \
    LC_ALL=C /usr/bin/sort
}

LAYOUT_SCRIPT="$ROOT/scripts/layout-dmg.applescript"
GENERATOR="$ROOT/scripts/generate-dmg-background.swift"
GENERATED_BACKGROUND="$TMP/generated-background.png"

/usr/bin/osacompile -o "$TMP/layout.scpt" "$LAYOUT_SCRIPT"
/usr/bin/xcrun swiftc -typecheck "$GENERATOR"
/usr/bin/xcrun swift "$GENERATOR" "$GENERATED_BACKGROUND"

GENERATED_WIDTH="$(
  /usr/bin/sips -g pixelWidth "$GENERATED_BACKGROUND" | \
    /usr/bin/awk '/pixelWidth/ { print $2 }'
)"
GENERATED_HEIGHT="$(
  /usr/bin/sips -g pixelHeight "$GENERATED_BACKGROUND" | \
    /usr/bin/awk '/pixelHeight/ { print $2 }'
)"
[ "$GENERATED_WIDTH" = "1440" ] || fail 'generated background width is not 1440 pixels'
[ "$GENERATED_HEIGHT" = "1000" ] || fail 'generated background height is not 1000 pixels'

for contract in \
  'set bounds of installerWindow to {160, 120, 880, 650}' \
  'set arrangement of viewOptions to not arranged' \
  'set icon size of viewOptions to 112' \
  'set background picture of viewOptions to file ".background:dmg-background.png"' \
  'set position of item "Paletide.app" to {175, 235}' \
  'set position of item "应用程序" to {545, 235}' \
  'set position of item "使用说明与许可" to {600, 380}'
do
  /usr/bin/grep -F -q "$contract" "$LAYOUT_SCRIPT" || \
    fail "layout contract is missing: $contract"
done

/bin/mkdir -p \
  "$APP/Contents/Resources/engine/references" \
  "$APP/Contents/Resources/engine/assets" \
  "$APP/Contents/Resources/engine/scripts"
/usr/bin/printf 'fixture app\n' > "$APP/Contents/Info.plist"
/usr/bin/ditto "$ROOT/presets" "$APP/Contents/Resources/engine/presets"
/bin/cp \
  "$ROOT/ASSET_MANIFEST.json" \
  "$ROOT/ASSET_LICENSES.md" \
  "$APP/Contents/Resources/engine/"
/bin/cp "$ROOT/assets/license-public-key.pem" \
  "$APP/Contents/Resources/engine/assets/license-public-key.pem"
/bin/cp \
  "$ROOT/scripts/common-macos.sh" \
  "$ROOT/scripts/license-check.mjs" \
  "$ROOT/scripts/license-lease.mjs" \
  "$ROOT/scripts/theme-schema.mjs" \
  "$ROOT/scripts/theme-transaction.mjs" \
  "$APP/Contents/Resources/engine/scripts/"
/bin/cp \
  "$ROOT/references/asset-provenance.md" \
  "$APP/Contents/Resources/engine/references/asset-provenance.md"

"$ROOT/scripts/package-macos-app.sh" "$APP" "$ZIP" >/dev/null
/bin/mkdir -p "$TMP/zip"
/usr/bin/ditto -x -k "$ZIP" "$TMP/zip"
ZIP_ROOT="$TMP/zip/Paletide"
[ -d "$ZIP_ROOT/Paletide.app/Contents" ] || fail 'ZIP app bundle is missing'
"$NODE" "$ROOT/tests/packaged-assets-check.mjs" \
  "$ZIP_ROOT/Paletide.app/Contents/Resources/engine" >/dev/null
EXPECTED_ZIP="$(
  /usr/bin/printf '%s\n' \
    'ASSET_LICENSES.md' \
    'Paletide.app' \
    'THIRD_PARTY_NOTICES.md' \
    '使用说明.txt' \
    '隐私与本地处理.md' | LC_ALL=C /usr/bin/sort
)"
[ "$(visible_items "$ZIP_ROOT")" = "$EXPECTED_ZIP" ] || \
  fail 'ZIP root contents changed when adding the DMG layout'
[ ! -e "$ZIP_ROOT/.background" ] || fail 'DMG background leaked into the ZIP'
[ ! -e "$ZIP_ROOT/.DS_Store" ] || fail 'DMG Finder metadata leaked into the ZIP'
[ ! -e "$ZIP_ROOT/应用程序" ] || fail 'Applications link leaked into the ZIP'
[ ! -e "$ZIP_ROOT/使用说明与许可" ] || fail 'DMG info folder leaked into the ZIP'

PRESERVED_DMG="$TMP/preserved-on-failure.dmg"
/usr/bin/printf 'known-good-existing-image\n' > "$PRESERVED_DMG"
/usr/bin/shlock -f "$LAYOUT_LOCK" -p "$$" || fail 'could not acquire the test layout lock'
TEST_LOCK_HELD="true"
if "$ROOT/scripts/package-macos-app.sh" "$APP" "$PRESERVED_DMG" "$TEST_VOLUME_NAME" \
  > "$TMP/locked-build.out" 2>&1; then
  fail 'DMG packaging unexpectedly ignored the active layout lock'
fi
/usr/bin/grep -F -q 'Another Paletide DMG layout build is already running.' \
  "$TMP/locked-build.out" || fail 'lock failure did not explain how to recover'
[ "$(/bin/cat "$PRESERVED_DMG")" = "known-good-existing-image" ] || \
  fail 'a failed DMG build deleted or replaced the previous output'
/bin/rm -f "$LAYOUT_LOCK"
TEST_LOCK_HELD="false"

"$ROOT/scripts/package-macos-app.sh" "$APP" "$DMG" "$TEST_VOLUME_NAME" >/dev/null
/usr/bin/hdiutil verify -quiet "$DMG"
/usr/bin/hdiutil imageinfo "$DMG" > "$TMP/dmg-imageinfo.txt"
/usr/bin/grep -F -q 'Format: UDZO' "$TMP/dmg-imageinfo.txt" || \
  fail 'final DMG is not UDZO compressed'

/bin/mkdir -p "$DMG_MOUNT"
/usr/bin/hdiutil attach -quiet -readonly -nobrowse -mountpoint "$DMG_MOUNT" "$DMG"
DMG_ATTACHED="true"

EXPECTED_DMG="$(
  /usr/bin/printf '%s\n' 'Paletide.app' '使用说明与许可' '应用程序' | \
    LC_ALL=C /usr/bin/sort
)"
[ "$(visible_items "$DMG_MOUNT")" = "$EXPECTED_DMG" ] || \
  fail 'DMG does not expose exactly the three guided install entries'
[ -L "$DMG_MOUNT/应用程序" ] || fail 'Applications entry is not a symbolic link'
[ "$(/usr/bin/readlink "$DMG_MOUNT/应用程序")" = "/Applications" ] || \
  fail 'Applications link has the wrong target'
[ -f "$DMG_MOUNT/.DS_Store" ] || fail 'Finder layout metadata is missing'
/usr/bin/cmp -s \
  "$DMG_MOUNT/.background/dmg-background.png" \
  "$ROOT/assets/dmg-background.png" || fail 'DMG background does not match the reviewed asset'

EXPECTED_INFO="$(
  /usr/bin/printf '%s\n' \
    'ASSET_MANIFEST.json' \
    'ASSET_LICENSES.md' \
    'THIRD_PARTY_NOTICES.md' \
    'references' \
    '使用说明.txt' \
    '隐私与本地处理.md' | LC_ALL=C /usr/bin/sort
)"
[ "$(visible_items "$DMG_MOUNT/使用说明与许可")" = "$EXPECTED_INFO" ] || \
  fail 'DMG info folder is incomplete'
"$NODE" "$ROOT/tests/packaged-assets-check.mjs" \
  "$DMG_MOUNT/Paletide.app/Contents/Resources/engine" \
  "$DMG_MOUNT/使用说明与许可" >/dev/null

DISK_INFO="$TMP/disk-info.plist"
/usr/sbin/diskutil info -plist "$DMG_MOUNT" > "$DISK_INFO"
[ "$(/usr/bin/plutil -extract VolumeName raw -o - "$DISK_INFO")" = "$TEST_VOLUME_NAME" ] || \
  fail 'DMG volume name does not match the isolated test volume'

/usr/bin/hdiutil detach "$DMG_MOUNT" -quiet
DMG_ATTACHED="false"

printf 'PASS: macOS ZIP compatibility and guided DMG layout.\n'
