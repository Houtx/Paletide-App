#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
APP="${1:-}"
OUTPUT="${2:-}"
TMP="$(/usr/bin/mktemp -d /tmp/paletide-package.XXXXXX)"
STAGE="$TMP/Paletide"
trap '/bin/rm -rf "$TMP"' EXIT

[ -d "$APP/Contents" ] || { printf 'App bundle not found: %s\n' "$APP" >&2; exit 1; }
[ -n "$OUTPUT" ] || { printf 'Usage: package-macos-app.sh <app> <output.zip|output.dmg>\n' >&2; exit 1; }

/bin/mkdir -p "$STAGE" "$(/usr/bin/dirname "$OUTPUT")"
/usr/bin/ditto "$APP" "$STAGE/Paletide.app"
/bin/cp "$ROOT/app/使用说明.txt" "$STAGE/使用说明.txt"
/bin/cp "$ROOT/PRIVACY.md" "$STAGE/隐私与本地处理.md"
/bin/cp "$ROOT/ASSET_LICENSES.md" "$ROOT/THIRD_PARTY_NOTICES.md" "$STAGE/"
/bin/rm -f "$OUTPUT"

case "$OUTPUT" in
  *.zip)
    COPYFILE_DISABLE=1 /usr/bin/ditto -c -k --keepParent --norsrc --noextattr "$STAGE" "$OUTPUT"
    ;;
  *.dmg)
    /bin/ln -s /Applications "$STAGE/应用程序"
    /usr/bin/hdiutil create -quiet -fs HFS+ -volname "Paletide" -srcfolder "$STAGE" "$OUTPUT"
    ;;
  *)
    printf 'Output must end in .zip or .dmg: %s\n' "$OUTPUT" >&2
    exit 1
    ;;
esac

SHA256="$(/usr/bin/shasum -a 256 "$OUTPUT" | /usr/bin/awk '{print $1}')"
printf 'Created %s\nSHA-256 %s\n' "$OUTPUT" "$SHA256"
