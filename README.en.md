# Paletide

<p align="center">
  <a href="./README.md">中文</a> · <strong>English</strong>
</p>

<p align="center">
  <strong>Let color move through your workspace.</strong><br>
  An unofficial theme tool for the Codex / ChatGPT macOS desktop app · Local processing · No official package mutation
</p>

<p align="center">
  Three scenes, one mood · Code with atmosphere
</p>

<p align="center">
  Unofficial. Does not modify <code>.app</code> / <code>app.asar</code> / WindowsApps.
</p>

<p align="center">
  <a href="https://github.com/Houtx/Paletide-App"><code>Houtx/Paletide-App</code></a>
</p>

## Get the source

The GitHub repository is [`Houtx/Paletide-App`](https://github.com/Houtx/Paletide-App) and is currently private. Sign in with an authorized GitHub account before cloning it:

```bash
git clone https://github.com/Houtx/Paletide-App.git
cd Paletide-App
```

## Bundled themes

The macOS release includes six three-image themes with no identifiable people,
existing characters, or third-party marks: **云窝小獭** (cute animal),
**轨道星港** (spacecraft), **环潮远境** (planet), **雾杉晨谷** (landscape),
**深海流萤** (underwater), and **纸境工坊** (paper art). Existing `preset-*`
IDs remain only as in-place upgrade identifiers.

Each pack contains a home hero/banner, a home background, and a task-page
background. All 18 images are original assets generated for Paletide without
reference-image input. Every shipped visual records its source, purpose,
SHA-256, license, and commercial-use review in
[`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json). See
[`macos/ASSET_LICENSES.md`](./macos/ASSET_LICENSES.md) and
[`macos/references/asset-provenance.md`](./macos/references/asset-provenance.md)
for the human-readable rights record.

Install from the repo and switch in one command on macOS. The script and engine
names below are retained as `legacy compatibility` paths for existing installs:

```bash
cd macos
./scripts/install-dream-skin-macos.sh --no-launch
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh \
  --id preset-romantic-rose
```

Windows has a persistent local theme store and system-tray controls. Its
compatibility implementation remains on the single-image workflow and does not
yet include the macOS 1.6.0 three-image editor. For the first repo-based setup,
use the scripts below; their filenames are retained for `legacy compatibility`:

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\scripts\install-dream-skin.ps1
powershell -ExecutionPolicy Bypass -File .\windows\scripts\start-dream-skin.ps1
```

On macOS, the default Standard Theme Studio starts with one image across all
three artwork slots, then lets each slot be replaced, cropped, color-adjusted,
and paired with glass, glow, and lightweight motion effects. Paletide 2.0 also
adds a separate Designer Mode for local image, decorative-text, and shape
layers, wide and compact compositions, a managed header decoration, and a
composer corner decal. It never replaces native Codex navigation, copy, icons,
or interactions. Drafts only affect Paletide's preview until the user explicitly
saves and applies. User imports and editable composition sources stay local;
users remain responsible for copyright, likeness, font, and trademark clearance.

## What it does

- **Real UI** — Sidebar, cards, project picker, and input stay native. Not a fake full-window screenshot.
- **Three artwork roles** — Home hero, home background, and task background are composed separately above the native interactive UI.
- **Designer Mode** — Compose transparent artwork, decorative text, and shapes from templates or a blank canvas with separate wide and compact layouts.
- **Theme Studio** — Edit or duplicate themes with independent artwork adjustments, automatic or manual palettes, glass materials, and bounded motion effects.
- **Live preview** — Inspect home/task and light/dark states without changing the running Codex theme until explicitly applied.
- **Backward compatible** — Existing single-image themes automatically reuse that image for all three roles.
- **Saved themes** — Switch local themes from the macOS menu bar or Windows system tray.
- **Restorable** — One-click restore to the stock look.
- **Safer path** — Local-loopback CDP inject only. No official binary or signature changes.

## Quick start

Platform scripts are ready. Paletide's primary product is the native macOS app;
the Windows directory remains as a compatibility implementation.

| Platform | Dir | Entry |
|------|------|------|
| Apple Silicon / Intel Mac | [`macos/`](./macos/) | `Paletide.app` (recommended) |
| Windows | [`windows/`](./windows/) | `legacy compatibility`: `scripts/install-dream-skin.ps1` → `start-dream-skin.ps1` |

More detail:

- Mac: [`macos/README.md`](./macos/README.md)
- Windows: [`windows/SKILL.md`](./windows/SKILL.md)
- Paths: [`docs/platforms.md`](./docs/platforms.md)
- Copy-ready reference prompt guide: [`docs/reference-background-prompt-guide.en.md`](./docs/reference-background-prompt-guide.en.md)
- Project notes: [`docs/PROJECT.md`](./docs/PROJECT.md)

Official macOS artifacts use `paletide-macos-v<version>.dmg` and
`paletide-macos-v<version>.zip`. Historical scripts and local data directories
remain compatible, but they are not the current product name.

## Feedback & contributions

- **Issues:** Use the [issue templates](./.github/ISSUE_TEMPLATE/) (bug / feature). Blank issues are disabled. Please try Verify / Restore self-checks before filing bugs.
- **PRs:** Follow the [PR template](./.github/pull_request_template.md) — describe the change and tick the self-checks you actually ran (e.g. `macos/tests/run-tests.sh`, verify / restore).

## Safety

- CDP binds `127.0.0.1` only — avoid untrusted local processes while the theme runs.
- Does not touch the official install directory or code signature.
- **Never** rewrites API Key / Base URL; relay and theme stay separate.

## License

- See [`LICENSE`](./LICENSE) (MIT) and [`macos/NOTICE.md`](./macos/NOTICE.md)
- Unofficial; Codex and related rights belong to their owners.
- Bundled visuals must be listed and commercially reviewed in [`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json); user-imported artwork is not licensed with the software.

---

Star it, pick a look, and let Paletide shape today's workspace.
