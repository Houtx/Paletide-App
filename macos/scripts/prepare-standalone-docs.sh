#!/bin/bash

set -euo pipefail

[ "$#" -ge 1 ] && [ "$#" -le 2 ] || {
  printf 'Usage: %s <archive-root> [source-docs]\n' "$0" >&2
  exit 1
}

ARCHIVE_ROOT="$(cd "$1" && pwd -P)"
DOCS_SOURCE=""
if [ "$#" -eq 2 ]; then
  DOCS_SOURCE="$(cd "$2" && pwd -P)"
else
  SCRIPT_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
  for candidate in "$SCRIPT_ROOT/docs" "$SCRIPT_ROOT/../docs"; do
    if [ -f "$candidate/reference-background-prompt-guide.md" ]; then
      DOCS_SOURCE="$(cd "$candidate" && pwd -P)"
      break
    fi
  done
fi
[ -n "$DOCS_SOURCE" ] || {
  printf 'Could not locate the prompt documentation beside the macOS tree.\n' >&2
  exit 1
}

DOCS_TARGET="$ARCHIVE_ROOT/docs"
SOURCE_IMAGE="images/presets/romantic-rose-source.png"
for name in \
  reference-background-prompt-guide.md \
  reference-background-prompt-guide.en.md \
  background-generation-prompts.md; do
  [ -f "$DOCS_SOURCE/$name" ] || {
    printf 'Required prompt documentation is missing: %s\n' "$DOCS_SOURCE/$name" >&2
    exit 1
  }
done
[ -f "$DOCS_SOURCE/$SOURCE_IMAGE" ] || {
  printf 'Required commercial-safe source image is missing: %s\n' \
    "$DOCS_SOURCE/$SOURCE_IMAGE" >&2
  exit 1
}

# Stage this narrow payload before replacement so repeated in-place runs stay
# safe and stale or unreviewed images cannot survive an earlier archive build.
DOCS_STAGE="${DOCS_TARGET}.standalone.$$"
cleanup_stage() {
  /bin/rm -rf "$DOCS_STAGE"
}
trap cleanup_stage EXIT
/bin/rm -rf "$DOCS_STAGE"
/bin/mkdir -p "$DOCS_STAGE/images/presets"
/bin/cp "$DOCS_SOURCE/reference-background-prompt-guide.md" \
  "$DOCS_SOURCE/reference-background-prompt-guide.en.md" \
  "$DOCS_SOURCE/background-generation-prompts.md" \
  "$DOCS_STAGE/"
/bin/cp "$DOCS_SOURCE/$SOURCE_IMAGE" "$DOCS_STAGE/$SOURCE_IMAGE"

# Standalone archives flatten macos/ to their root. Preserve the compatibility
# preset ID while rewriting only its repository-root prefix.
for file in "$DOCS_STAGE"/*.md; do
  temporary="${file}.standalone"
  /usr/bin/sed -e 's#macos/presets/#presets/#g' "$file" > "$temporary"
  /bin/mv "$temporary" "$file"
done

for file in "$DOCS_STAGE"/*.md; do
  if /usr/bin/grep -F -q 'macos/presets/' "$file"; then
    printf 'Standalone prompt guide retains a repository-only preset path: %s\n' \
      "$file" >&2
    exit 1
  fi
done

[ "$(/usr/bin/find "$DOCS_STAGE" -type f | /usr/bin/wc -l | /usr/bin/tr -d ' ')" -eq 4 ] || {
  printf 'Standalone documentation contains an unexpected file.\n' >&2
  exit 1
}
/bin/rm -rf "$DOCS_TARGET"
/bin/mv "$DOCS_STAGE" "$DOCS_TARGET"
trap - EXIT
