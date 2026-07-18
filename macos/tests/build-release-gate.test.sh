#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
TMP="$(/usr/bin/mktemp -d /tmp/codex-dream-skin-release-test.XXXXXX)"
FIXTURE="$TMP/project"
TOOLS="$TMP/tools"
LOG="$TMP/tools.log"
trap '/bin/rm -rf "$TMP"' EXIT

fail() {
  printf 'build-release gate test failed: %s\n' "$1" >&2
  exit 1
}

expect_failure() {
  local label="$1"
  local expected="$2"
  shift 2
  if "$@" > "$TMP/$label.out" 2>&1; then
    fail "$label unexpectedly succeeded"
  fi
  /usr/bin/grep -F -q "$expected" "$TMP/$label.out" || {
    /bin/cat "$TMP/$label.out" >&2
    fail "$label did not report the expected error"
  }
}

/bin/mkdir -p "$FIXTURE/scripts" "$FIXTURE/tests" "$TOOLS"
/bin/cp "$ROOT/scripts/build-release.sh" "$FIXTURE/scripts/build-release.sh"
/bin/cp "$ROOT/scripts/build-client-release.sh" "$FIXTURE/scripts/build-client-release.sh"
/usr/bin/printf '9.9.9\n' > "$FIXTURE/VERSION"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  '/usr/bin/printf "release-tests\n" >> "$TEST_LOG"' \
  > "$FIXTURE/tests/run-tests.sh"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  '/bin/mkdir -p "$1/Contents"' \
  '/usr/bin/printf "fixture app\n" > "$1/Contents/Info.plist"' \
  '/usr/bin/printf "build-app\n" >> "$TEST_LOG"' \
  > "$FIXTURE/scripts/build-macos-app.sh"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  'output="$2"' \
  '/bin/mkdir -p "$(/usr/bin/dirname "$output")"' \
  '/usr/bin/printf "fixture artifact: %s\n" "$(/usr/bin/basename "$output")" > "$output"' \
  '/usr/bin/printf "package %s\n" "$(/usr/bin/basename "$output")" >> "$TEST_LOG"' \
  > "$FIXTURE/scripts/package-macos-app.sh"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  '/usr/bin/printf "security %s\n" "$*" >> "$TEST_LOG"' \
  '/usr/bin/printf "%s\n" "  1) ABCDEF123456 \"Developer ID Application: Test Publisher (TEAMID1234)\""' \
  > "$TOOLS/security"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  '/usr/bin/printf "codesign %s\n" "$*" >> "$TEST_LOG"' \
  'case " $* " in' \
  '  *" --display "*)' \
  '    /usr/bin/printf "%s\n" "Authority=Developer ID Application: Test Publisher (TEAMID1234)" "flags=0x10000(runtime)" >&2' \
  '    ;;' \
  'esac' \
  > "$TOOLS/codesign"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  '/usr/bin/printf "xcrun %s\n" "$*" >> "$TEST_LOG"' \
  'case "${1:-}" in' \
  '  --find)' \
  '    /usr/bin/printf "/fixture/%s\n" "${2:-tool}"' \
  '    ;;' \
  '  notarytool)' \
  '    status="${FAKE_NOTARY_STATUS:-Accepted}"' \
  '    /usr/bin/printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"' \
  '    /usr/bin/printf "%s\n" "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">"' \
  '    /usr/bin/printf "%s\n" "<plist version=\"1.0\"><dict><key>id</key><string>fixture-id</string><key>status</key><string>$status</string></dict></plist>"' \
  '    ;;' \
  '  stapler)' \
  '    ;;' \
  '  *)' \
  '    exit 64' \
  '    ;;' \
  'esac' \
  > "$TOOLS/xcrun"

/usr/bin/printf '%s\n' \
  '#!/bin/bash' \
  'set -euo pipefail' \
  '/usr/bin/printf "spctl %s\n" "$*" >> "$TEST_LOG"' \
  > "$TOOLS/spctl"

/bin/chmod +x "$FIXTURE/scripts/"*.sh "$FIXTURE/tests/run-tests.sh" "$TOOLS/"*

# Rewrite only the temporary fixture so the complete distribution flow can be
# exercised without a real certificate, Keychain profile, or network call.
/usr/bin/sed \
  -e "s#/usr/bin/security#$TOOLS/security#g" \
  -e "s#/usr/bin/codesign#$TOOLS/codesign#g" \
  -e "s#/usr/bin/xcrun#$TOOLS/xcrun#g" \
  -e "s#/usr/sbin/spctl#$TOOLS/spctl#g" \
  "$FIXTURE/scripts/build-release.sh" > "$TMP/build-release.fixture.sh"
/bin/mv "$TMP/build-release.fixture.sh" "$FIXTURE/scripts/build-release.sh"
/bin/chmod +x "$FIXTURE/scripts/build-release.sh"

export TEST_LOG="$LOG"
: > "$LOG"

expect_failure invalid-mode 'DISTRIBUTION must be 0 or 1.' \
  /usr/bin/env DISTRIBUTION=yes "$FIXTURE/scripts/build-release.sh" --skip-tests
expect_failure missing-identity 'requires CODE_SIGN_IDENTITY' \
  /usr/bin/env -u CODE_SIGN_IDENTITY -u NOTARY_PROFILE DISTRIBUTION=1 \
    "$FIXTURE/scripts/build-release.sh" --skip-tests
expect_failure missing-profile 'requires NOTARY_PROFILE' \
  /usr/bin/env -u NOTARY_PROFILE DISTRIBUTION=1 \
    CODE_SIGN_IDENTITY='Developer ID Application: Test Publisher (TEAMID1234)' \
    "$FIXTURE/scripts/build-release.sh" --skip-tests
expect_failure formal-skip-tests 'cannot skip the release test suite' \
  /usr/bin/env DISTRIBUTION=1 \
    CODE_SIGN_IDENTITY='Developer ID Application: Test Publisher (TEAMID1234)' \
    NOTARY_PROFILE=fixture-profile \
    "$FIXTURE/scripts/build-release.sh" --skip-tests

# Default builds are isolated, visibly labeled local-only, and checksum only
# the two current artifacts even when an old package exists at release root.
/bin/mkdir -p "$FIXTURE/release"
: > "$FIXTURE/release/codex-dream-skin-macos-v1.3.1.zip"
/usr/bin/env -u DISTRIBUTION -u CODE_SIGN_IDENTITY -u NOTARY_PROFILE \
  "$FIXTURE/scripts/build-release.sh" --skip-tests \
  > "$TMP/local.out" 2>&1
LOCAL_DIR="$FIXTURE/release/v9.9.9/local-test"
LOCAL_STEM='paletide-macos-v9.9.9-local-test-not-for-distribution'
[ -f "$LOCAL_DIR/$LOCAL_STEM.zip" ] || fail 'local ZIP was not clearly labeled'
[ -f "$LOCAL_DIR/$LOCAL_STEM.dmg" ] || fail 'local DMG was not clearly labeled'
[ "$(/usr/bin/wc -l < "$LOCAL_DIR/SHA256SUMS.txt" | /usr/bin/tr -d ' ')" -eq 2 ] || \
  fail 'local checksum manifest does not contain exactly two artifacts'
/usr/bin/grep -F -q "$LOCAL_STEM.zip" "$LOCAL_DIR/SHA256SUMS.txt"
/usr/bin/grep -F -q "$LOCAL_STEM.dmg" "$LOCAL_DIR/SHA256SUMS.txt"
if /usr/bin/grep -F -q '1.3.1' "$LOCAL_DIR/SHA256SUMS.txt"; then
  fail 'old release artifact leaked into the new checksum manifest'
fi
/usr/bin/grep -F -q 'NOT FOR DISTRIBUTION' "$TMP/local.out"

# A rejected Apple response is fatal and must not publish a distribution dir.
expect_failure rejected-notary 'Apple did not accept the app notarization submission.' \
  /usr/bin/env DISTRIBUTION=1 FAKE_NOTARY_STATUS=Invalid \
    CODE_SIGN_IDENTITY='Developer ID Application: Test Publisher (TEAMID1234)' \
    NOTARY_PROFILE=fixture-profile \
    "$FIXTURE/scripts/build-release.sh"
[ ! -e "$FIXTURE/release/v9.9.9/distribution" ] || \
  fail 'a rejected notarization published distribution artifacts'

# An accepted formal build must cover app and DMG notarization, stapling, and
# Gatekeeper assessment, and must sign the DMG after packaging it.
: > "$LOG"
/usr/bin/env DISTRIBUTION=1 FAKE_NOTARY_STATUS=Accepted \
  CODE_SIGN_IDENTITY='Developer ID Application: Test Publisher (TEAMID1234)' \
  NOTARY_PROFILE=fixture-profile \
  "$FIXTURE/scripts/build-release.sh" \
  > "$TMP/distribution.out" 2>&1
DIST_DIR="$FIXTURE/release/v9.9.9/distribution"
[ -f "$DIST_DIR/paletide-macos-v9.9.9.zip" ] || fail 'distribution ZIP is missing'
[ -f "$DIST_DIR/paletide-macos-v9.9.9.dmg" ] || fail 'distribution DMG is missing'
[ "$(/usr/bin/grep -c '^xcrun notarytool submit ' "$LOG")" -eq 2 ] || \
  fail 'app and DMG were not both submitted for notarization'
[ "$(/usr/bin/grep -c '^xcrun stapler staple ' "$LOG")" -eq 2 ] || \
  fail 'app and DMG were not both stapled'
[ "$(/usr/bin/grep -c '^xcrun stapler validate ' "$LOG")" -eq 2 ] || \
  fail 'app and DMG stapled tickets were not both validated'
/usr/bin/grep -F -q 'codesign --force --deep --sign' "$LOG"
/usr/bin/grep -F -q -- '--options runtime --timestamp --entitlements' "$LOG"
/usr/bin/grep -F -q 'codesign --force --sign' "$LOG"
/usr/bin/grep -F -q 'spctl --assess --type execute' "$LOG"
/usr/bin/grep -F -q 'spctl --assess --type open' "$LOG"

# The convenience wrapper must not create an ambiguously named ad-hoc customer
# package. Normal customer names are allowed only when the formal gate runs.
expect_failure ambiguous-client-name 'must contain local-test-not-for-distribution' \
  /usr/bin/env -u DISTRIBUTION -u CODE_SIGN_IDENTITY -u NOTARY_PROFILE \
    "$FIXTURE/scripts/build-client-release.sh" "$TMP/Customer Build.dmg"
/usr/bin/env HOME="$TMP/home" DISTRIBUTION=0 \
  "$FIXTURE/scripts/build-client-release.sh" \
  > "$TMP/client-local.out" 2>&1
[ -f "$TMP/home/Desktop/paletide-macos-v9.9.9-local-test-not-for-distribution.dmg" ] || \
  fail 'client wrapper default local artifact is not clearly labeled'

: > "$LOG"
/usr/bin/env DISTRIBUTION=1 FAKE_NOTARY_STATUS=Accepted \
  CODE_SIGN_IDENTITY='Developer ID Application: Test Publisher (TEAMID1234)' \
  NOTARY_PROFILE=fixture-profile \
  "$FIXTURE/scripts/build-client-release.sh" "$TMP/Customer Build.dmg" \
  > "$TMP/client-distribution.out" 2>&1
[ -f "$TMP/Customer Build.dmg" ] || \
  fail 'formal client wrapper did not copy the notarized artifact'
[ "$(/usr/bin/grep -c '^xcrun notarytool submit ' "$LOG")" -eq 2 ] || \
  fail 'formal client wrapper bypassed the notarization gate'

printf 'PASS: macOS local and notarized distribution release gates.\n'
