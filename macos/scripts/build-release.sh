#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
VERSION="$(/usr/bin/tr -d '[:space:]' < "$ROOT/VERSION")"
DISTRIBUTION="${DISTRIBUTION:-0}"
NOTARY_TIMEOUT="${NOTARY_TIMEOUT:-30m}"
TMP="$(/usr/bin/mktemp -d /tmp/paletide-release.XXXXXX)"
APP="$TMP/Paletide.app"
ARTIFACTS="$TMP/artifacts"
trap '/bin/rm -rf "$TMP"' EXIT

fail() {
  printf 'ERROR: %s\n' "$1" >&2
  exit 1
}

case "$DISTRIBUTION" in
  0)
    BUILD_CHANNEL="local-test"
    FILE_SUFFIX="-local-test-not-for-distribution"
    printf '%s\n' \
      'LOCAL TEST ONLY: this build is not notarized and must not be distributed.' >&2
    ;;
  1)
    BUILD_CHANNEL="distribution"
    FILE_SUFFIX=""
    [ -n "${CODE_SIGN_IDENTITY:-}" ] || \
      fail 'DISTRIBUTION=1 requires CODE_SIGN_IDENTITY.'
    [ -n "${NOTARY_PROFILE:-}" ] || \
      fail 'DISTRIBUTION=1 requires NOTARY_PROFILE.'

    IDENTITIES="$(/usr/bin/security find-identity -v -p codesigning 2>&1 || true)"
    if ! printf '%s\n' "$IDENTITIES" \
      | /usr/bin/grep -F -- "$CODE_SIGN_IDENTITY" \
      | /usr/bin/grep -F -q 'Developer ID Application:'; then
      printf '%s\n' "$IDENTITIES" >&2
      fail 'CODE_SIGN_IDENTITY must select a valid Developer ID Application identity.'
    fi
    /usr/bin/xcrun --find notarytool >/dev/null || fail 'notarytool is unavailable.'
    /usr/bin/xcrun --find stapler >/dev/null || fail 'stapler is unavailable.'
    [ -x /usr/sbin/spctl ] || fail 'Gatekeeper verification tool spctl is unavailable.'
    ;;
  *)
    fail 'DISTRIBUTION must be 0 or 1.'
    ;;
esac

if [ "$DISTRIBUTION" = "1" ] && [ "${1:-}" = "--skip-tests" ]; then
  fail 'DISTRIBUTION=1 cannot skip the release test suite.'
fi

RELEASE_DIR="$ROOT/release/v$VERSION/$BUILD_CHANNEL"
ZIP_NAME="paletide-macos-v$VERSION$FILE_SUFFIX.zip"
DMG_NAME="paletide-macos-v$VERSION$FILE_SUFFIX.dmg"
ZIP="$ARTIFACTS/$ZIP_NAME"
DMG="$ARTIFACTS/$DMG_NAME"

notarize_and_require_acceptance() {
  local artifact="$1"
  local label="$2"
  local receipt="$TMP/notary-$label.plist"
  local status
  local submission_id

  printf 'Submitting %s for notarization...\n' "$label"
  if ! /usr/bin/xcrun notarytool submit "$artifact" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait \
    --timeout "$NOTARY_TIMEOUT" \
    --output-format plist > "$receipt"; then
    [ ! -s "$receipt" ] || /usr/bin/plutil -p "$receipt" >&2
    fail "Notarization submission failed for $label."
  fi

  status="$(/usr/bin/plutil -extract status raw -o - "$receipt" 2>/dev/null || true)"
  submission_id="$(/usr/bin/plutil -extract id raw -o - "$receipt" 2>/dev/null || true)"
  [ "$status" = "Accepted" ] || {
    /usr/bin/plutil -p "$receipt" >&2 || true
    fail "Apple did not accept the $label notarization submission."
  }
  printf 'Notarization accepted for %s (submission %s).\n' \
    "$label" "${submission_id:-unknown}"
}

require_developer_id_signature() {
  local artifact="$1"
  local label="$2"
  local signature_info

  signature_info="$(/usr/bin/codesign --display --verbose=4 "$artifact" 2>&1)" || \
    fail "$label does not have a readable code signature."
  printf '%s\n' "$signature_info" \
    | /usr/bin/grep -F -q 'Authority=Developer ID Application:' || {
      printf '%s\n' "$signature_info" >&2
      fail "$label is not signed with Developer ID Application."
    }
}

require_hardened_runtime() {
  local artifact="$1"
  local signature_info

  signature_info="$(/usr/bin/codesign --display --verbose=4 "$artifact" 2>&1)" || \
    fail 'Application bundle does not have a readable code signature.'
  printf '%s\n' "$signature_info" \
    | /usr/bin/grep -E -q '^flags=.*\(.*runtime.*\)' || {
      printf '%s\n' "$signature_info" >&2
      fail 'Application bundle signature does not enable hardened runtime.'
    }
}

if [ "${1:-}" != "--skip-tests" ]; then "$ROOT/tests/run-tests.sh"; fi

/bin/mkdir -p "$ARTIFACTS"
"$ROOT/scripts/build-macos-app.sh" "$APP"

if [ "$DISTRIBUTION" = "1" ]; then
  # Re-sign with the verb before its options. Newer codesign versions silently
  # ignore --options when it appears before --sign.
  /usr/bin/codesign --force --deep --sign "$CODE_SIGN_IDENTITY" \
    --options runtime \
    --timestamp \
    --entitlements "$ROOT/app/Paletide.entitlements" \
    "$APP"
  /usr/bin/codesign --verify --deep --strict --verbose=2 "$APP"
  require_developer_id_signature "$APP" 'Application bundle'
  require_hardened_runtime "$APP"

  APP_SUBMISSION="$TMP/Paletide-notarization.zip"
  COPYFILE_DISABLE=1 /usr/bin/ditto -c -k --keepParent --norsrc --noextattr \
    "$APP" "$APP_SUBMISSION"
  notarize_and_require_acceptance "$APP_SUBMISSION" app
  /usr/bin/xcrun stapler staple --verbose "$APP"
  /usr/bin/xcrun stapler validate --verbose "$APP"
  /usr/sbin/spctl --assess --type execute --verbose=4 "$APP"
fi

"$ROOT/scripts/package-macos-app.sh" "$APP" "$ZIP"
"$ROOT/scripts/package-macos-app.sh" "$APP" "$DMG"

if [ "$DISTRIBUTION" = "1" ]; then
  /usr/bin/codesign --force --sign "$CODE_SIGN_IDENTITY" --timestamp "$DMG"
  /usr/bin/codesign --verify --strict --verbose=2 "$DMG"
  require_developer_id_signature "$DMG" 'Disk image'
  notarize_and_require_acceptance "$DMG" dmg
  /usr/bin/xcrun stapler staple --verbose "$DMG"
  /usr/bin/xcrun stapler validate --verbose "$DMG"
  /usr/sbin/spctl --assess --type open \
    --context context:primary-signature --verbose=4 "$DMG"
fi

(
  cd "$ARTIFACTS"
  /usr/bin/shasum -a 256 "$ZIP_NAME" "$DMG_NAME"
) > "$ARTIFACTS/SHA256SUMS.txt"

# Every version and channel owns its directory, so older release files can
# never be picked up by this build's checksum manifest.
/bin/mkdir -p "$RELEASE_DIR"
/bin/rm -f "$RELEASE_DIR/$ZIP_NAME" "$RELEASE_DIR/$DMG_NAME" \
  "$RELEASE_DIR/SHA256SUMS.txt"
/usr/bin/ditto "$ZIP" "$RELEASE_DIR/$ZIP_NAME"
/usr/bin/ditto "$DMG" "$RELEASE_DIR/$DMG_NAME"
/bin/cp "$ARTIFACTS/SHA256SUMS.txt" "$RELEASE_DIR/SHA256SUMS.txt"

if [ "$DISTRIBUTION" = "1" ]; then
  printf 'Notarized distribution release %s is ready in %s\n' \
    "$VERSION" "$RELEASE_DIR"
else
  printf 'Local test build %s is ready in %s (NOT FOR DISTRIBUTION)\n' \
    "$VERSION" "$RELEASE_DIR"
fi
