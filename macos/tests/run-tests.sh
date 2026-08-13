#!/bin/bash

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
NODE="${NODE:-/Applications/ChatGPT.app/Contents/Resources/cua_node/bin/node}"
[ -x "$NODE" ] || { printf 'Codex bundled Node.js was not found: %s\n' "$NODE" >&2; exit 1; }

while IFS= read -r file; do /bin/bash -n "$file"; done < <(
  /usr/bin/find "$ROOT" -type f \( -name '*.sh' -o -name '*.command' \) \
    ! -path '*/release/*' -print
)
while IFS= read -r file; do "$NODE" --check "$file" >/dev/null; done < <(
  /usr/bin/find "$ROOT/scripts" "$ROOT/assets" "$ROOT/presets" -type f \( -name '*.mjs' -o -name '*.js' \) -print
)

"$ROOT/tests/build-release-gate.test.sh"

if /usr/bin/grep -R -n -E 'dream-skin-skin|DREAM_SKIN_SKIN|1\.0\.0-rc2' \
  "$ROOT/scripts" "$ROOT/assets" >/dev/null; then
  printf 'Legacy release-candidate identifiers remain in runtime files.\n' >&2
  exit 1
fi
if /usr/bin/grep -R -n -E '(writeFile|rename|copyFile|rm).*app\.asar' "$ROOT/scripts" >/dev/null; then
  printf 'A runtime script appears to mutate app.asar.\n' >&2
  exit 1
fi
if /usr/bin/grep -R -n --include='*.sh' -E '/usr/bin/python3|(^|[[:space:]])eval([[:space:]]|$)' \
  "$ROOT/scripts" "$ROOT/menubar" >/dev/null; then
  printf 'Runtime shell (scripts + menu bar) must parse JSON with bundled Node.js or plain shell, without python3 or eval.\n' >&2
  exit 1
fi
if /usr/bin/grep -R -n --include='*.sh' -E '/usr/bin/osascript[[:space:]]+-e[[:space:]]+"' \
  "$ROOT/scripts" "$ROOT/menubar" >/dev/null; then
  printf 'Dynamic AppleScript must be passed through argv, not interpolated into osascript -e.\n' >&2
  exit 1
fi
if ! /usr/bin/grep -F -q 'sfimage=paintpalette.fill' \
  "$ROOT/menubar/codex_dream_skin.10s.sh"; then
  printf 'SwiftBar menu title must retain the Paletide palette icon.\n' >&2
  exit 1
fi

# The designer needs a standalone resizable window. An attached SwiftUI sheet
# has no user resize affordance even when its backing NSWindow is marked resizable.
if /usr/bin/grep -F -q '.sheet(item: $model.pendingCompositionEditor)' \
  "$ROOT/app/Sources/Views.swift"; then
  printf 'The designer editor regressed to a non-resizable attached sheet.\n' >&2
  exit 1
fi
/usr/bin/grep -F -q \
  'Window("Paletide 设计师模式", id: PaletideWindowID.themeDesigner)' \
  "$ROOT/app/Sources/PaletideApp.swift"
/usr/bin/grep -F -q '.windowResizability(.contentMinSize)' \
  "$ROOT/app/Sources/PaletideApp.swift"
/usr/bin/grep -F -q 'openWindow(id: PaletideWindowID.themeDesigner)' \
  "$ROOT/app/Sources/Views.swift"
/usr/bin/grep -F -q \
  'window.standardWindowButton(.closeButton)?.isEnabled = allowsClosing' \
  "$ROOT/app/Sources/Views.swift"
/usr/bin/grep -F -q '.disabled(model.pendingCompositionEditor != nil)' \
  "$ROOT/app/Sources/Views.swift"

# Rotate each designer layer in its local coordinate space before placing its
# center on the canvas. Reversing these modifiers makes a layer orbit the canvas.
if ! /usr/bin/awk '
  /^private struct DesignerPlacedLayer: View/ { inside = 1; next }
  /^private struct DesignerLayerImage: View/ { inside = 0 }
  inside && /\.rotationEffect\(\.degrees\(geometry\.rotation\)\)/ { rotation = NR }
  inside && /\.position\(x: frame\.midX, y: frame\.midY\)/ { position = NR }
  END { exit !(rotation && position && rotation < position) }
' "$ROOT/app/Sources/ThemeDesignerViews.swift"; then
  printf 'Designer layers must rotate locally before canvas positioning.\n' >&2
  exit 1
fi

if /usr/bin/grep -n -E 'Codex Dream Skin|CODEX DREAM SKIN|DREAM SKIN ONLINE' \
  "$ROOT/app/Info.plist" \
  "$ROOT/app/Sources/PaletideApp.swift" \
  "$ROOT/app/Sources/Views.swift" \
  "$ROOT/app/Sources/EngineController.swift" \
  "$ROOT/app/使用说明.txt" \
  "$ROOT/assets/theme.json" \
  "$ROOT/presets"/preset-*/theme.json \
  "$ROOT/scripts/build-macos-app.sh" \
  "$ROOT/scripts/build-release.sh" \
  "$ROOT/scripts/build-client-release.sh" \
  "$ROOT/scripts/package-macos-app.sh" \
  "$ROOT/scripts/start-dream-skin-macos.sh" \
  "$ROOT/scripts/pause-dream-skin-macos.sh" \
  "$ROOT/scripts/status-dream-skin-macos.sh" \
  "$ROOT/scripts/doctor-macos.sh" \
  "$ROOT/scripts/apply-from-menubar-macos.sh" \
  "$ROOT/menubar/codex_dream_skin.10s.sh" >/dev/null; then
  printf 'A customer-visible surface still contains the pre-Paletide brand.\n' >&2
  exit 1
fi
if /usr/bin/grep -F -q 'DreamSkin-Diagnostics' "$ROOT/app/Sources/AppModel.swift"; then
  printf 'The diagnostic export filename still contains the pre-Paletide brand.\n' >&2
  exit 1
fi
if ! /usr/bin/grep -F -q 'flag: "wx"' "$ROOT/scripts/write-theme.mjs"; then
  printf 'Theme writes must create randomized temporary files exclusively.\n' >&2
  exit 1
fi

"$NODE" "$ROOT/scripts/injector.mjs" --check-payload >/dev/null
"$NODE" "$ROOT/scripts/verify-assets.mjs" "$ROOT"
"$ROOT/tests/package-macos-app.test.sh"
"$NODE" "$ROOT/tests/image-metadata.test.mjs"
"$NODE" "$ROOT/tests/bundled-presets.test.mjs"
"$NODE" "$ROOT/tests/injector-bootstrap.test.mjs"
"$NODE" "$ROOT/tests/renderer-inject.test.mjs"
"$NODE" "$ROOT/tests/theme-schema.test.mjs"
"$NODE" "$ROOT/tests/theme-stage.test.mjs"
"$NODE" "$ROOT/tests/theme-transaction-macos-check.mjs"
"$NODE" "$ROOT/tests/license-lease.test.mjs"
"$NODE" "$ROOT/tests/license-check.test.mjs"

# Every bundled preset must be a valid, injectable theme pack with a preset-* id.
for preset in "$ROOT"/presets/preset-*/; do
  [ -d "$preset" ] || continue
  PRESET_CHECK="$("$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$preset")"
  "$NODE" -e '
    const v = JSON.parse(process.argv[1]);
    if (!v.pass || !String(v.themeId).startsWith("preset-") || v.imageBytes < 1) process.exit(1);
  ' "$PRESET_CHECK"
done

TMP="$(/usr/bin/mktemp -d /tmp/codex-dream-skin-tests.XXXXXX)"
LICENSE_TEST_ROOT="$TMP/license-test-engine"
TEST_INJECTOR_JOB_LABEL="com.openai.codex-dream-skin-studio.tests.$$"
DUMMY_PID=""
STATUS_PID=""
WATCH_PID=""
cleanup_tests() {
  if [ -n "$DUMMY_PID" ]; then
    /bin/kill -TERM "$DUMMY_PID" 2>/dev/null || true
    wait "$DUMMY_PID" 2>/dev/null || true
  fi
  if [ -n "$STATUS_PID" ]; then
    /bin/kill -TERM "$STATUS_PID" 2>/dev/null || true
    wait "$STATUS_PID" 2>/dev/null || true
  fi
  if [ -n "$WATCH_PID" ]; then
    /bin/kill -TERM "$WATCH_PID" 2>/dev/null || true
    wait "$WATCH_PID" 2>/dev/null || true
  fi
  /bin/rm -rf "$TMP"
}
trap cleanup_tests EXIT

/bin/mkdir -p "$LICENSE_TEST_ROOT"
/usr/bin/ditto "$ROOT/scripts" "$LICENSE_TEST_ROOT/scripts"
/usr/bin/ditto "$ROOT/assets" "$LICENSE_TEST_ROOT/assets"
/usr/bin/ditto "$ROOT/presets" "$LICENSE_TEST_ROOT/presets"
/bin/cp "$ROOT/VERSION" "$LICENSE_TEST_ROOT/VERSION"
/usr/bin/printf 'process.exit(0);\n' > "$LICENSE_TEST_ROOT/scripts/license-check.mjs"

# Recovery and diagnostics must remain usable even if every license module is
# missing from an otherwise intact bundled engine.
RECOVERY_ENGINE="$TMP/recovery-engine"
/bin/mkdir -p "$RECOVERY_ENGINE/scripts"
/usr/bin/ditto "$ROOT/assets" "$RECOVERY_ENGINE/assets"
/bin/cp \
  "$ROOT/scripts/injector.mjs" \
  "$ROOT/scripts/image-metadata.mjs" \
  "$ROOT/scripts/theme-schema.mjs" \
  "$RECOVERY_ENGINE/scripts/"
"$NODE" "$RECOVERY_ENGINE/scripts/injector.mjs" --check-payload \
  --theme-dir "$ROOT/presets/preset-midnight-aurora" >/dev/null

# The production checker has no environment-controlled bypass. Existing shell
# behavior tests run an isolated engine copy whose checker is replaced inside
# the temporary fixture; a normal unlicensed home must still be rejected.
if /usr/bin/env HOME="$TMP/unlicensed-home" \
  "$NODE" "$ROOT/scripts/license-check.mjs" >/dev/null 2>&1; then
  printf 'license-check unexpectedly accepted an unlicensed home.\n' >&2
  exit 1
fi
if /usr/bin/grep -F -q 'ensure_node_runtime' \
  <(/usr/bin/sed -n '/^require_valid_license()/,/^}/p' "$ROOT/scripts/common-macos.sh"); then
  printf 'license gate still trusts the generic Node runtime resolver.\n' >&2
  exit 1
fi
for gated_script in \
  install-dream-skin-macos.sh start-dream-skin-macos.sh \
  switch-theme-macos.sh load-image-theme-macos.sh customize-theme-macos.sh; do
  /usr/bin/grep -F -q 'require_valid_license' "$ROOT/scripts/$gated_script"
done
for recovery_script in pause-dream-skin-macos.sh restore-dream-skin-macos.sh doctor-macos.sh; do
  if /usr/bin/grep -F -q 'require_valid_license' "$ROOT/scripts/$recovery_script"; then
    printf 'Recovery script is incorrectly license-gated: %s\n' "$recovery_script" >&2
    exit 1
  fi
done

# Pre-1.5 custom themes keep their files untouched, while exact legacy brand
# defaults are translated at runtime so reapplying one cannot revive the old
# product name inside Codex.
LEGACY_BRAND_THEME="$TMP/legacy-brand-theme"
/bin/mkdir -p "$LEGACY_BRAND_THEME"
/bin/cp "$ROOT/presets/preset-midnight-aurora/background.jpg" "$LEGACY_BRAND_THEME/background.jpg"
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"custom-legacy-brand","name":"Codex Dream Skin","brandSubtitle":"CODEX DREAM SKIN","statusText":"DREAM SKIN ONLINE","image":"background.jpg"}' \
  > "$LEGACY_BRAND_THEME/theme.json"
LEGACY_BRAND_CHECK="$("$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$LEGACY_BRAND_THEME")"
"$NODE" -e '
  const value = JSON.parse(process.argv[1]);
  if (value.themeName !== "Paletide" || value.brandSubtitle !== "PALETIDE"
    || value.statusText !== "PALETIDE ACTIVE") process.exit(1);
' "$LEGACY_BRAND_CHECK"
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"custom-owned-brand","name":"My Theme","brandSubtitle":"MY STUDIO","statusText":"READY","image":"background.jpg"}' \
  > "$LEGACY_BRAND_THEME/theme.json"
CUSTOM_BRAND_CHECK="$("$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$LEGACY_BRAND_THEME")"
"$NODE" -e '
  const value = JSON.parse(process.argv[1]);
  if (value.themeName !== "My Theme" || value.brandSubtitle !== "MY STUDIO"
    || value.statusText !== "READY") process.exit(1);
' "$CUSTOM_BRAND_CHECK"

# Standalone archives flatten macos/ to their root. Only the prompt guides and
# the reviewed Coral Flow source image may enter the customer documentation.
STANDALONE_ROOT="$TMP/standalone-root"
STANDALONE_DOCS="$TMP/standalone-source-docs"
/bin/mkdir -p "$STANDALONE_ROOT" \
  "$STANDALONE_DOCS/images/presets"
/usr/bin/printf '%s\n' \
  'macos/presets/preset-romantic-rose/ docs/images/presets/romantic-rose-source.png' \
  > "$STANDALONE_DOCS/reference-background-prompt-guide.md"
/bin/cp "$STANDALONE_DOCS/reference-background-prompt-guide.md" \
  "$STANDALONE_DOCS/reference-background-prompt-guide.en.md"
/bin/cp "$STANDALONE_DOCS/reference-background-prompt-guide.md" \
  "$STANDALONE_DOCS/background-generation-prompts.md"
: > "$STANDALONE_DOCS/images/presets/romantic-rose-source.png"
: > "$STANDALONE_DOCS/images/presets/unapproved-preview.jpg"
: > "$STANDALONE_DOCS/images/unapproved-art.png"
"$ROOT/scripts/prepare-standalone-docs.sh" "$STANDALONE_ROOT" "$STANDALONE_DOCS"
/usr/bin/grep -F -q 'presets/preset-romantic-rose/' \
  "$STANDALONE_ROOT/docs/reference-background-prompt-guide.md"
/usr/bin/grep -F -q 'docs/images/presets/romantic-rose-source.png' \
  "$STANDALONE_ROOT/docs/reference-background-prompt-guide.md"
[ -f "$STANDALONE_ROOT/docs/images/presets/romantic-rose-source.png" ]
[ ! -e "$STANDALONE_ROOT/docs/images/presets/unapproved-preview.jpg" ]
[ ! -e "$STANDALONE_ROOT/docs/images/unapproved-art.png" ]
[ "$(/usr/bin/find "$STANDALONE_ROOT/docs" -type f | /usr/bin/wc -l | /usr/bin/tr -d ' ')" -eq 4 ]

# A standalone studio can build another archive from its already-rewritten
# docs. Source discovery must stay inside that studio and URL rewriting must
# be idempotent.
STANDALONE_SOURCE="$TMP/standalone-source"
STANDALONE_REPACK="$TMP/standalone-repack"
/bin/mkdir -p "$STANDALONE_SOURCE/scripts" "$STANDALONE_REPACK"
/bin/cp "$ROOT/scripts/prepare-standalone-docs.sh" "$STANDALONE_SOURCE/scripts/"
/bin/cp -R "$STANDALONE_ROOT/docs" "$STANDALONE_SOURCE/docs"
"$STANDALONE_SOURCE/scripts/prepare-standalone-docs.sh" "$STANDALONE_REPACK"
REPACK_GUIDE="$STANDALONE_REPACK/docs/reference-background-prompt-guide.md"
/usr/bin/grep -F -q 'presets/preset-romantic-rose/' "$REPACK_GUIDE"
if /usr/bin/grep -F -q 'macos/presets/' "$REPACK_GUIDE"; then
  printf 'Standalone preset path rewriting is not idempotent.\n' >&2
  exit 1
fi

# SwiftBar attributes are line-based; unsafe engine paths must never be emitted
# into bash= or param*= fields.
UNSAFE_ENGINE="$TMP/unsafe\"engine"
/bin/mkdir -p "$UNSAFE_ENGINE/scripts"
/usr/bin/printf '#!/bin/bash\ntrue\n' > "$UNSAFE_ENGINE/scripts/start-dream-skin-macos.sh"
/bin/chmod +x "$UNSAFE_ENGINE/scripts/start-dream-skin-macos.sh"
UNSAFE_MENU_OUTPUT="$(
  /usr/bin/env CODEX_DREAM_SKIN_ENGINE="$UNSAFE_ENGINE" \
    "$ROOT/menubar/codex_dream_skin.10s.sh"
)"
/usr/bin/printf '%s\n' "$UNSAFE_MENU_OUTPUT" | /usr/bin/grep -F -q \
  'Engine path contains unsupported SwiftBar characters'
if /usr/bin/printf '%s\n' "$UNSAFE_MENU_OUTPUT" | /usr/bin/grep -F -q 'bash='; then
  printf 'SwiftBar emitted command attributes for an unsafe engine path.\n' >&2
  exit 1
fi

MENU_HOME="$TMP/menu-home"
MENU_IMAGES="$MENU_HOME/Library/Application Support/CodexDreamSkinStudio/images"
/bin/mkdir -p "$MENU_IMAGES"
: > "$MENU_IMAGES/safe-image.png"
: > "$MENU_IMAGES/"$'bad\timage.png'
: > "$MENU_IMAGES/"$'bad\033image.png'
MENU_IMAGE_OUTPUT="$(
  /usr/bin/env HOME="$MENU_HOME" CODEX_DREAM_SKIN_ENGINE="$ROOT" \
    "$ROOT/menubar/codex_dream_skin.10s.sh"
)"
/usr/bin/printf '%s\n' "$MENU_IMAGE_OUTPUT" | /usr/bin/grep -F -q 'safe-image.png'
if /usr/bin/printf '%s\n' "$MENU_IMAGE_OUTPUT" | /usr/bin/grep -F -q 'bad'; then
  printf 'SwiftBar emitted a control-character image filename.\n' >&2
  exit 1
fi

# seed_bundled_presets is idempotent and must never touch user custom-* packs.
/usr/bin/env HOME="$TMP/seed-home" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  ensure_state_root
  themes="$STATE_ROOT/themes"
  /bin/mkdir -p "$themes/custom-keepme"
  : > "$themes/custom-keepme/theme.json"
  seed_bundled_presets
  seed_bundled_presets
  [ -f "$themes/preset-midnight-aurora/theme.json" ] || exit 1
  [ -f "$themes/preset-midnight-aurora/background.jpg" ] || exit 1
  [ -f "$themes/preset-midnight-aurora/home-hero.jpg" ] || exit 1
  [ -f "$themes/preset-midnight-aurora/task-background.jpg" ] || exit 1
  [ -f "$themes/custom-keepme/theme.json" ] || exit 1
  seeded="$(/usr/bin/find "$themes" -maxdepth 1 -type d -name "preset-*" | /usr/bin/wc -l | /usr/bin/tr -d " ")"
  [ "$seeded" -ge 4 ] || exit 1
' _ "$ROOT"

# Updating the engine must republish an active bundled preset. This prevents a
# replaced rights-reviewed image from leaving an older bundled image active.
MIGRATION_HOME="$TMP/migration-home"
/usr/bin/env HOME="$MIGRATION_HOME" NODE="$NODE" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  ensure_state_root
  /bin/mkdir -p "$THEME_DIR"
  /usr/bin/printf "%s\n" \
    "{\"schemaVersion\":1,\"id\":\"preset-romantic-rose\",\"name\":\"legacy fixture\",\"image\":\"background.jpg\"}" \
    > "$THEME_DIR/theme.json"
  /usr/bin/printf "%s\n" "legacy-image-fixture" > "$THEME_DIR/background.jpg"
  seed_bundled_presets
  refresh_active_bundled_preset
' _ "$LICENSE_TEST_ROOT"
MIGRATION_STATE="$MIGRATION_HOME/Library/Application Support/CodexDreamSkinStudio"
"$NODE" -e '
  const fs = require("fs");
  const path = require("path");
  const [activeRoot, sourceRoot] = process.argv.slice(1);
  const active = JSON.parse(fs.readFileSync(path.join(activeRoot, "theme.json"), "utf8"));
  const source = JSON.parse(fs.readFileSync(path.join(sourceRoot, "theme.json"), "utf8"));
  if (active.id !== source.id || active.name !== source.name) process.exit(1);
  const roles = ["homeHero", "homeBackground", "taskBackground"];
  for (const role of roles) {
    const activeName = active.artworks?.[role]?.image ?? active.image;
    const sourceName = source.artworks?.[role]?.image ?? source.image;
    if (!/^art-[0-9a-f]{64}\.(?:png|jpe?g|webp)$/.test(activeName)) process.exit(1);
    if (!fs.readFileSync(path.join(activeRoot, activeName))
      .equals(fs.readFileSync(path.join(sourceRoot, sourceName)))) process.exit(1);
  }
' "$MIGRATION_STATE/theme" "$MIGRATION_STATE/themes/preset-romantic-rose"

# Theme switches stage files and publish theme.json last, preserving a complete
# active pack while the watcher is running.
SWITCH_HOME="$TMP/switch-home"
SWITCH_STATE="$SWITCH_HOME/Library/Application Support/CodexDreamSkinStudio"
/bin/mkdir -p "$SWITCH_STATE/themes/preset-switch-fixture" "$SWITCH_STATE/theme"
/bin/cp "$ROOT/assets/portal-hero.png" "$SWITCH_STATE/themes/preset-switch-fixture/background.png"
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"preset-switch-fixture","name":"切换测试","image":"background.png"}' \
  > "$SWITCH_STATE/themes/preset-switch-fixture/theme.json"
/usr/bin/printf '%s\n' '{"schemaVersion":1,"id":"old","name":"旧主题","image":"old.png"}' \
  > "$SWITCH_STATE/theme/theme.json"
: > "$SWITCH_STATE/theme/old.png"
if /usr/bin/env HOME="$SWITCH_HOME" NODE="$NODE" \
  "$ROOT/scripts/switch-theme-macos.sh" --id '../escape' --no-apply >/dev/null 2>&1; then
  printf 'switch-theme unexpectedly accepted a path traversal theme id.\n' >&2
  exit 1
fi
/usr/bin/env HOME="$SWITCH_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/switch-theme-macos.sh" \
  --id preset-switch-fixture --no-apply >/dev/null
[ ! -e "$SWITCH_STATE/theme/old.png" ]
"$NODE" -e '
  const fs = require("fs");
  const path = require("path");
  const theme = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
  if (theme.id !== "preset-switch-fixture" || theme.name !== "切换测试") process.exit(1);
  if (!/^art-[0-9a-f]{64}\.png$/.test(theme.image)) process.exit(1);
  if (!fs.readFileSync(path.join(path.dirname(process.argv[1]), theme.image))
    .equals(fs.readFileSync(process.argv[2]))) process.exit(1);
' "$SWITCH_STATE/theme/theme.json" \
  "$SWITCH_STATE/themes/preset-switch-fixture/background.png"
[ -z "$(/usr/bin/find "$SWITCH_STATE" -maxdepth 1 -name '.theme-switch.*' -print -quit)" ]

# Image imports must validate a complete staged pack before publishing. A fake
# JPEG cannot alter the active theme or leave a partial saved theme behind.
IMPORT_HOME="$TMP/import-home"
IMPORT_STATE="$IMPORT_HOME/Library/Application Support/CodexDreamSkinStudio"
/bin/mkdir -p "$IMPORT_STATE/theme" "$IMPORT_STATE/themes"
/bin/cp "$ROOT/presets/preset-midnight-aurora/background.jpg" "$IMPORT_STATE/theme/background.jpg"
/bin/cp "$ROOT/presets/preset-midnight-aurora/theme.json" "$IMPORT_STATE/theme/theme.json"
/bin/cp "$IMPORT_STATE/theme/background.jpg" "$TMP/import-active-before.jpg"
/bin/cp "$IMPORT_STATE/theme/theme.json" "$TMP/import-active-before.json"
/usr/bin/printf 'this is not a jpeg\n' > "$TMP/fake.jpg"
if /usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/load-image-theme-macos.sh" --file "$TMP/fake.jpg" \
  --name '损坏图片' --no-apply >/dev/null 2>&1; then
  printf 'Image import unexpectedly accepted a fake JPEG.\n' >&2
  exit 1
fi
/usr/bin/cmp -s "$IMPORT_STATE/theme/background.jpg" "$TMP/import-active-before.jpg"
/usr/bin/cmp -s "$IMPORT_STATE/theme/theme.json" "$TMP/import-active-before.json"
[ -z "$(/usr/bin/find "$IMPORT_STATE/themes" -mindepth 1 -maxdepth 1 -print -quit)" ]
[ -z "$(/usr/bin/find "$IMPORT_STATE" -maxdepth 1 -name '.theme-import.*' -print -quit)" ]

# A valid import is saved without touching the active theme in --no-apply mode,
# and its library directory id matches theme.json so GUI active-state tracking
# remains stable across processes.
/usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/load-image-theme-macos.sh" \
  --file "$ROOT/presets/preset-romantic-rose/background.jpg" \
  --name '我的中文主题' --appearance auto --safe-area left \
  --task-mode ambient --no-apply >/dev/null
/usr/bin/cmp -s "$IMPORT_STATE/theme/background.jpg" "$TMP/import-active-before.jpg"
/usr/bin/cmp -s "$IMPORT_STATE/theme/theme.json" "$TMP/import-active-before.json"
IMPORTED_DIR="$(/usr/bin/find "$IMPORT_STATE/themes" -mindepth 1 -maxdepth 1 -type d -name 'custom-*' -print -quit)"
[ -n "$IMPORTED_DIR" ]
IMPORTED_ID="$(/usr/bin/basename "$IMPORTED_DIR")"
IMPORTED_CONFIG_ID="$("$NODE" -e '
  const fs = require("node:fs");
  process.stdout.write(JSON.parse(fs.readFileSync(process.argv[1], "utf8")).id);
' "$IMPORTED_DIR/theme.json")"
[ "$IMPORTED_ID" = "$IMPORTED_CONFIG_ID" ]
/usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/switch-theme-macos.sh" \
  --id "$IMPORTED_ID" --no-apply >/dev/null
ACTIVE_IMPORTED_ID="$("$NODE" -e '
  const fs = require("node:fs");
  process.stdout.write(JSON.parse(fs.readFileSync(process.argv[1], "utf8")).id);
' "$IMPORT_STATE/theme/theme.json")"
[ "$ACTIVE_IMPORTED_ID" = "$IMPORTED_ID" ]

# Layered imports keep three independently focused images, while the root image
# remains the home background for old-engine fallback.
if /usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/load-image-theme-macos.sh" \
  --file "$ROOT/assets/portal-hero.png" \
  --home-hero-zoom 1.5 --no-apply >/dev/null 2>&1; then
  printf 'Layered import unexpectedly accepted zoom without its role image.\n' >&2
  exit 1
fi
if /usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/load-image-theme-macos.sh" \
  --file "$ROOT/assets/portal-hero.png" \
  --home-hero-zoom '' --no-apply >/dev/null 2>&1; then
  printf 'Layered import unexpectedly accepted an empty zoom value.\n' >&2
  exit 1
fi
/usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/load-image-theme-macos.sh" \
  --home-hero-file "$ROOT/assets/portal-hero.png" \
  --home-background-file "$ROOT/presets/preset-amber-dusk/background.jpg" \
  --task-background-file "$ROOT/presets/preset-forest-mist/background.jpg" \
  --home-hero-focus-x 0.82 --home-hero-focus-y 0.41 \
  --home-background-focus-x 0.61 --home-background-focus-y 0.53 \
  --task-background-focus-x 0.34 --task-background-focus-y 0.72 \
  --home-hero-zoom 1 --home-background-zoom 1.75 \
  --task-background-zoom 3 \
  --name '三层主题' --appearance auto --safe-area left \
  --task-mode ambient --no-apply >/dev/null
LAYERED_IMPORTED_DIR="$("$NODE" -e '
  const fs = require("node:fs");
  const path = require("node:path");
  const root = process.argv[1];
  for (const entry of fs.readdirSync(root)) {
    const directory = path.join(root, entry);
    try {
      const theme = JSON.parse(fs.readFileSync(path.join(directory, "theme.json"), "utf8"));
      if (theme.name === "三层主题") { process.stdout.write(directory); break; }
    } catch {}
  }
' "$IMPORT_STATE/themes")"
[ -n "$LAYERED_IMPORTED_DIR" ]
for image in home-hero.jpg home-background.jpg task-background.jpg; do
  [ -s "$LAYERED_IMPORTED_DIR/$image" ]
done
"$NODE" -e '
  const fs = require("node:fs");
  const theme = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
  if (theme.image !== "home-background.jpg") process.exit(1);
  const expected = {
    homeHero: ["home-hero.jpg", 0.82, 0.41, 1],
    homeBackground: ["home-background.jpg", 0.61, 0.53, 1.75],
    taskBackground: ["task-background.jpg", 0.34, 0.72, 3],
  };
  for (const [role, [image, focusX, focusY, zoom]] of Object.entries(expected)) {
    const actual = theme.artworks?.[role];
    if (actual?.image !== image || actual.focusX !== focusX || actual.focusY !== focusY
      || actual.zoom !== zoom) process.exit(1);
  }
' "$LAYERED_IMPORTED_DIR/theme.json"
LAYERED_CHECK="$("$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$LAYERED_IMPORTED_DIR")"
"$NODE" -e '
  const value = JSON.parse(process.argv[1]);
  if (!value.pass || value.themeName !== "三层主题" || value.imageBytes < 1) process.exit(1);
  const expectedZooms = { homeHero: 1, homeBackground: 1.75, taskBackground: 3 };
  for (const role of ["homeHero", "homeBackground", "taskBackground"]) {
    if (!value.artworkMetadata?.[role] || !value.artworkKeys?.[role]) process.exit(1);
    if (value.artworks?.[role]?.zoom !== expectedZooms[role]) process.exit(1);
  }
' "$LAYERED_CHECK"
LAYERED_IMPORTED_ID="$(/usr/bin/basename "$LAYERED_IMPORTED_DIR")"
/usr/bin/env HOME="$IMPORT_HOME" NODE="$NODE" \
  "$LICENSE_TEST_ROOT/scripts/switch-theme-macos.sh" \
  --id "$LAYERED_IMPORTED_ID" --no-apply >/dev/null
"$NODE" -e '
  const fs = require("fs");
  const path = require("path");
  const root = process.argv[1];
  const theme = JSON.parse(fs.readFileSync(path.join(root, "theme.json"), "utf8"));
  if (theme.image !== theme.artworks?.homeBackground?.image) process.exit(1);
  for (const artwork of Object.values(theme.artworks || {})) {
    if (!/^art-[0-9a-f]{64}\.jpg$/.test(artwork.image)) process.exit(1);
    if (!fs.statSync(path.join(root, artwork.image)).isFile()) process.exit(1);
  }
' "$IMPORT_STATE/theme"
[ ! -e "$IMPORT_STATE/theme/background.jpg" ]

RUNTIME_HOME="$TMP/runtime-home"
RUNTIME_STATE_ROOT="$RUNTIME_HOME/Library/Application Support/CodexDreamSkinStudio"
RUNTIME_STATE="$RUNTIME_STATE_ROOT/state.json"
STATE_EVAL_MARKER="$TMP/state-eval-marker"
# Bundle/exe must exist for restore to trust them (Codex.app→ChatGPT.app rename),
# so build a real bundle whose name still carries spaces/quotes. Shell-injection
# probing moves to the version field, which restore accepts verbatim.
EXPECTED_BUNDLE="$TMP/evil-root/Codex \"Skin\".app"
EXPECTED_EXE="$EXPECTED_BUNDLE/Contents/MacOS/ChatGPT"
EXPECTED_VERSION="1.1.2 \$(touch \"$STATE_EVAL_MARKER\") ; echo pwned"
EXPECTED_TEAM_ID="TEAM'ID"
/bin/mkdir -p "$RUNTIME_STATE_ROOT" "$EXPECTED_BUNDLE/Contents/MacOS"
/usr/bin/printf '#!/bin/bash\ntrue\n' > "$EXPECTED_EXE"
/bin/chmod +x "$EXPECTED_EXE"
"$NODE" -e '
  const fs = require("node:fs");
  const [file, codexBundle, codexExe, codexVersion, codexTeamId] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({ codexBundle, codexExe, codexVersion, codexTeamId })}\n`);
' "$RUNTIME_STATE" "$EXPECTED_BUNDLE" "$EXPECTED_EXE" "$EXPECTED_VERSION" "$EXPECTED_TEAM_ID"
/usr/bin/env -u NODE -u NODE_VERSION HOME="$RUNTIME_HOME" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  ensure_node_runtime
  [ "$CODEX_BUNDLE" = "$2" ]
  [ "$CODEX_EXE" = "$3" ]
  [ "$CODEX_VERSION" = "$4" ]
  [ "$CODEX_TEAM_ID" = "$5" ]
' _ "$ROOT" "$EXPECTED_BUNDLE" "$EXPECTED_EXE" "$EXPECTED_VERSION" "$EXPECTED_TEAM_ID"
[ ! -e "$STATE_EVAL_MARKER" ] || {
  printf 'Runtime state values were evaluated as shell code.\n' >&2
  exit 1
}

# A reused live PID must never be killed or treated as a successfully stopped
# injector when its command identity does not match the recorded watcher.
STOP_HOME="$TMP/stop-home"
STOP_STATE_ROOT="$STOP_HOME/Library/Application Support/CodexDreamSkinStudio"
/bin/mkdir -p "$STOP_STATE_ROOT"
"$NODE" -e 'process.on("SIGTERM", () => process.exit(0)); setTimeout(() => {}, 30000);' &
DUMMY_PID="$!"
"$NODE" -e '
  const fs = require("node:fs");
  const [file, pid, node, injector] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({
    port: 9341,
    injectorPid: Number(pid),
    injectorStartedAt: "not-the-real-start-time",
    nodePath: node,
    injectorPath: injector,
  })}\n`);
' "$STOP_STATE_ROOT/state.json" "$DUMMY_PID" "$NODE" "$ROOT/scripts/injector.mjs"
/usr/bin/env HOME="$STOP_HOME" NODE="$NODE" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  INJECTOR_JOB_LABEL="$3"
  if stop_recorded_injector 2>/dev/null; then exit 1; fi
  /bin/kill -0 "$2"
' _ "$ROOT" "$DUMMY_PID" "$TEST_INJECTOR_JOB_LABEL"

# An incomplete live identity (even with a valid PID and port) must also fail
# closed before any signal is sent.
"$NODE" -e '
  const fs = require("node:fs");
  const [file, pid] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({ port: 9341, injectorPid: Number(pid) })}\n`);
' "$STOP_STATE_ROOT/state.json" "$DUMMY_PID"
/usr/bin/env HOME="$STOP_HOME" NODE="$NODE" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  INJECTOR_JOB_LABEL="$3"
  if stop_recorded_injector 2>/dev/null; then exit 1; fi
  /bin/kill -0 "$2"
' _ "$ROOT" "$DUMMY_PID" "$TEST_INJECTOR_JOB_LABEL"

# Restore a complete (but still intentionally mismatched) record before
# ending the fixture so the dead-PID cleanup path remains testable.
"$NODE" -e '
  const fs = require("node:fs");
  const [file, pid, node, injector] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({
    port: 9341,
    injectorPid: Number(pid),
    injectorStartedAt: "not-the-real-start-time",
    nodePath: node,
    injectorPath: injector,
  })}\n`);
' "$STOP_STATE_ROOT/state.json" "$DUMMY_PID" "$NODE" "$ROOT/scripts/injector.mjs"
/bin/kill -TERM "$DUMMY_PID" 2>/dev/null || true
wait "$DUMMY_PID" 2>/dev/null || true
DUMMY_PID=""

# A genuinely dead recorded PID is safe to discard (and must not block a
# subsequent start/restore operation).
/usr/bin/env HOME="$STOP_HOME" NODE="$NODE" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  INJECTOR_JOB_LABEL="$2"
  stop_recorded_injector
' _ "$ROOT" "$TEST_INJECTOR_JOB_LABEL"

# SwiftBar status must not call a live, reused PID "active" merely because
# kill -0 succeeds.  A watcher state needs matching command/path/start data.
STATUS_HOME="$TMP/status-home"
STATUS_STATE_ROOT="$STATUS_HOME/Library/Application Support/CodexDreamSkinStudio"
/bin/mkdir -p "$STATUS_STATE_ROOT"
"$NODE" -e 'process.on("SIGTERM", () => process.exit(0)); setTimeout(() => {}, 30000);' &
STATUS_PID="$!"
"$NODE" -e '
  const fs = require("node:fs");
  const [file, pid] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({
    schemaVersion: 4,
    session: "active",
    port: 9341,
    injectorPid: Number(pid),
    injectorStartedAt: "not-the-real-start-time",
    injectorPath: "/tmp/not-the-dream-skin-injector.mjs",
    nodePath: "/tmp/not-the-codex-node",
  })}\n`);
' "$STATUS_STATE_ROOT/state.json" "$STATUS_PID"
STATUS_JSON="$(/usr/bin/env HOME="$STATUS_HOME" "$ROOT/scripts/status-dream-skin-macos.sh" --json)"
"$NODE" -e '
  const value = JSON.parse(process.argv[1]);
  if (value.session !== "stale" || value.injectorAlive !== false) process.exit(1);
' "$STATUS_JSON"
/bin/kill -TERM "$STATUS_PID" 2>/dev/null || true
wait "$STATUS_PID" 2>/dev/null || true
STATUS_PID=""

# A near-prefix port (93410) must not satisfy the saved 9341 identity.  Use a
# real bundled Node process so command/path/start checks pass and only the
# token boundary distinguishes this case.
STATUS_FAKE_INJECTOR="$TMP/status-fake-injector.mjs"
/usr/bin/printf 'setTimeout(() => {}, 30000);\n' > "$STATUS_FAKE_INJECTOR"
"$NODE" "$STATUS_FAKE_INJECTOR" --watch --port 93410 --theme-dir "$TMP" &
STATUS_PID="$!"
/bin/sleep 0.08
STATUS_START="$(/bin/ps -p "$STATUS_PID" -o lstart= 2>/dev/null | /usr/bin/awk '{$1=$1; print}')"
"$NODE" -e '
  const fs = require("node:fs");
  const [file, pid, node, injector, startedAt] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({
    schemaVersion: 4,
    session: "active",
    port: 9341,
    injectorPid: Number(pid),
    injectorStartedAt: startedAt,
    injectorPath: injector,
    nodePath: node,
  })}\n`);
' "$STATUS_STATE_ROOT/state.json" "$STATUS_PID" "$NODE" "$STATUS_FAKE_INJECTOR" "$STATUS_START"
STATUS_JSON="$(/usr/bin/env HOME="$STATUS_HOME" "$ROOT/scripts/status-dream-skin-macos.sh" --json)"
"$NODE" -e '
  const value = JSON.parse(process.argv[1]);
  if (value.session !== "stale" || value.injectorAlive !== false) process.exit(1);
' "$STATUS_JSON"
/bin/kill -TERM "$STATUS_PID" 2>/dev/null || true
wait "$STATUS_PID" 2>/dev/null || true
STATUS_PID=""

# The common stop path must reject a process whose command advertises 19341 when
# saved state claims 1934, even though nodePath/injectorPath/start-time all
# match. This exercises the signal gate directly (status has its own matcher).
"$NODE" "$STATUS_FAKE_INJECTOR" "$ROOT/scripts/injector.mjs" \
  --watch --port 19341 --theme-dir "$ROOT/presets/preset-midnight-aurora" \
  >"$TMP/near-prefix-injector.out" 2>&1 &
WATCH_PID="$!"
/bin/sleep 0.2
WATCH_START="$(/bin/ps -p "$WATCH_PID" -o lstart= 2>/dev/null | /usr/bin/awk '{$1=$1; print}')"
[ -n "$WATCH_START" ] || { printf 'Could not record near-prefix watcher start time.\n' >&2; exit 1; }
"$NODE" -e '
  const fs = require("node:fs");
  const [file, pid, node, injector, startedAt] = process.argv.slice(1);
  fs.writeFileSync(file, `${JSON.stringify({
    schemaVersion: 4,
    session: "active",
    port: 1934,
    injectorPid: Number(pid),
    injectorStartedAt: startedAt,
    injectorPath: injector,
    nodePath: node,
  })}\n`);
' "$STOP_STATE_ROOT/state.json" "$WATCH_PID" "$NODE" "$ROOT/scripts/injector.mjs" "$WATCH_START"
if /usr/bin/env HOME="$STOP_HOME" NODE="$NODE" /bin/bash -c '
  . "$1/scripts/common-macos.sh"
  INJECTOR_JOB_LABEL="$2"
  stop_recorded_injector 2>/dev/null
' _ "$ROOT" "$TEST_INJECTOR_JOB_LABEL"; then
  printf 'common stop unexpectedly accepted a near-prefix watcher port.\n' >&2
  exit 1
fi
/bin/kill -0 "$WATCH_PID"
/bin/kill -TERM "$WATCH_PID" 2>/dev/null || true
wait "$WATCH_PID" 2>/dev/null || true
WATCH_PID=""

# A failed start must prove the recorded watcher stopped before deleting its
# state; this static guard prevents the old launchctl-short-circuit cleanup.
/usr/bin/grep -F -q 'set -Eeuo pipefail' "$ROOT/scripts/start-dream-skin-macos.sh"
/usr/bin/grep -F -q 'if "$NODE" "$INJECTOR" --verify' \
  "$ROOT/scripts/start-dream-skin-macos.sh"
if /usr/bin/grep -F -q 'set +e' "$ROOT/scripts/start-dream-skin-macos.sh"; then
  printf 'start script still disables errexit around expected verify retries.\n' >&2
  exit 1
fi
/usr/bin/grep -F -q 'if ! stop_recorded_injector; then' \
  "$ROOT/scripts/start-dream-skin-macos.sh"
if /usr/bin/grep -F -q 'launchctl remove "$INJECTOR_JOB_LABEL" >/dev/null 2>&1 || /bin/kill -TERM "$INJECTOR_PID"' \
  "$ROOT/scripts/start-dream-skin-macos.sh"; then
  printf 'start script still deletes state without identity-bound injector cleanup.\n' >&2
  exit 1
fi
if /usr/bin/grep -F -q 'index($0, "--port " port)' "$ROOT/scripts/common-macos.sh"; then
  printf 'injector discovery still accepts a near-prefix port.\n' >&2
  exit 1
fi

# Corrupt or structurally incomplete state must be preserved and fail closed;
# otherwise pause/restore could overwrite evidence while a watcher survives.
for state_payload in '{' '{}'; do
  /usr/bin/printf '%s\n' "$state_payload" > "$STOP_STATE_ROOT/state.json"
  /bin/cp "$STOP_STATE_ROOT/state.json" "$STOP_STATE_ROOT/state.original"
  /usr/bin/env HOME="$STOP_HOME" NODE="$NODE" /bin/bash -c '
    . "$1/scripts/common-macos.sh"
    INJECTOR_JOB_LABEL="$2"
    if stop_recorded_injector 2>/dev/null; then exit 1; fi
  ' _ "$ROOT" "$TEST_INJECTOR_JOB_LABEL"
  /usr/bin/cmp -s "$STOP_STATE_ROOT/state.json" "$STOP_STATE_ROOT/state.original"
done

/bin/mkdir -p "$TMP/theme"
/bin/cp "$ROOT/assets/portal-hero.png" "$TMP/theme/background.png"
"$NODE" "$ROOT/scripts/write-theme.mjs" custom --output-dir "$TMP/theme" \
  --image background.png --name '测试主题' --tagline '测试口号' --quote 'TEST' \
  --accent '#11aa55' --secondary '#22bbcc' --highlight '#663399' >/dev/null
PAYLOAD_JSON="$("$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$TMP/theme")"
"$NODE" -e '
  const theme = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
  if (theme.appearance !== "auto") process.exit(1);
  if (theme.art?.safeArea !== "auto" || theme.art?.taskMode !== "auto") process.exit(1);
  if (Object.hasOwn(theme.art, "focusX") || Object.hasOwn(theme.art, "focusY")
    || Object.hasOwn(theme.art, "zoom") || Object.hasOwn(theme, "artworks")) process.exit(1);
' "$TMP/theme/theme.json"
"$NODE" -e '
  const value = JSON.parse(process.argv[1]);
  if (!value.pass || value.themeName !== "测试主题" || value.imageBytes < 1) process.exit(1);
  if (value.artworks !== null) process.exit(1);
  if (value.artMetadata?.width !== 2168 || value.artMetadata?.height !== 725) process.exit(1);
  if (!value.artMetadata.wide || value.artMetadata.aspect !== "ultrawide") process.exit(1);
  if (!Number.isFinite(value.timings?.buildMs) || value.timings.buildMs < 0) process.exit(1);
' "$PAYLOAD_JSON"

/bin/mkdir -p "$TMP/explicit-theme"
/bin/cp "$ROOT/assets/portal-hero.png" "$TMP/explicit-theme/background.png"
"$NODE" "$ROOT/scripts/write-theme.mjs" custom --output-dir "$TMP/explicit-theme" \
  --image background.png --name '显式自适应主题' --appearance dark \
  --focus-x 0.12 --focus-y 0.88 --safe-area none --task-mode off >/dev/null
EXPLICIT_PAYLOAD_JSON="$(
  "$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$TMP/explicit-theme"
)"
"$NODE" -e '
  const fs = require("fs");
  const theme = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
  const payload = JSON.parse(process.argv[2]);
  if (theme.appearance !== "dark") process.exit(1);
  if (theme.art?.focusX !== 0.12 || theme.art?.focusY !== 0.88) process.exit(1);
  if (theme.art?.safeArea !== "none" || theme.art?.taskMode !== "off") process.exit(1);
  if (!payload.pass || payload.themeName !== "显式自适应主题") process.exit(1);
' "$TMP/explicit-theme/theme.json" "$EXPLICIT_PAYLOAD_JSON"

assert_write_theme_rejected() {
  local label="$1"
  shift
  if "$NODE" "$ROOT/scripts/write-theme.mjs" custom --output-dir "$TMP/explicit-theme" \
    --image background.png "$@" >/dev/null 2>&1; then
    printf 'write-theme unexpectedly accepted invalid %s.\n' "$label" >&2
    exit 1
  fi
}
assert_write_theme_rejected appearance --appearance sepia
assert_write_theme_rejected safe-area --safe-area edge
assert_write_theme_rejected task-mode --task-mode fullscreen
assert_write_theme_rejected focus-x --focus-x -0.01
assert_write_theme_rejected focus-y --focus-y 1.01
assert_write_theme_rejected orphan-home-hero-focus --home-hero-focus-x 0.5
assert_write_theme_rejected orphan-home-hero-zoom --home-hero-zoom 1.5
assert_write_theme_rejected home-hero-zoom-low \
  --home-hero-image background.png --home-background-image background.png \
  --task-background-image background.png --home-hero-zoom 0.9999
assert_write_theme_rejected home-background-zoom-high \
  --home-hero-image background.png --home-background-image background.png \
  --task-background-image background.png --home-background-zoom 3.0001
assert_write_theme_rejected task-background-zoom-nonfinite \
  --home-hero-image background.png --home-background-image background.png \
  --task-background-image background.png --task-background-zoom NaN
assert_write_theme_rejected name-control --name $'unsafe\nname'
assert_write_theme_rejected tagline-control --tagline $'unsafe\rtagline'
assert_write_theme_rejected quote-control --quote $'unsafe\033quote'
CONTROL_IMAGE=$'unsafe\nimage.jpg'
/bin/cp "$TMP/explicit-theme/background.png" "$TMP/explicit-theme/$CONTROL_IMAGE"
if "$NODE" "$ROOT/scripts/write-theme.mjs" custom --output-dir "$TMP/explicit-theme" \
  --image "$CONTROL_IMAGE" >/dev/null 2>&1; then
  printf 'write-theme unexpectedly accepted a control-character image filename.\n' >&2
  exit 1
fi
/bin/rm -f "$TMP/explicit-theme/$CONTROL_IMAGE"

"$NODE" -e '
  const fs = require("fs");
  const path = require("path");
  const [source, root] = process.argv.slice(1);
  const cases = {
    appearance: (theme) => { theme.appearance = "sepia"; },
    "safe-area": (theme) => { theme.art.safeArea = "edge"; },
    "task-mode": (theme) => { theme.art.taskMode = "fullscreen"; },
    "focus-x": (theme) => { theme.art.focusX = -0.01; },
    "focus-y": (theme) => { theme.art.focusY = 1.01; },
    "legacy-zoom": (theme) => { theme.art.zoom = 3.0001; },
    "home-hero-focus": (theme) => {
      theme.artworks = { homeHero: { image: "background.png", focusX: 1.01 } };
    },
    "home-hero-zoom-low": (theme) => {
      theme.artworks = { homeHero: { image: "background.png", zoom: 0.9999 } };
    },
    "home-background-zoom-high": (theme) => {
      theme.artworks = { homeBackground: { image: "background.png", zoom: 3.0001 } };
    },
    "task-background-zoom-null": (theme) => {
      theme.artworks = { taskBackground: { image: "background.png", zoom: null } };
    },
    "orphan-home-hero-zoom": (theme) => {
      theme.artworks = { homeHero: { zoom: 1.5 } };
    },
    "name-control": (theme) => { theme.name = "unsafe\nname"; },
  };
  for (const [name, mutate] of Object.entries(cases)) {
    const target = path.join(root, name);
    fs.cpSync(source, target, { recursive: true });
    const configPath = path.join(target, "theme.json");
    const theme = JSON.parse(fs.readFileSync(configPath, "utf8"));
    mutate(theme);
    fs.writeFileSync(configPath, `${JSON.stringify(theme, null, 2)}\n`);
  }
' "$TMP/explicit-theme" "$TMP/invalid-payloads"
for invalid_case in \
  appearance safe-area task-mode focus-x focus-y legacy-zoom home-hero-focus \
  home-hero-zoom-low home-background-zoom-high task-background-zoom-null \
  orphan-home-hero-zoom name-control; do
  if INVALID_OUTPUT="$(
    "$NODE" "$ROOT/scripts/injector.mjs" --check-payload \
      --theme-dir "$TMP/invalid-payloads/$invalid_case" 2>&1
  )"; then
    printf 'injector unexpectedly accepted invalid %s.\n' "$invalid_case" >&2
    exit 1
  fi
  case "$invalid_case" in
    appearance) EXPECTED_INVALID_FIELD='appearance' ;;
    safe-area) EXPECTED_INVALID_FIELD='art.safeArea' ;;
    task-mode) EXPECTED_INVALID_FIELD='art.taskMode' ;;
    focus-x) EXPECTED_INVALID_FIELD='art.focusX' ;;
    focus-y) EXPECTED_INVALID_FIELD='art.focusY' ;;
    legacy-zoom) EXPECTED_INVALID_FIELD='art.zoom' ;;
    home-hero-focus) EXPECTED_INVALID_FIELD='artworks.homeHero.focusX' ;;
    home-hero-zoom-low) EXPECTED_INVALID_FIELD='artworks.homeHero.zoom' ;;
    home-background-zoom-high) EXPECTED_INVALID_FIELD='artworks.homeBackground.zoom' ;;
    task-background-zoom-null) EXPECTED_INVALID_FIELD='artworks.taskBackground.zoom' ;;
    orphan-home-hero-zoom) EXPECTED_INVALID_FIELD='artworks.homeHero.image' ;;
    name-control) EXPECTED_INVALID_FIELD='name' ;;
  esac
  /usr/bin/printf '%s\n' "$INVALID_OUTPUT" | /usr/bin/grep -F -q \
    "theme.json.$EXPECTED_INVALID_FIELD"
done

/bin/mkdir -p "$TMP/missing-theme"
if MISSING_THEME_OUTPUT="$(
  "$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$TMP/missing-theme" 2>&1
)"; then
  printf 'Explicit theme directory without theme.json unexpectedly passed.\n' >&2
  exit 1
fi
/usr/bin/printf '%s\n' "$MISSING_THEME_OUTPUT" | /usr/bin/grep -F -q \
  "Explicit theme directory is missing theme.json: $TMP/missing-theme/theme.json"

# A theme config or image symlink may resolve only inside its own theme root.
/bin/mkdir -p "$TMP/symlink-outside" "$TMP/symlink-image-theme" "$TMP/symlink-config-theme"
/bin/cp "$ROOT/assets/portal-hero.png" "$TMP/symlink-outside/background.png"
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"symlink-image","name":"Symlink image","image":"background.png"}' \
  > "$TMP/symlink-image-theme/theme.json"
/bin/ln -s "$TMP/symlink-outside/background.png" "$TMP/symlink-image-theme/background.png"
if SYMLINK_IMAGE_OUTPUT="$(
  "$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$TMP/symlink-image-theme" 2>&1
)"; then
  printf 'Injector unexpectedly accepted a theme image symlink escaping its theme directory.\n' >&2
  exit 1
fi
/usr/bin/printf '%s\n' "$SYMLINK_IMAGE_OUTPUT" | /usr/bin/grep -F -q \
  'Theme image must stay inside its theme directory'
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"symlink-config","name":"Symlink config","image":"background.png"}' \
  > "$TMP/symlink-outside/theme.json"
/bin/ln -s "$TMP/symlink-outside/theme.json" "$TMP/symlink-config-theme/theme.json"
if SYMLINK_CONFIG_OUTPUT="$(
  "$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$TMP/symlink-config-theme" 2>&1
)"; then
  printf 'Injector unexpectedly accepted a theme config symlink escaping its theme directory.\n' >&2
  exit 1
fi
/usr/bin/printf '%s\n' "$SYMLINK_CONFIG_OUTPUT" | /usr/bin/grep -F -q \
  'Theme config must stay inside its theme directory'

# Exercise the dimension limit through the complete payload loader, not only
# through the standalone metadata parser.
OVERSIZED_DIMENSION_THEME="$TMP/oversized-dimension-theme"
/bin/mkdir -p "$OVERSIZED_DIMENSION_THEME"
"$NODE" -e '
  const fs = require("node:fs");
  const file = process.argv[1];
  const value = Buffer.alloc(24);
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]).copy(value);
  value.writeUInt32BE(13, 8);
  value.write("IHDR", 12, "ascii");
  value.writeUInt32BE(16385, 16);
  value.writeUInt32BE(1, 20);
  fs.writeFileSync(file, value);
' "$OVERSIZED_DIMENSION_THEME/oversized.png"
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"oversized","name":"Oversized","image":"oversized.png"}' \
  > "$OVERSIZED_DIMENSION_THEME/theme.json"
if OVERSIZED_DIMENSION_OUTPUT="$(
  "$NODE" "$ROOT/scripts/injector.mjs" --check-payload \
    --theme-dir "$OVERSIZED_DIMENSION_THEME" 2>&1
)"; then
  printf 'Injector unexpectedly accepted an image over the dimension limit.\n' >&2
  exit 1
fi
/usr/bin/printf '%s\n' "$OVERSIZED_DIMENSION_OUTPUT" | /usr/bin/grep -F -q \
  'invalid or exceeds the 16384px / 50MP safety limit'

OVERSIZED_TOTAL_THEME="$TMP/oversized-total-theme"
/bin/mkdir -p "$OVERSIZED_TOTAL_THEME"
"$NODE" -e '
  const fs = require("node:fs");
  const path = require("node:path");
  for (const image of ["home-hero.png", "home-background.png", "task-background.png"]) {
    fs.closeSync(fs.openSync(path.join(process.argv[1], image), "w"));
    fs.truncateSync(path.join(process.argv[1], image), 11 * 1024 * 1024);
  }
' "$OVERSIZED_TOTAL_THEME"
/usr/bin/printf '%s\n' \
  '{"schemaVersion":1,"id":"oversized-total","image":"home-background.png","artworks":{"homeHero":{"image":"home-hero.png"},"homeBackground":{"image":"home-background.png"},"taskBackground":{"image":"task-background.png"}}}' \
  > "$OVERSIZED_TOTAL_THEME/theme.json"
if OVERSIZED_TOTAL_OUTPUT="$(
  "$NODE" "$ROOT/scripts/injector.mjs" --check-payload --theme-dir "$OVERSIZED_TOTAL_THEME" 2>&1
)"; then
  printf 'Injector unexpectedly accepted layered images over the aggregate size limit.\n' >&2
  exit 1
fi
/usr/bin/printf '%s\n' "$OVERSIZED_TOTAL_OUTPUT" | /usr/bin/grep -F -q \
  'Theme images must be no larger than 33554432 bytes in total'

# reset-demo must reject realpath aliases back into its own project, including
# case aliases on the default case-insensitive macOS filesystem.
RESET_FIXTURE="$TMP/Reset-Project"
/bin/mkdir -p "$RESET_FIXTURE/scripts"
/bin/cp \
  "$ROOT/scripts/write-theme.mjs" \
  "$ROOT/scripts/theme-schema.mjs" \
  "$RESET_FIXTURE/scripts/"
: > "$RESET_FIXTURE/keep-me"
/bin/ln -s "$RESET_FIXTURE" "$TMP/reset-project-link"
if "$NODE" "$RESET_FIXTURE/scripts/write-theme.mjs" reset-demo \
  --output-dir "$TMP/reset-project-link" >/dev/null 2>&1; then
  printf 'reset-demo unexpectedly accepted a realpath alias to its project.\n' >&2
  exit 1
fi
[ -f "$RESET_FIXTURE/keep-me" ]
[ -L "$TMP/reset-project-link" ]
RESET_CASE_ALIAS="$TMP/reset-project"
if [ -f "$RESET_CASE_ALIAS/keep-me" ]; then
  if "$NODE" "$RESET_FIXTURE/scripts/write-theme.mjs" reset-demo \
    --output-dir "$RESET_CASE_ALIAS" >/dev/null 2>&1; then
    printf 'reset-demo unexpectedly accepted a case alias to its project.\n' >&2
    exit 1
  fi
  [ -f "$RESET_FIXTURE/keep-me" ]
fi
"$NODE" "$ROOT/scripts/write-theme.mjs" reset-demo --output-dir "$TMP/theme" >/dev/null
[ ! -e "$TMP/theme" ]

CONFIG="$TMP/config.toml"
BACKUP="$TMP/theme-backup.json"
/usr/bin/printf '%s\n' \
  'model = "gpt-5"' \
  'project = "中文项目"' \
  '' \
  '[desktop]' \
  'appearanceTheme = "system"' \
  'appearanceDarkCodeThemeId = "vscode-dark"' \
  'keepMe = true' > "$CONFIG"
/bin/cp "$CONFIG" "$TMP/original.toml"
"$NODE" "$ROOT/scripts/theme-config.mjs" install "$CONFIG" "$BACKUP" >/dev/null
/usr/bin/cmp -s "$CONFIG" "$TMP/original.toml"
"$NODE" -e '
  const backup = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
  if (backup.values.appearanceTheme !== `appearanceTheme = "system"`) process.exit(1);
  if (backup.values.appearanceDarkCodeThemeId !== `appearanceDarkCodeThemeId = "vscode-dark"`) process.exit(1);
' "$BACKUP"
"$NODE" "$ROOT/scripts/theme-config.mjs" restore "$CONFIG" "$BACKUP" >/dev/null
/usr/bin/cmp -s "$CONFIG" "$TMP/original.toml"

assert_theme_config_restore_rejected() {
  local label="$1"
  local config="$2"
  local backup="$3"
  /bin/cp "$config" "$config.original"
  if "$NODE" "$ROOT/scripts/theme-config.mjs" restore "$config" "$backup" >/dev/null 2>&1; then
    printf 'theme-config unexpectedly accepted invalid %s backup.\n' "$label" >&2
    exit 1
  fi
  /usr/bin/cmp -s "$config" "$config.original"
  [ -e "$backup" ]
  [ ! -e "$config.dream-skin.lock" ]
}

MALICIOUS_BACKUP_CONFIG="$TMP/config-malicious-backup.toml"
/usr/bin/printf '%s\n' '[desktop]' 'keepMe = true' > "$MALICIOUS_BACKUP_CONFIG"
for backup_case in newline wrong-key unknown-key; do
  MALICIOUS_BACKUP="$TMP/theme-backup-$backup_case.json"
  "$NODE" -e '
    const fs = require("node:fs");
    const [file, configPath, kind] = process.argv.slice(1);
    const values = { appearanceTheme: null, appearanceDarkCodeThemeId: null };
    if (kind === "newline") values.appearanceTheme = `appearanceTheme = "dark"\nmodel = "unsafe"`;
    if (kind === "wrong-key") values.appearanceTheme = `model = "unsafe"`;
    if (kind === "unknown-key") values.unexpected = `unexpected = true`;
    fs.writeFileSync(file, `${JSON.stringify({
      schemaVersion: 1,
      platform: "darwin",
      configPath,
      values,
    }, null, 2)}\n`);
  ' "$MALICIOUS_BACKUP" "$MALICIOUS_BACKUP_CONFIG" "$backup_case"
  assert_theme_config_restore_rejected "$backup_case" \
    "$MALICIOUS_BACKUP_CONFIG" "$MALICIOUS_BACKUP"
  /bin/rm -f "$MALICIOUS_BACKUP"
done

NO_DESKTOP_CONFIG="$TMP/config-without-desktop.toml"
NO_DESKTOP_BACKUP="$TMP/theme-backup-without-desktop.json"
/usr/bin/printf '%s\n' 'model = "gpt-5"' 'keepMe = true' > "$NO_DESKTOP_CONFIG"
/bin/cp "$NO_DESKTOP_CONFIG" "$TMP/original-without-desktop.toml"
"$NODE" "$ROOT/scripts/theme-config.mjs" install "$NO_DESKTOP_CONFIG" "$NO_DESKTOP_BACKUP" >/dev/null
"$NODE" "$ROOT/scripts/theme-config.mjs" restore "$NO_DESKTOP_CONFIG" "$NO_DESKTOP_BACKUP" >/dev/null
/usr/bin/cmp -s "$NO_DESKTOP_CONFIG" "$TMP/original-without-desktop.toml"

INVALID_UTF_CONFIG="$TMP/config-invalid-utf8.toml"
INVALID_UTF_BACKUP="$TMP/config-invalid-utf8-backup.json"
/usr/bin/printf 'model = "gpt-5"\n# invalid: ' > "$INVALID_UTF_CONFIG"
/usr/bin/printf '\377\n' >> "$INVALID_UTF_CONFIG"
/bin/cp "$INVALID_UTF_CONFIG" "$TMP/original-invalid-utf8.toml"
if "$NODE" "$ROOT/scripts/theme-config.mjs" install \
  "$INVALID_UTF_CONFIG" "$INVALID_UTF_BACKUP" >/dev/null 2>&1; then
  printf 'theme-config unexpectedly accepted invalid UTF-8.\n' >&2
  exit 1
fi
/usr/bin/cmp -s "$INVALID_UTF_CONFIG" "$TMP/original-invalid-utf8.toml"
[ ! -e "$INVALID_UTF_BACKUP" ]
[ ! -e "$INVALID_UTF_CONFIG.dream-skin.lock" ]

assert_theme_config_install_rejected() {
  local label="$1"
  local config="$2"
  local backup="$3"
  /bin/cp "$config" "$config.original"
  if "$NODE" "$ROOT/scripts/theme-config.mjs" install "$config" "$backup" >/dev/null 2>&1; then
    printf 'theme-config unexpectedly accepted invalid %s config.\n' "$label" >&2
    exit 1
  fi
  /usr/bin/cmp -s "$config" "$config.original"
  [ ! -e "$backup" ]
  [ ! -e "$config.dream-skin.lock" ]
}

SYMLINK_CONFIG_TARGET="$TMP/config-symlink-target.toml"
SYMLINK_CONFIG_PATH="$TMP/config-symlink.toml"
/usr/bin/printf '%s\n' '[desktop]' 'appearanceTheme = "system"' > "$SYMLINK_CONFIG_TARGET"
/bin/cp "$SYMLINK_CONFIG_TARGET" "$SYMLINK_CONFIG_TARGET.original"
/bin/ln -s "$SYMLINK_CONFIG_TARGET" "$SYMLINK_CONFIG_PATH"
assert_theme_config_install_rejected config-symlink "$SYMLINK_CONFIG_PATH" \
  "$TMP/config-symlink-backup.json"
[ -L "$SYMLINK_CONFIG_PATH" ]
/usr/bin/cmp -s "$SYMLINK_CONFIG_TARGET" "$SYMLINK_CONFIG_TARGET.original"

NUL_CONFIG="$TMP/config-nul.toml"
/usr/bin/printf 'model = "gpt-5"\n\000' > "$NUL_CONFIG"
assert_theme_config_install_rejected nul "$NUL_CONFIG" "$TMP/config-nul-backup.json"

DUPLICATE_DESKTOP_CONFIG="$TMP/config-duplicate-desktop.toml"
/usr/bin/printf '%s\n' '[desktop]' 'keep = 1' '[desktop]' 'keep = 2' \
  > "$DUPLICATE_DESKTOP_CONFIG"
assert_theme_config_install_rejected duplicate-desktop "$DUPLICATE_DESKTOP_CONFIG" \
  "$TMP/config-duplicate-desktop-backup.json"

MULTILINE_CONFIG="$TMP/config-multiline.toml"
/usr/bin/printf '%s\n' 'note = """value' 'continued"""' '[desktop]' 'keep = true' \
  > "$MULTILINE_CONFIG"
assert_theme_config_install_rejected multiline "$MULTILINE_CONFIG" \
  "$TMP/config-multiline-backup.json"

MULTILINE_ARRAY_CONFIG="$TMP/config-multiline-array.toml"
/usr/bin/printf '%s\n' '[desktop]' 'rows = [' '  ["one", "two"],' ']' \
  'appearanceTheme = "system"' > "$MULTILINE_ARRAY_CONFIG"
assert_theme_config_install_rejected multiline-array "$MULTILINE_ARRAY_CONFIG" \
  "$TMP/config-multiline-array-backup.json"

CRLF_CONFIG="$TMP/config-crlf.toml"
CRLF_BACKUP="$TMP/config-crlf-backup.json"
/usr/bin/printf '\357\273\277model = "gpt-5"\r\nproject = "中文项目"\r\n\r\n[desktop]\r\nappearanceTheme = "system"\r\n' \
  > "$CRLF_CONFIG"
/bin/cp "$CRLF_CONFIG" "$TMP/original-crlf.toml"
"$NODE" "$ROOT/scripts/theme-config.mjs" install "$CRLF_CONFIG" "$CRLF_BACKUP" >/dev/null
"$NODE" "$ROOT/scripts/theme-config.mjs" restore "$CRLF_CONFIG" "$CRLF_BACKUP" >/dev/null
/usr/bin/cmp -s "$CRLF_CONFIG" "$TMP/original-crlf.toml"

/usr/bin/env -u HOME /bin/bash -c '. "$1/scripts/common-macos.sh"; [ -n "$HOME" ] && [ "$SKIN_VERSION" = "2.0.0" ]' _ "$ROOT"

# The optional SwiftBar installer must never copy a few new scripts over an old
# engine. It may target an installed engine only when the version and license
# dependencies match the source tree exactly.
MENUBAR_HOME="$TMP/menubar-home"
MENUBAR_INSTALL_ROOT="$MENUBAR_HOME/.codex/codex-dream-skin-studio"
/bin/mkdir -p "$MENUBAR_HOME" "$MENUBAR_INSTALL_ROOT/scripts"
/usr/bin/printf '1.6.5\n' > "$MENUBAR_INSTALL_ROOT/VERSION"
if HOME="$MENUBAR_HOME" "$ROOT/scripts/install-menubar-macos.sh" --print-engine-root \
  > "$TMP/menubar-mismatch.out" 2>&1; then
  printf 'Menu bar installer accepted a mismatched installed engine.\n' >&2
  exit 1
fi
/usr/bin/grep -F -q 'Installed components do not match Paletide 2.0.0.' \
  "$TMP/menubar-mismatch.out"
for required in \
  VERSION \
  scripts/common-macos.sh scripts/start-dream-skin-macos.sh \
  scripts/pause-dream-skin-macos.sh scripts/status-dream-skin-macos.sh \
  scripts/apply-from-menubar-macos.sh scripts/switch-theme-macos.sh \
  scripts/load-image-theme-macos.sh scripts/injector.mjs \
  scripts/license-check.mjs scripts/license-lease.mjs \
  scripts/theme-schema.mjs scripts/theme-transaction.mjs \
  assets/license-public-key.pem; do
  /bin/mkdir -p "$MENUBAR_INSTALL_ROOT/$(/usr/bin/dirname "$required")"
  /bin/cp "$ROOT/$required" "$MENUBAR_INSTALL_ROOT/$required"
done
[ "$(HOME="$MENUBAR_HOME" "$ROOT/scripts/install-menubar-macos.sh" --print-engine-root)" = \
  "$MENUBAR_INSTALL_ROOT" ]

# Cancellation and timeout must stop the entire shell command tree without
# blocking the SwiftUI main actor.
COMMAND_RUNNER_TEST="$TMP/command-runner-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemeImageValidator.swift" \
  "$ROOT/app/Sources/ThemeCompositionRenderer.swift" \
  "$ROOT/app/Sources/EngineController.swift" \
  "$ROOT/tests/command-runner.test.swift" \
  -o "$COMMAND_RUNNER_TEST"
"$COMMAND_RUNNER_TEST"

# Beginner-facing import guidance is derived from the same safe-area and task
# mode enums that are written into theme.json.
IMPORT_PREVIEW_TEST="$TMP/import-theme-preview-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/tests/import-theme-preview.test.swift" \
  -o "$IMPORT_PREVIEW_TEST"
"$IMPORT_PREVIEW_TEST"

PREVIEW_ANALYSIS_TEST="$TMP/theme-preview-analysis-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemePreviewAnalysis.swift" \
  "$ROOT/tests/theme-preview-analysis.test.swift" \
  -o "$PREVIEW_ANALYSIS_TEST"
"$PREVIEW_ANALYSIS_TEST"

THEME_IMAGE_VALIDATOR_TEST="$TMP/theme-image-validator-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/ThemeImageValidator.swift" \
  "$ROOT/tests/theme-image-validator.test.swift" \
  -o "$THEME_IMAGE_VALIDATOR_TEST"
"$THEME_IMAGE_VALIDATOR_TEST"

ARTWORK_MODEL_TEST="$TMP/theme-artwork-model-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/tests/theme-artwork-model.test.swift" \
  -o "$ARTWORK_MODEL_TEST"
"$ARTWORK_MODEL_TEST"

COMPOSITION_MODEL_TEST="$TMP/theme-composition-model-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/tests/theme-composition-model.test.swift" \
  -o "$COMPOSITION_MODEL_TEST"
"$COMPOSITION_MODEL_TEST"

COMPOSITION_RENDERER_TEST="$TMP/theme-composition-renderer-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemeImageValidator.swift" \
  "$ROOT/app/Sources/ThemeCompositionRenderer.swift" \
  "$ROOT/tests/theme-composition-renderer.test.swift" \
  -o "$COMPOSITION_RENDERER_TEST"
"$COMPOSITION_RENDERER_TEST"

CROP_MATH_TEST="$TMP/theme-crop-math-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemeCropMath.swift" \
  "$ROOT/tests/theme-crop-math.test.swift" \
  -o "$CROP_MATH_TEST"
"$CROP_MATH_TEST"

SETUP_GATE_TEST="$TMP/component-setup-gate-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemeImageValidator.swift" \
  "$ROOT/app/Sources/ThemeCompositionRenderer.swift" \
  "$ROOT/app/Sources/EngineController.swift" \
  "$ROOT/tests/component-setup-gate.test.swift" \
  -o "$SETUP_GATE_TEST"
"$SETUP_GATE_TEST"

THEME_LIBRARY_MERGE_TEST="$TMP/theme-library-merge-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemeImageValidator.swift" \
  "$ROOT/app/Sources/ThemeCompositionRenderer.swift" \
  "$ROOT/app/Sources/EngineController.swift" \
  "$ROOT/tests/theme-library-merge.test.swift" \
  -o "$THEME_LIBRARY_MERGE_TEST"
"$THEME_LIBRARY_MERGE_TEST"

LICENSE_CONTROLLER_TEST="$TMP/license-controller-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/LicenseController.swift" \
  "$ROOT/tests/license-controller.test.swift" \
  -o "$LICENSE_CONTROLLER_TEST"
"$LICENSE_CONTROLLER_TEST"

UPDATE_CONTROLLER_TEST="$TMP/update-controller-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/UpdateController.swift" \
  "$ROOT/tests/update-controller.test.swift" \
  -o "$UPDATE_CONTROLLER_TEST"
"$UPDATE_CONTROLLER_TEST"

APP_MODEL_UPDATE_TEST="$TMP/app-model-update-test"
/usr/bin/xcrun swiftc \
  -swift-version 5 \
  -parse-as-library \
  "$ROOT/app/Sources/Models.swift" \
  "$ROOT/app/Sources/ThemeCompositionRenderer.swift" \
  "$ROOT/app/Sources/ThemeImageValidator.swift" \
  "$ROOT/app/Sources/EngineController.swift" \
  "$ROOT/app/Sources/LicenseController.swift" \
  "$ROOT/app/Sources/UpdateController.swift" \
  "$ROOT/app/Sources/AppModel.swift" \
  "$ROOT/tests/app-model-update.test.swift" \
  -o "$APP_MODEL_UPDATE_TEST"
"$APP_MODEL_UPDATE_TEST"

[ "$(/usr/bin/grep -F -c 'guard requireComponentsReady() else { return }' \
  "$ROOT/app/Sources/AppModel.swift")" -eq 3 ]
[ "$(/usr/bin/grep -F -c 'guard requireLicense() else { return }' \
  "$ROOT/app/Sources/AppModel.swift")" -eq 8 ]
[ "$(/usr/bin/grep -F -c 'title: "在线租约至"' \
  "$ROOT/app/Sources/Views.swift")" -eq 1 ]
[ "$(/usr/bin/grep -F -c 'title: "断网可用至"' \
  "$ROOT/app/Sources/Views.swift")" -eq 1 ]
if /usr/bin/grep -F -q 'title: "当前租约至"' "$ROOT/app/Sources/Views.swift"; then
  printf 'The authorization UI still conflates online lease and offline availability.\n' >&2
  exit 1
fi
if /usr/bin/grep -F -q 'if engine.needsInstallOrUpdate { try await prepareEngine() }' \
  "$ROOT/app/Sources/AppModel.swift"; then
  printf 'Theme actions still install or update components implicitly.\n' >&2
  exit 1
fi
[ "$(/usr/bin/grep -F -c 'Task { [weak self] in await self?.checkForUpdates(manual: false) }' \
  "$ROOT/app/Sources/AppModel.swift")" -eq 1 ]
[ "$(/usr/bin/grep -F -c 'Label("下载更新", systemImage: "arrow.down.circle.fill")' \
  "$ROOT/app/Sources/Views.swift")" -eq 1 ]
[ "$(/usr/bin/grep -F -c 'model.openOfficialWebsite()' \
  "$ROOT/app/Sources/Views.swift")" -eq 1 ]
[ "$(/usr/bin/grep -F -c 'Label("访问官网", systemImage: "arrow.up.right.square")' \
  "$ROOT/app/Sources/Views.swift")" -eq 1 ]
[ "$(/usr/bin/grep -F -c 'case .about: return "关于与更新"' \
  "$ROOT/app/Sources/Models.swift")" -eq 1 ]
[ "$(/usr/bin/grep -F -c 'model.isBusy || (model.selectedSection == .about && model.isCheckingForUpdates)' \
  "$ROOT/app/Sources/Views.swift")" -eq 1 ]

# The customer app must be a signed universal bundle whose embedded engine is
# complete but does not recursively contain development app sources.
TEST_APP="$TMP/Paletide.app"
"$ROOT/scripts/build-macos-app.sh" "$TEST_APP" >/dev/null
[ "$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$TEST_APP/Contents/Info.plist")" = \
  "com.feiaway.paletide" ]
[ "$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$TEST_APP/Contents/Info.plist")" = \
  "$(/usr/bin/tr -d '[:space:]' < "$ROOT/VERSION")" ]
/usr/bin/lipo "$TEST_APP/Contents/MacOS/Paletide" -verify_arch arm64 x86_64
/usr/bin/codesign --verify --deep --strict "$TEST_APP"
[ -f "$TEST_APP/Contents/Resources/AppIcon.icns" ]
[ -x "$TEST_APP/Contents/Resources/engine/scripts/start-dream-skin-macos.sh" ]
[ -f "$TEST_APP/Contents/Resources/engine/scripts/license-check.mjs" ]
[ -f "$TEST_APP/Contents/Resources/engine/scripts/license-lease.mjs" ]
[ -f "$TEST_APP/Contents/Resources/engine/scripts/theme-schema.mjs" ]
[ -f "$TEST_APP/Contents/Resources/engine/scripts/theme-transaction.mjs" ]
[ -f "$TEST_APP/Contents/Resources/engine/assets/license-public-key.pem" ]
[ -f "$TEST_APP/Contents/Resources/engine/ASSET_MANIFEST.json" ]
[ -f "$TEST_APP/Contents/Resources/engine/PRIVACY.md" ]
[ -f "$TEST_APP/Contents/Resources/engine/ASSET_LICENSES.md" ]
[ -f "$TEST_APP/Contents/Resources/engine/THIRD_PARTY_NOTICES.md" ]
[ -f "$TEST_APP/Contents/Resources/engine/references/asset-provenance.md" ]
[ ! -e "$TEST_APP/Contents/Resources/engine/references/generated" ]
[ ! -e "$TEST_APP/Contents/Resources/engine/app" ]
[ ! -e "$TEST_APP/Contents/Resources/engine/scripts/build-release.sh" ]
[ ! -e "$TEST_APP/Contents/Resources/engine/scripts/generate-dmg-background.swift" ]
[ ! -e "$TEST_APP/Contents/Resources/engine/scripts/layout-dmg.applescript" ]
[ ! -e "$TEST_APP/Contents/Resources/engine/scripts/verify-assets.mjs" ]
"$NODE" "$ROOT/tests/packaged-assets-check.mjs" \
  "$TEST_APP/Contents/Resources/engine"

"$ROOT/scripts/doctor-macos.sh" >/dev/null

printf 'PASS: syntax, payload, presets, transactional import, runtime-state safety, config, native app bundle, signature, and doctor checks.\n'
