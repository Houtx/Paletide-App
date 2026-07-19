# Bundled Asset Licenses

The visual assets listed in `ASSET_MANIFEST.json` were created specifically for Paletide and are distributed as project assets under the MIT License in `LICENSE`.

- `app/AppIcon-1024.png` and `assets/portal-hero.png` are original model-generated outputs made without image references, people, names, characters, logos, or trademarked source material. Their prompts and derivation are recorded in `references/asset-provenance.md`.
- `assets/dmg-background.png` is deterministically rendered from project-authored AppKit geometry and text; it contains no downloaded artwork or redistributed font files.
- The 18 files under `presets/preset-*/` are three-layer derivatives of six original theme masters generated for Paletide with the OpenAI built-in image generation tool. No reference images were passed to the generator. Prompts explicitly excluded text, logos, brands, recognizable characters, fictional vehicles, and third-party designs; the outputs passed a manual similarity and commercial-use review.
- Full prompts, source hashes, and local derivation details are preserved under `references/generated/` and summarized in `references/asset-provenance.md`. The user-supplied layout screenshots were not image-generation inputs.
- `presets/generate-presets.mjs` is retained only as a disabled legacy fixture generator and is not the source of the current six bundled themes.
- Apple SF Symbols used by the SwiftUI interface are rendered by macOS APIs and are not redistributed as image files by this project.
- Images imported by a user are not bundled project assets and remain the responsibility of that user or their licensors.

The manifest records provenance and review status; it is not a substitute for legal advice. Public distributors should preserve the manifest and re-review any replacement asset before release.
