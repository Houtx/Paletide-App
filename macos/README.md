# Paletide

An unofficial, local-first macOS theme studio for the **official Codex Desktop** app.

The name combines **palette** and **tide**: a changing flow of color that users
can apply to their workspace, pause, replace, or fully restore at any time.

Compose a home hero, home background, and task-page background into one Codex
theme. Route-aware translucency keeps home, task, plugin, scheduled-task, and
pull-request controls fully interactive and readable above the artwork.

This project injects through **local loopback CDP**. It does **not** modify the official `.app`, `app.asar`, or code signature.

> Not affiliated with OpenAI. Codex is a trademark of its respective owners.

## Requirements

- macOS
- Official Codex Desktop installed and launched at least once (`~/.codex/config.toml` exists)
- No global Node.js install required (uses Codex’s signed bundled Node after validation)
- Internet access for first-time license activation and periodic license renewal

## Native app (recommended)

The public macOS release ships as **Paletide.app** inside the stable
`paletide-macos.dmg` download. Maintainer build outputs remain versioned. The app
provides a native theme gallery, six bundled themes, three-image import, live
proportional crop previews with draggable focus, status, diagnostics, pause,
and one-click restoration without Terminal or SwiftBar.

Open the DMG, drag the app to Applications, then launch it. The first activation
must be completed online with a valid license code. After activation, click
**安装组件**. The app confirms before any Codex restart and keeps imported
images on the local Mac.

## Updates

On launch, Paletide checks the latest release metadata in the background. The
**About & Updates** page also provides a manual check. Both actions make an
ordinary HTTPS GET request to
`https://api.github.com/repos/Houtx/Paletide-App-Public-Release/releases/latest`.
GitHub can see the connecting IP address and standard HTTPS request metadata.
The request does not include the license code, installation or device ID, theme
artwork, custom-theme data, or Codex conversations.

When an update is available, Paletide can open only this fixed download URL in
the default browser:

`https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg`

Paletide does not download, execute, or replace the application automatically.
After downloading, quit Paletide, open the DMG, drag `Paletide.app` to
Applications, and confirm that Finder should replace the existing copy.

A currently published DMG may not yet use an Apple Developer ID signature or
Apple notarization. If macOS blocks the app, first try to open it once, then go
to **System Settings > Privacy & Security**, scroll to **Security**, and click
**Open Anyway** ("仍要打开") for Paletide. Authenticate and confirm **Open**.
Do not disable Gatekeeper globally or use `xattr` to remove quarantine data.

## License activation and privacy

Paletide stores the license code in the macOS Keychain. License checks send the
license code, an anonymous installation ID, product ID, app version, and a fresh
random nonce over HTTPS to
`https://license.haoyunqiankun.com/v1/check`. As with a normal HTTPS connection,
the server can see the connecting IP address. Paletide does not use this request
to upload theme artwork or custom themes.

A successful check returns a signed lease. While Paletide is running, it attempts
an online renewal every 15 minutes. The signed cache supports up to 48 hours of
offline use, bounded by the license's own expiration date. The authorization page
shows the online lease expiry and offline deadline separately. Removing the
license on this Mac clears the local Keychain entry only. It does not release the
corresponding server-side device slot, so users replacing a Mac should ask the
seller to release the old device.

## Script workflow (maintainers)

```bash
# 1) Optional checks (needs the installed Codex/ChatGPT.app bundled Node)
./tests/run-tests.sh

# 2) Install to the stable path and create Desktop launchers
./scripts/install-dream-skin-macos.sh --no-launch

# 3) Switch to the 云窝小獭 preset, or import your own artwork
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
./scripts/build-client-release.sh "$HOME/Desktop/paletide-macos-v1.8.0.dmg"
```

The `.app` contains the universal SwiftUI frontend, runtime engine, and all
bundled presets. Never distribute output from the local-test channel.

## How it works (security boundary)

1. Discover `com.openai.codex` and validate signature / Team ID / arch / bundled Node.
2. Start Codex via user `launchd` with CDP bound to `127.0.0.1` only.
3. Accept the debug port only when it belongs to Codex (or a legitimate child).
4. Inject only into expected `app://` renderer targets.
5. Resolve every selected theme image to a real path, then enforce 16 MB per
   image, 32 MB aggregate, `16384px`-per-side, and 50-megapixel limits before
   injection.
6. Keep a small injector alive across reloads and route changes.
7. Pause/Restore stops the injector only when PID, executable, script path, and
   start time match the recorded job; a stop failure preserves state and aborts.
8. Config backup/restore requires Codex to be closed, strict UTF-8, an operation
   lock, same-directory atomic replacement, and an unchanged-byte check.

CDP is powerful and unauthenticated on loopback. Prefer Restore when you are done theming.

## Bundled presets

A fresh install seeds six original three-image themes into the theme library:
**云窝小獭, 轨道星港, 环潮远境, 雾杉晨谷, 深海流萤,** and **纸境工坊**. They cover cute
animal, spacecraft, planet, landscape, underwater, and paper-art categories.
The six existing `preset-*` IDs remain as upgrade compatibility identifiers;
for example, `preset-romantic-rose` now selects 云窝小獭:

```bash
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh --id preset-romantic-rose
```

Each pack contains `home-hero.jpg` (`2400 × 600` source with crop margin), `background.jpg`
(`1920 × 1200`), `task-background.jpg` (`1920 × 1200`), and metadata.
All 18 images are original Paletide-specific generated assets made without
reference-image input. They contain no Codex UI, people, text, logos, or
watermarks. Apply another pack directly, for example:

```bash
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh --id preset-midnight-aurora
```

Seeding is idempotent and only manages `preset-*` packs — your own `custom-*`
themes are never touched. If no active theme exists yet, install starts from
**轨道星港**; it never overwrites an existing active theme.

Every visual shipped in the app, including the application icon, fallback
banner, and six three-image themes, is recorded in
[`ASSET_MANIFEST.json`](./ASSET_MANIFEST.json) with its SHA-256, source method,
rights evidence, license, and commercial-use review. See
[`ASSET_LICENSES.md`](./ASSET_LICENSES.md) and
[`references/asset-provenance.md`](./references/asset-provenance.md) for the
human-readable record. User-imported images stay local and are not covered by
the bundled-asset license.

To contribute a preset, see [`presets/README.md`](./presets/README.md).

## Image guidelines

- PNG / JPEG / HEIC / TIFF / WebP (macOS readable)
- Each source ≤ 50 MB; each prepared file ≤ 16 MB; unique prepared images
  ≤ 32 MB in total; each image ≤ 16384 px per side and ≤ 50 MP
- Home hero source: `2400 × 600`, with enough crop margin for the actual
  approximately `5.6:1` home container. Home and task backgrounds:
  `1920 × 1200` (16:10). A larger 16:10 master can derive all three roles.
- The hero uses `cover`; use the draggable crop preview to choose which part of
  the 4:1 source remains visible in the wider target container.
- Keep roughly the left 50%–58% calm and low-contrast for native home content;
  place the subject in the right 58%–88% without touching the edge
- Use pure edge-to-edge background art only: no window chrome, sidebar, cards,
  buttons, composer, readable text, logo, or watermark
- The prompt-ready composition template and negative prompt live in
  [`docs/reference-background-prompt-guide.md`](../docs/reference-background-prompt-guide.md)

## Three-image and adaptive themes

The native importer initially fills all three roles from the first selected
image. Users can then replace each role independently, switch between home and
task previews, and drag within the proportional crop editor to set a normalized
focus point. Cropping is non-destructive: Paletide stores `focusX` / `focusY`
and the renderer uses CSS `cover`. Editing updates only the local Paletide
preview; Codex receives the theme after **导入并应用** is confirmed.

Image analysis remains local. Paletide downsamples artwork to estimate
brightness, accent color, visual focus, left/right safe area, and aspect ratio.
No image is uploaded or sent to the license service. License checks use only the
limited activation data described above.

Theme metadata is optional. The defaults are deliberately adaptive:

```json
{
  "appearance": "auto",
  "image": "background.jpg",
  "art": {
    "focusX": 0.72,
    "focusY": 0.45,
    "safeArea": "auto",
    "taskMode": "auto"
  },
  "artworks": {
    "homeHero": { "image": "home-hero.jpg", "focusX": 0.72, "focusY": 0.5 },
    "homeBackground": { "image": "background.jpg", "focusX": 0.72, "focusY": 0.5 },
    "taskBackground": { "image": "task-background.jpg", "focusX": 0.72, "focusY": 0.5 }
  }
}
```

- `appearance`: `auto`, `light`, or `dark`. `auto` follows the native
  Codex/ChatGPT or OS appearance; an explicit value wins. Image luminance
  still informs palette and composition, but never overrides the user's UI mode.
- `art.focusX` / `art.focusY`: legacy normalized `0..1` coordinates used when
  a theme has no role-specific focus (left/top is `0`, right/bottom is `1`).
- `art.safeArea`: `auto`, `left`, `right`, `center`, or `none`. Automatic mode
  finds the lower-information side so native home content does not cover the
  subject. Use `none` when the artwork should fill the composition evenly.
- `art.taskMode`: `auto`, `ambient`, `banner`, or `off`. Ultra-wide art
  automatically uses a full-width task banner with a vertical fade; standard
  art uses a quieter ambient layer. `off` removes the task-page artwork while
  leaving the rest of the theme active.
- `artworks.homeHero`, `artworks.homeBackground`, and
  `artworks.taskBackground`: optional macOS role-specific image and focus data.
  Root `image` remains the home-background fallback for older components.

Themes created before 1.6.0 remain valid. When `artworks` is absent, the root
`image` and legacy focus are reused for all three roles.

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
  --home-hero-file "/path/to/home-hero.png" \
  --home-background-file "/path/to/home-background.png" \
  --task-background-file "/path/to/task-background.png" \
  --appearance auto \
  --home-hero-focus-x 0.72 --home-hero-focus-y 0.45 \
  --home-background-focus-x 0.68 --home-background-focus-y 0.5 \
  --task-background-focus-x 0.62 --task-background-focus-y 0.5 \
  --safe-area left --task-mode banner
```

The legacy `--file` and `--focus-x/y` single-image form remains supported.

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
