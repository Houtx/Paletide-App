#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
APP="${1:-}"
OUTPUT="${2:-}"
TMP="$(/usr/bin/mktemp -d /tmp/paletide-package.XXXXXX)"
STAGE="$TMP/Paletide"
MOUNT_POINT=""
ATTACHED_MOUNT=""
DEVICE=""
PARTIAL=""
LAYOUT_LOCK="/tmp/com.feiaway.paletide-dmg-layout.lock"
DMG_ATTACHED="false"
LOCK_HELD="false"

detach_dmg() {
  local attempt
  for attempt in 1 2 3; do
    if /usr/bin/hdiutil detach "$DEVICE" -quiet >/dev/null 2>&1; then
      DMG_ATTACHED="false"
      return 0
    fi
    /bin/sleep 1
  done
  return 1
}

cleanup() {
  if [ "$DMG_ATTACHED" = "true" ]; then
    if [ -n "$DEVICE" ]; then
      /usr/bin/hdiutil detach "$DEVICE" -force -quiet >/dev/null 2>&1 || true
    elif [ -n "$MOUNT_POINT" ]; then
      /usr/bin/hdiutil detach "$MOUNT_POINT" -force -quiet >/dev/null 2>&1 || true
    fi
  fi
  if [ -n "$PARTIAL" ]; then
    /bin/rm -f "$PARTIAL"
  fi
  if [ "$LOCK_HELD" = "true" ]; then
    /bin/rm -f "$LAYOUT_LOCK"
  fi
  /bin/rm -rf "$TMP"
}
trap cleanup EXIT

[ -d "$APP/Contents" ] || { printf 'App bundle not found: %s\n' "$APP" >&2; exit 1; }
[ -n "$OUTPUT" ] || { printf 'Usage: package-macos-app.sh <app> <output.zip|output.dmg> [volume-name]\n' >&2; exit 1; }

/bin/mkdir -p "$STAGE" "$(/usr/bin/dirname "$OUTPUT")"
/usr/bin/ditto "$APP" "$STAGE/Paletide.app"
/bin/cp "$ROOT/app/使用说明.txt" "$STAGE/使用说明.txt"
/bin/cp "$ROOT/PRIVACY.md" "$STAGE/隐私与本地处理.md"
/bin/cp "$ROOT/ASSET_LICENSES.md" "$ROOT/THIRD_PARTY_NOTICES.md" "$STAGE/"

case "$OUTPUT" in
  *.zip)
    /bin/rm -f "$OUTPUT"
    COPYFILE_DISABLE=1 /usr/bin/ditto -c -k --keepParent --norsrc --noextattr "$STAGE" "$OUTPUT"
    ;;
  *.dmg)
    INFO_DIR="$STAGE/使用说明与许可"
    INFO_REFERENCES_DIR="$INFO_DIR/references"
    BACKGROUND_DIR="$STAGE/.background"
    BACKGROUND="$ROOT/assets/dmg-background.png"
    LAYOUT_SCRIPT="$ROOT/scripts/layout-dmg.applescript"
    VOLUME_NAME="${3:-Paletide Installer}"
    case "$VOLUME_NAME" in
      ""|*/*|*:*) printf 'Invalid DMG volume name: %s\n' "$VOLUME_NAME" >&2; exit 1 ;;
    esac
    [ "${#VOLUME_NAME}" -le 27 ] || {
      printf 'DMG volume name must not exceed 27 characters: %s\n' "$VOLUME_NAME" >&2
      exit 1
    }
    MOUNT_POINT="/Volumes/$VOLUME_NAME"
    WRITABLE_DMG="$TMP/Paletide-writable.dmg"
    PARTIAL="$OUTPUT.partial.$$.dmg"
    /bin/rm -f "$PARTIAL"

    [ -f "$BACKGROUND" ] || { printf 'DMG background is missing: %s\n' "$BACKGROUND" >&2; exit 1; }
    [ -f "$LAYOUT_SCRIPT" ] || { printf 'DMG layout script is missing: %s\n' "$LAYOUT_SCRIPT" >&2; exit 1; }
    if ! /usr/bin/shlock -f "$LAYOUT_LOCK" -p "$$"; then
      printf 'Another Paletide DMG layout build is already running.\n' >&2
      exit 1
    fi
    LOCK_HELD="true"
    [ ! -e "$MOUNT_POINT" ] || {
      printf 'A volume named "%s" is already mounted. Eject it before building.\n' \
        "$VOLUME_NAME" >&2
      exit 1
    }

    /bin/mkdir -p "$INFO_REFERENCES_DIR" "$BACKGROUND_DIR"
    /bin/mv "$STAGE/使用说明.txt" "$STAGE/隐私与本地处理.md" \
      "$STAGE/ASSET_LICENSES.md" "$STAGE/THIRD_PARTY_NOTICES.md" "$INFO_DIR/"
    /bin/cp "$ROOT/ASSET_MANIFEST.json" "$INFO_DIR/ASSET_MANIFEST.json"
    /bin/cp \
      "$ROOT/references/asset-provenance.md" \
      "$INFO_REFERENCES_DIR/asset-provenance.md"
    /bin/ln -s /Applications "$STAGE/应用程序"
    /bin/cp "$BACKGROUND" "$BACKGROUND_DIR/dmg-background.png"

    /usr/bin/hdiutil create -quiet -fs HFS+ -format UDRW \
      -volname "$VOLUME_NAME" -srcfolder "$STAGE" "$WRITABLE_DMG"
    ATTACH_OUTPUT="$(
      /usr/bin/hdiutil attach -readwrite -noverify -noautoopen "$WRITABLE_DMG"
    )"
    DMG_ATTACHED="true"
    DEVICE="$(
      /usr/bin/printf '%s\n' "$ATTACH_OUTPUT" | \
        /usr/bin/awk '/^\/dev\/disk/ { print $1; exit }'
    )"
    ATTACHED_MOUNT="$(
      /usr/bin/printf '%s\n' "$ATTACH_OUTPUT" | /usr/bin/awk -F '\t' '
        $NF ~ /^[[:space:]]*\// {
          mountPoint = $NF
          sub(/^[[:space:]]+/, "", mountPoint)
          sub(/[[:space:]]+$/, "", mountPoint)
          print mountPoint
          exit
        }
      '
    )"
    [ -n "$DEVICE" ] || { printf 'Could not identify the mounted DMG device.\n' >&2; exit 1; }
    [ "$ATTACHED_MOUNT" = "$MOUNT_POINT" ] && [ -d "$MOUNT_POINT" ] || {
      printf 'DMG mounted at an unexpected path; refusing to edit another volume.\n' >&2
      exit 1
    }

    /usr/bin/osascript "$LAYOUT_SCRIPT" "$VOLUME_NAME"
    [ -f "$MOUNT_POINT/.DS_Store" ] || {
      printf 'Finder did not save the DMG layout. No image was published.\n' >&2
      exit 1
    }
    /bin/sync
    detach_dmg || { printf 'Could not safely detach the writable DMG.\n' >&2; exit 1; }
    /usr/bin/hdiutil convert -quiet "$WRITABLE_DMG" -format UDZO \
      -imagekey zlib-level=9 -o "$PARTIAL"
    /usr/bin/hdiutil verify -quiet "$PARTIAL"
    /bin/mv "$PARTIAL" "$OUTPUT"
    PARTIAL=""
    ;;
  *)
    printf 'Output must end in .zip or .dmg: %s\n' "$OUTPUT" >&2
    exit 1
    ;;
esac

SHA256="$(/usr/bin/shasum -a 256 "$OUTPUT" | /usr/bin/awk '{print $1}')"
printf 'Created %s\nSHA-256 %s\n' "$OUTPUT" "$SHA256"
