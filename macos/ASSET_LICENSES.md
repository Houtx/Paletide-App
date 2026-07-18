# Bundled Asset Licenses

The visual assets listed in `ASSET_MANIFEST.json` were created specifically for Paletide and are distributed as project assets under the MIT License in `LICENSE`.

- `app/AppIcon-1024.png`, `assets/portal-hero.png`, and `presets/preset-romantic-rose/background.jpg` are original model-generated outputs made without image references, people, names, characters, logos, or trademarked source material. Their prompts and derivation are recorded in `references/asset-provenance.md`.
- `assets/dmg-background.png` is deterministically rendered from project-authored AppKit geometry and text; it contains no downloaded artwork or redistributed font files.
- The other five preset backgrounds are deterministic mathematical renders produced by `presets/generate-presets.mjs`; they contain no photos or third-party inputs.
- Apple SF Symbols used by the SwiftUI interface are rendered by macOS APIs and are not redistributed as image files by this project.
- Images imported by a user are not bundled project assets and remain the responsibility of that user or their licensors.

The manifest records provenance and review status; it is not a substitute for legal advice. Public distributors should preserve the manifest and re-review any replacement asset before release.
