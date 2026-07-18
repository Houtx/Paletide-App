#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
VERSION="$(/usr/bin/tr -d '[:space:]' < "$ROOT/VERSION")"
DISTRIBUTION="${DISTRIBUTION:-0}"

fail() {
  printf 'ERROR: %s\n' "$1" >&2
  exit 1
}

case "$DISTRIBUTION" in
  0)
    OUTPUT="${1:-$HOME/Desktop/paletide-macos-v$VERSION-local-test-not-for-distribution.dmg}"
    BUILD_CHANNEL="local-test"
    SOURCE_SUFFIX="-local-test-not-for-distribution"
    case "$(/usr/bin/basename "$OUTPUT")" in
      *local-test-not-for-distribution*) ;;
      *)
        fail 'Local output filename must contain local-test-not-for-distribution.'
        ;;
    esac
    ;;
  1)
    OUTPUT="${1:-$HOME/Desktop/paletide-macos-v$VERSION.dmg}"
    BUILD_CHANNEL="distribution"
    SOURCE_SUFFIX=""
    ;;
  *)
    fail 'DISTRIBUTION must be 0 or 1.'
    ;;
esac

case "$OUTPUT" in
  *.zip) EXTENSION="zip" ;;
  *.dmg) EXTENSION="dmg" ;;
  *) fail "Output must end in .zip or .dmg: $OUTPUT" ;;
esac

DISTRIBUTION="$DISTRIBUTION" "$ROOT/scripts/build-release.sh"
SOURCE="$ROOT/release/v$VERSION/$BUILD_CHANNEL/paletide-macos-v$VERSION$SOURCE_SUFFIX.$EXTENSION"
[ -f "$SOURCE" ] || fail "Expected release artifact is missing: $SOURCE"

/bin/mkdir -p "$(/usr/bin/dirname "$OUTPUT")"
if [ "$OUTPUT" != "$SOURCE" ]; then
  /bin/rm -f "$OUTPUT"
  /usr/bin/ditto "$SOURCE" "$OUTPUT"
fi

SHA256="$(/usr/bin/shasum -a 256 "$OUTPUT" | /usr/bin/awk '{print $1}')"
if [ "$DISTRIBUTION" = "1" ]; then
  printf 'Copied notarized customer artifact to %s\nSHA-256 %s\n' "$OUTPUT" "$SHA256"
else
  printf 'Copied local test artifact to %s (NOT FOR DISTRIBUTION)\nSHA-256 %s\n' \
    "$OUTPUT" "$SHA256"
fi
