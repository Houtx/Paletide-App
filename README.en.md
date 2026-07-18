# Paletide

<p align="center">
  <a href="./README.md">中文</a> · <strong>English</strong>
</p>

<p align="center">
  <strong>Let color move through your workspace.</strong><br>
  An unofficial theme tool for the Codex / ChatGPT macOS desktop app · Local processing · No official package mutation
</p>

<p align="center">
  One image, one mood · Code with atmosphere
</p>

<p align="center">
  Unofficial. Does not modify <code>.app</code> / <code>app.asar</code> / WindowsApps.
</p>

## Bundled themes

The release includes six themes with no people or third-party marks: the
original generated **Coral Flow / 珊瑚流光** theme and five deterministic
procedural themes: **Midnight Aurora, Sakura Dawn, Amber Dusk, Forest Mist,**
and **Cyber Neon**. `preset-romantic-rose` remains the `legacy compatibility`
internal ID; its user-facing name is Coral Flow.

Coral Flow is original abstract artwork generated for this project. The other
five themes are produced by the repository's deterministic generator. Every
shipped visual records its source, purpose, SHA-256, license, and commercial-use
review in [`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json). See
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

Windows has a persistent local theme store and system-tray controls, and seeds
the same Coral Flow preset. For the first repo-based setup, use the scripts
below; their filenames are retained for `legacy compatibility`:

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\scripts\install-dream-skin.ps1
powershell -ExecutionPolicy Bypass -File .\windows\scripts\start-dream-skin.ps1
```

After launch, switch directly through **已保存主题 → 珊瑚流光**; no cross-folder
manual import is required. **更换背景图** still imports your own UI-free
wallpaper, which can then be saved for one-click switching. User imports stay
local and are not covered by the bundled-asset manifest; users remain
responsible for copyright, likeness, and trademark clearance before sharing a
custom theme.

## What it does

- **Real UI** — Sidebar, cards, project picker, and input stay native. Not a fake full-window screenshot.
- **Continuous wallpaper** — One 16:9 image spans the full window; adaptive focus, safe-area, and route treatment keep native content readable.
- **Swappable art** — Drop in a UI-free image you like and it becomes your theme.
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
