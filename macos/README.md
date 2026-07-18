# Paletide

An unofficial, local-first macOS theme studio for the **official Codex Desktop** app.

The name combines **palette** and **tide**: a changing flow of color that users
can apply to their workspace, pause, replace, or fully restore at any time.

Turn an image you like into one continuous full-window Codex theme. The same wallpaper runs beneath the native sidebar and main surface, while route-aware translucency keeps home, task, plugin, scheduled-task, and pull-request controls fully interactive and readable.

This project injects through **local loopback CDP**. It does **not** modify the official `.app`, `app.asar`, or code signature.

> Not affiliated with OpenAI. Codex is a trademark of its respective owners.

## Requirements

- macOS
- Official Codex Desktop installed and launched at least once (`~/.codex/config.toml` exists)
- No global Node.js install required (uses Codex’s signed bundled Node after validation)

## Native app (recommended)

The notarized macOS release ships as **Paletide.app** inside
`paletide-macos-v<version>.dmg`. It
provides a native theme gallery, built-in previews, local image import,
composition controls, status, diagnostics, pause, and one-click restoration
without Terminal or SwiftBar.

Open the DMG, drag the app to Applications, then launch it. On first use, click
**安装组件**. The app confirms before any Codex restart and keeps imported
images on the local Mac.

## Script workflow (maintainers)

```bash
# 1) Optional checks (needs the installed Codex/ChatGPT.app bundled Node)
./tests/run-tests.sh

# 2) Install to the stable path and create Desktop launchers
./scripts/install-dream-skin-macos.sh --no-launch

# 3) Switch to the original Coral Flow preset, or import your own pure background
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh --id preset-romantic-rose
# ~/.codex/codex-dream-skin-studio/scripts/customize-theme-macos.sh

# 4) Start/re-apply, verify, or restore via Desktop:
#    Paletide.command
#    Paletide - Customize.command
#    Paletide - Verify.command
#    Paletide - Restore.command

# 5) Optional: menu bar (SwiftBar) — apply, pause, import, and switch
./Install\ Menu\ Bar.command
# Look for Paletide in the top-right menu bar
```

Install location after step 2:

| Item | Path |
| --- | --- |
| Engine | `~/.codex/codex-dream-skin-studio` (legacy compatibility path) |
| State / logs / user images | `~/Library/Application Support/CodexDreamSkinStudio` (legacy compatibility path) |
| Theme backup | under Application Support (`theme-backup.json`) |

The two paths above, the `dream-skin` script/CSS names, the
`CodexDreamSkinStudio` module name, the `data-dream-*` DOM namespace, and the
`preset-romantic-rose` preset ID are intentionally retained as **legacy
compatibility identifiers**. They preserve installed components, user themes,
saved state, and upgrade behavior. They are not the current product name; do
not rename or delete them manually.

## Release packages

For local QA, run the default build. Its directory and filenames are marked
`local-test-not-for-distribution`, and it is not notarized:

```bash
./scripts/build-release.sh
# release/v<version>/local-test/
```

`build-client-release.sh` is a convenience copy wrapper around the same gate.
In local mode it only accepts filenames containing
`local-test-not-for-distribution`; its default is safe for local QA:

```bash
./scripts/build-client-release.sh
```

For a customer-facing release, first store App Store Connect credentials in a
Keychain profile, then enable the formal distribution gate. Successful formal
builds produce `paletide-macos-v<version>.zip` and
`paletide-macos-v<version>.dmg`:

```bash
xcrun notarytool store-credentials paletide-release

DISTRIBUTION=1 \
CODE_SIGN_IDENTITY='Developer ID Application: Publisher Name (TEAMID)' \
NOTARY_PROFILE='paletide-release' \
./scripts/build-release.sh
# release/v<version>/distribution/
```

Formal mode cannot skip tests. It requires a valid Developer ID Application
identity, signs and verifies the app, submits it for notarization, staples and
validates its ticket, and checks it with Gatekeeper. It then packages the
stapled app, signs/notarizes/staples the DMG, performs a second Gatekeeper
assessment, and only then publishes the ZIP, DMG, and two-entry
`SHA256SUMS.txt`. Any failure stops the build before the distribution directory
is updated. Each version and build channel has its own directory, so an older
package cannot enter the current checksum manifest.

To place one formally gated artifact at a custom customer path, use the wrapper
with the same credentials:

```bash
DISTRIBUTION=1 \
CODE_SIGN_IDENTITY='Developer ID Application: Publisher Name (TEAMID)' \
NOTARY_PROFILE='paletide-release' \
./scripts/build-client-release.sh "$HOME/Desktop/paletide-macos-v1.5.1.dmg"
```

The `.app` contains the universal SwiftUI frontend, runtime engine, and all
bundled presets. Never distribute output from the local-test channel.

## How it works (security boundary)

1. Discover `com.openai.codex` and validate signature / Team ID / arch / bundled Node.
2. Start Codex via user `launchd` with CDP bound to `127.0.0.1` only.
3. Accept the debug port only when it belongs to Codex (or a legitimate child).
4. Inject only into expected `app://` renderer targets.
5. Resolve the selected theme and image to real paths, then enforce 16 MB,
   `16384px`-per-side, and 50-megapixel limits before injection.
6. Keep a small injector alive across reloads and route changes.
7. Pause/Restore stops the injector only when PID, executable, script path, and
   start time match the recorded job; a stop failure preserves state and aborts.
8. Config backup/restore requires Codex to be closed, strict UTF-8, an operation
   lock, same-directory atomic replacement, and an unchanged-byte check.

CDP is powerful and unauthenticated on loopback. Prefer Restore when you are done theming.

## Bundled presets

A fresh install seeds one original generated theme plus five deterministic
procedural themes into your theme library. **珊瑚流光 / Coral Flow** is the
user-facing name of the backward-compatible `preset-romantic-rose` ID:

```bash
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh --id preset-romantic-rose
```

Coral Flow is original abstract artwork generated for this project and contains
no people, character likenesses, or third-party marks. Its pack contains a
`2560 × 1440` JPEG and theme metadata. The internal ID is intentionally kept so
existing installations and saved selections continue to work.

The other five presets — **午夜极光 / 樱粉晨曦 / 琥珀黄昏 / 森野薄雾 /
赛博霓虹** — are generated procedurally (pure Node + zlib, no photos, no
third-party art or likeness) by `presets/generate-presets.mjs`. Apply one
directly, for example:

```bash
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh --id preset-midnight-aurora
```

Seeding is idempotent and only manages `preset-*` packs — your own `custom-*`
themes from “换一张图” are never touched. If no active theme exists yet, install
starts from the neutral **Midnight Aurora** preset; it never overwrites an
existing active theme.

Every visual shipped in the app, including the application icon, fallback
banner, Coral Flow, and the five procedural themes, is recorded in
[`ASSET_MANIFEST.json`](./ASSET_MANIFEST.json) with its SHA-256, source method,
rights evidence, license, and commercial-use review. See
[`ASSET_LICENSES.md`](./ASSET_LICENSES.md) and
[`references/asset-provenance.md`](./references/asset-provenance.md) for the
human-readable record. User-imported images stay local and are not covered by
the bundled-asset license.

To contribute a preset, see [`presets/README.md`](./presets/README.md).

## Image guidelines

- PNG / JPEG / HEIC / TIFF / WebP (macOS readable)
- Source ≤ 50 MB; prepared file ≤ 16 MB, ≤ 16384 px per side, and ≤ 50 MP
- `2560 × 1440` (16:9) is the recommended master size; width ≥ 2000 px minimum
- Keep roughly the left 50%–58% calm and low-contrast for native home content;
  place the subject in the right 58%–88% without touching the edge
- Use pure edge-to-edge background art only: no window chrome, sidebar, cards,
  buttons, composer, readable text, logo, or watermark
- The prompt-ready composition template and negative prompt live in
  [`docs/reference-background-prompt-guide.md`](../docs/reference-background-prompt-guide.md)

## Adaptive image themes

The renderer treats every image as a theme input instead of assuming a fixed
character palette. It downsamples the image in a local Canvas to estimate
brightness, accent color, visual focus, left/right safe area, and aspect ratio.
The pixels stay in the Codex renderer; there is no upload or external API call.
If Canvas analysis is unavailable, the theme falls back to a safe default and
the detected Codex shell/OS appearance.

Theme metadata is optional. The defaults are deliberately adaptive:

```json
{
  "appearance": "auto",
  "art": {
    "focusX": 0.72,
    "focusY": 0.45,
    "safeArea": "auto",
    "taskMode": "auto"
  }
}
```

- `appearance`: `auto`, `light`, or `dark`. `auto` follows the native
  Codex/ChatGPT or OS appearance; an explicit value wins. Image luminance
  still informs palette and composition, but never overrides the user's UI mode.
- `art.focusX` / `art.focusY`: normalized `0..1` coordinates used for
  `background-position` (left/top is `0`, right/bottom is `1`).
- `art.safeArea`: `auto`, `left`, `right`, `center`, or `none`. Automatic mode
  finds the lower-information side so native home content does not cover the
  subject. Use `none` when the artwork should fill the composition evenly.
- `art.taskMode`: `auto`, `ambient`, `banner`, or `off`. Ultra-wide art
  automatically uses a full-width task banner with a vertical fade; standard
  art uses a quieter ambient layer. `off` removes the task-page artwork while
  leaving the rest of the theme active.

The image-derived palette is used unless a theme explicitly supplies color
fields. Explicit art metadata (`focusX`, `focusY`, `safeArea`, `taskMode`) has
the same priority over automatic inference. The home route remains expressive;
task routes keep native content, cards, composer, and code readable above the
image layer.

CLI example:

```bash
~/.codex/codex-dream-skin-studio/scripts/customize-theme-macos.sh \
  --image "/path/to/image.png" \
  --name "My theme" \
  --accent "#7cff46" \
  --secondary "#36d7e8" \
  --highlight "#642a8c"
```

To tune composition without changing the image, pass the adaptive fields to
the image loader:

```bash
~/.codex/codex-dream-skin-studio/scripts/load-image-theme-macos.sh \
  --file "/path/to/image.png" \
  --appearance auto \
  --focus-x 0.72 --focus-y 0.45 \
  --safe-area left --task-mode banner
```

Reset to the bundled abstract demo:

```bash
~/.codex/codex-dream-skin-studio/scripts/customize-theme-macos.sh --reset-demo
```

## License

MIT — see `LICENSE`. The reviewed project assets listed in
`ASSET_MANIFEST.json` are included under the project asset terms. Additional
notices in `NOTICE.md` cover trademarks, runtime Node, user-provided artwork,
and third-party rights.

## What this is not

- Not an OpenAI product and not a fork of Codex source
- Not a way to patch or rebrand the official binary
- Not a Windows build (see `../windows/`)
- Not an API proxy: theming does not change model providers or API keys

If you use a third-party API relay, configure it separately — keep theme install and API config as two explicit steps.
