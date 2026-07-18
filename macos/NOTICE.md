# Notices

Paletide is an **unofficial** customization project and is **not affiliated with, endorsed by, or sponsored by OpenAI**.

## Software license

The MIT License in `LICENSE` applies to the software source code and the reviewed project assets listed in `ASSET_MANIFEST.json`.

It does **not** grant rights to:

- OpenAI or Codex trademarks, product names, logos, or trade dress
- Official Codex / ChatGPT application binaries, `.app` bundles, or `app.asar`
- Any user-supplied images or third-party artwork you drop into a theme
- Character likenesses, franchise art, or celebrity imagery

## Bundled artwork

Every visual file shipped in the application must be present in `ASSET_MANIFEST.json`, retain its recorded SHA-256, and be approved for bundled commercial use. The current set contains no people, character likenesses, or third-party logos. See `ASSET_LICENSES.md` and `references/asset-provenance.md` for the human-readable record.

## Runtime

This project does not redistribute Node.js. At runtime it validates and uses the Node.js executable already signed and bundled inside the user's official Codex desktop application.

## Security model

Themes are applied through Chromium DevTools Protocol on **loopback only**. While a themed session is running, treat the local debugging port as sensitive: do not run untrusted local software that could attach to it. Use the application's Restore Official Appearance action to tear down the themed session and debugging port.
