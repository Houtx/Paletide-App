# Asset provenance

`ASSET_MANIFEST.json` is the machine-checked inventory for every raster image shipped in the Paletide macOS application. This document records the human-readable creation context. No reference images were supplied to any model-generated asset.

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
- Fallback crop: `assets/portal-hero.png`, SHA-256 `1126e624721b7fdceff148927e1957b7483b0a63066aa66be3a12c2b1307b087`.
- Prompt intent: one continuous 16:9 abstract scene made from ivory paper, frosted glass, and coral/gold/teal satin ribbons, with quiet space for native UI.
- Prompt exclusions: no people, faces, names, characters, text, logos, trademarks, devices, UI, bokeh, or watermark.
- Local derivation: the fallback banner is a center crop derived from the same source. Coral Flow is retained only as the engine fallback artwork; the six user-facing presets were replaced in 1.6.0.

## DMG install background

- Generated locally by `scripts/generate-dmg-background.swift` using AppKit text and geometry primitives only.
- Shipping asset: `assets/dmg-background.png`, SHA-256 `8e37399981a449623771302c2a768abc15cd3a1358c2eef7401679f184b5f98f`.
- Design intent: a fixed Retina Finder background with an explicit left-to-right install arrow, concise Chinese guidance, and the Paletide coral/teal accents.
- Source inputs: no images, fonts, templates, downloaded artwork, or third-party brand assets. The generator uses the macOS system font at build time.
- Reproducibility: the generator source ships with the asset; tests type-check it and verify the output dimensions, while `ASSET_MANIFEST.json` pins the reviewed shipping PNG by SHA-256.

## Three-layer themes

The six 1.6.0 theme masters were generated with the OpenAI built-in image generation tool on 2026-07-18. The user-supplied screenshots were used only to understand UI composition and were not passed to the image generator. Every prompt explicitly excludes text, logos, recognizable characters, brands, and third-party designs. The resulting masters were manually reviewed for those exclusions and for obvious similarity to known commercial properties.

Each source is stored with its complete prompt in `references/generated/<theme>/generation.json`. `references/generated/derive-theme-assets.sh` creates three reviewed JPEGs per source: a 4:1 home hero, a 16:10 home background, and a lower-contrast 16:10 task background. The six preset IDs remain unchanged solely for upgrade compatibility.

| Theme / compatibility ID | Master SHA-256 | Home background | Home hero | Task background |
| --- | --- | --- | --- | --- |
| Cloud Otter / `preset-romantic-rose` | `e2ce9e9dd02e73b98fba1e902b55d1af0a15e100d78cb0ebdb9f7edcdef2ca10` | `2e24aefb881310620d9a403a7dbdf74f027d040988fc1cadd610e7ea8c1f08d1` | `a3f5022855d142b2d4ec26f646f17297d0b7d95e336a2a1d4839bc8d52badfa8` | `d54c2eb9c318d3b09f8e8f2d134650ea5a4ce48b4960c88d09ceee92b3f43ee3` |
| Orbital Harbor / `preset-midnight-aurora` | `0922dee59dd47458aae6b958c9b06751fc8e15fef0445bcc090b66ea8c4dee44` | `4523811e4d742908bbfbbc70481f9211a9441599cea8d8f96fc632a33a7dab00` | `e5f4efaf273b7133c0bf950dd86f5fad12d2422dc660456ccb0dbb15ce7f60b0` | `7cf5c18a47f28419a6151baca3565b68675b3a91c03fdd9ea7942225e26d39fb` |
| Ring Tide / `preset-sakura-dawn` | `f8ac712bd960d766dcea30774c6d17bcb92970fa754976cb6e7830aed854dbf9` | `22ba88d4318f86d44965c99696768b35a0741afe0b71d5de461e754782a4d7c6` | `0703f8b3565b2af116ff20bde3a8bf347fed5d58807df68157005af9551bd187` | `78e2239a34b31b245245926dd3d0e7484264a2dbc62295d4e86b863dc987d1cc` |
| Misty Fir Valley / `preset-amber-dusk` | `c51c579ae4d95b205286d67317e43f31f372124cef55b838283a5aa4d24f6c00` | `5fc4044ef632e896c90e6d71df8b0497438df8c30210d1fc7af7b85842bada6e` | `e1b923dfe1d2c8a9632411d4d8ad88bc6731c184cb252e14f340a8e4dbeddeb2` | `fcdd4f917d916562dd3b45ba25a16fbba92848300c5a35ee6f49bbead8f8988f` |
| Luminous Abyss / `preset-forest-mist` | `9f8d2acfa3b4e596e8ae0dcd7e7b702ce98636e5617bbff475b078b4fc4c1cfe` | `887d48249c5c6af16dccfdd0e72508102c09dace6d0623254044dd41a2cba772` | `0aa172713aad0ede33116f15f66b3e1c467ccd2ad55eaa86af6c99b3995d5616` | `3e48dae28355ffe8615258438f0aa61edb256f8cefb3708b5e0da80ce46b55c6` |
| Paper Atelier / `preset-cyber-neon` | `7c5283bc59dcd303d86e1247360da75ccfd20e752e960d6e91b918e557cce971` | `812800f655271f7abb61ea937587b8665ca5897f857f9f6ef8eac586fc602001` | `30281c3cc3ac4ce9649bec731403ad119d1227f2bba38dbdc225e92608c36261` | `e46faf5328d673b6b7d1e0fa804f803ef1b2f2b14cad7a59d3d030889142db9e` |

## User themes

Images imported through the application are not bundled assets. Users are instructed to import only images they created, licensed, or otherwise have the right to use. Imported pixels remain on the local Mac.
