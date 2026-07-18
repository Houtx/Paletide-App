# Asset provenance

`ASSET_MANIFEST.json` is the machine-checked inventory for every raster image shipped in the Paletide macOS application. This document records the human-readable creation context. No reference images were supplied to either model-generated asset.

## Application icon

- Generated: 2026-07-18 with the OpenAI built-in image generation tool.
- Source: `references/generated/app-icon-source.png`, SHA-256 `75e43df81c5778be8215dda832ae92e09c39a0a1c32f96cccdcb8a1cba56c476`.
- Shipping source: `app/AppIcon-1024.png`, SHA-256 `8f715c29c47a4a4765a47f39b006c39097074cb7bda5ebec905505d832dded55`.
- Prompt intent: an original macOS utility icon combining a desktop window with a flowing color swatch; warm off-white, graphite, coral, and teal; strong small-size silhouette.
- Prompt exclusions: no people, text, OpenAI/Codex/ChatGPT/Apple marks, third-party logos, trademarked shapes, device mockups, or watermark.
- Local derivation: the 1254 px source was resized to 1024 px with macOS `sips`; build output sizes are generated from that reviewed 1024 px file.

## Coral Flow

- Generated: 2026-07-18 with the OpenAI built-in image generation tool.
- Source: `references/generated/coral-flow-source.png`, SHA-256 `71731991dae27bca8c546fa9d85b2f6da20ee650c178418e060ae6c35a60d4bc`.
- Bundled theme: `presets/preset-romantic-rose/background.jpg`, SHA-256 `de8b5726e76ce5de4d13e33f1dd8f4e41dd81123b38ac3d1954c7639d629f20b`. The preset ID is a legacy compatibility identifier retained for existing installations.
- Fallback crop: `assets/portal-hero.png`, SHA-256 `1126e624721b7fdceff148927e1957b7483b0a63066aa66be3a12c2b1307b087`.
- Prompt intent: one continuous 16:9 abstract scene made from ivory paper, frosted glass, and coral/gold/teal satin ribbons, with quiet space for native UI.
- Prompt exclusions: no people, faces, names, characters, text, logos, trademarks, devices, UI, bokeh, or watermark.
- Local derivation: normalized to a 2560 x 1440 JPEG for the theme; the fallback banner is a center crop derived from the same source.

## DMG install background

- Generated locally by `scripts/generate-dmg-background.swift` using AppKit text and geometry primitives only.
- Shipping asset: `assets/dmg-background.png`, SHA-256 `8e37399981a449623771302c2a768abc15cd3a1358c2eef7401679f184b5f98f`.
- Design intent: a fixed Retina Finder background with an explicit left-to-right install arrow, concise Chinese guidance, and the Paletide coral/teal accents.
- Source inputs: no images, fonts, templates, downloaded artwork, or third-party brand assets. The generator uses the macOS system font at build time.
- Reproducibility: the generator source ships with the asset; tests type-check it and verify the output dimensions, while `ASSET_MANIFEST.json` pins the reviewed shipping PNG by SHA-256.

## Procedural themes

The following backgrounds are deterministic mathematical renders created by `presets/generate-presets.mjs` using only project-authored color and geometry specifications, Node.js buffers, zlib, and the macOS JPEG encoder. They contain no photographs, people, logos, or third-party inputs. Re-running the generator produces byte-identical images.

| Theme | SHA-256 |
| --- | --- |
| Midnight Aurora | `12cc39e8fda79c98f325f2e4e5da70597122c11d3725947b809038429e33422d` |
| Sakura Dawn | `ae63c486b5a211fc818348896ce947e569d8d300987640817021816a4ebd07ab` |
| Amber Dusk | `663a3e887cbbae6b09e12f15bce1eea23675652a0a32535324553aeb99ffb2a6` |
| Forest Mist | `9a41440a97253c26d031148729303186e8472603715f14ee2356090a30afb7d5` |
| Cyber Neon | `960935a4a74c050f9c7b88a57ab79177a129bd28df3a40f5079c48026c37b093` |

## User themes

Images imported through the application are not bundled assets. Users are instructed to import only images they created, licensed, or otherwise have the right to use. Imported pixels remain on the local Mac.
