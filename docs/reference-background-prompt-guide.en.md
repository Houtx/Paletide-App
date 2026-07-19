# Paletide Three-Image Theme Asset Guide

This guide covers the three artwork roles used by Paletide 1.6.0+. Every image
renders beneath native Codex controls and must contain no windows, sidebars,
cards, inputs, text, logos, or watermarks.

Chinese guide: [`reference-background-prompt-guide.md`](./reference-background-prompt-guide.md)

## The Three Artwork Roles

| Role | Release size | Composition |
|---|---|---|
| Home hero `homeHero` | `2400 x 600` source | Actual target is about `5.6:1` and uses `cover`; keep the focal subject intact in its middle horizontal band |
| Home background `homeBackground` | `1920 x 1200` (16:10) | Calm left/center area so native home copy remains readable |
| Task background `taskBackground` | `1920 x 1200` (16:10) | Softer contrast and detail behind conversations, code, and the composer |

All three roles can be derived from one larger 16:10 master or authored
independently. The `2400 x 600` hero is a 4:1 source with crop margin, not an
equal-ratio match for the roughly 5.6:1 target; `cover` removes part of its top
and bottom edges. The importer initially fills all roles from the first
selection; users can replace each one and drag in the proportional preview to
choose the retained region. This crop is non-destructive and does not rewrite
the source image.

Current bundled packs live under `macos/presets/preset-*/`; source masters,
prompts, and derivation records live under `macos/references/generated/`. Each
pack must include `theme.json`, `home-hero.jpg`, `background.jpg`, and
`task-background.jpg`.

## Commercial Asset Rules

Bundled release assets must follow these rules:

1. Prefer team-created, procedurally generated, or clearly licensed abstract artwork.
2. Do not bundle identifiable individuals, public figures, film or animation designs, brand mascots, trademarks, signatures, or protected costume designs.
3. Do not prompt for the signature style of a specific artist, work, brand, or franchise.
4. Archive generation records, source files, and license evidence with each release. Exclude anything with uncertain provenance.
5. User-imported images stay local. The app should ask users to confirm their rights, but it must not redistribute their images.

## Canvas And Composition

Paletide uses `cover`, so different window ratios crop a small amount around the edges.

| Area | Recommended coordinates | Requirement |
|---|---:|---|
| Native-content safe area | `x=0%–52%` | Low information and low contrast; avoid strong lights and dense texture |
| Natural transition | `x=45%–62%` | Blend continuously into the focal area; never look like a split layout |
| Focal safe area | `x=62%–88%` | Place key light, structure, or subject here |
| Vertical safe area | `y=16%–72%` | Keep essential detail away from the title bar and composer |
| Edge protection | At least `8%` | Prevent important content from being cropped |

Each image can store an independent focus. This is a useful starting shape:

```json
{
  "appearance": "auto",
  "image": "background.jpg",
  "art": {
    "focusX": 0.72,
    "focusY": 0.45,
    "safeArea": "left",
    "taskMode": "ambient"
  },
  "artworks": {
    "homeHero": { "image": "home-hero.jpg", "focusX": 0.72, "focusY": 0.5 },
    "homeBackground": { "image": "background.jpg", "focusX": 0.72, "focusY": 0.5 },
    "taskBackground": { "image": "task-background.jpg", "focusX": 0.72, "focusY": 0.5 }
  }
}
```

## Copy-Ready: Generic Abstract Master

```text
Use case: premium abstract desktop wallpaper
Asset type: adaptive application background
Primary request: Create one original, opaque, edge-to-edge 2560 x 1600 wallpaper. Show only the continuous underlying artwork, with no interface or readable text.

Scene: a calm contemporary field of flowing coral-red, warm rose, soft cyan, pearl white, and restrained graphite ribbons. Build layered translucent arcs, fine luminous particles, subtle glass-like refractions, and a gentle sense of motion. Keep the artwork elegant, quiet, and suitable for long work sessions.

Composition: reserve x=0%–52% as a low-detail native-content area with soft midtones and broad atmospheric gradients. Concentrate the main ribbon intersection and the clearest highlights within x=62%–88% and y=20%–68%. Blend through the center as one continuous scene with no vertical seam or split-panel effect. Keep important detail at least 8% from every edge.

Materials and lighting: translucent frosted glass, satin light trails, fine mineral grain, soft volumetric haze, diffused upper-right light, controlled reflections, and enough shadow detail for both light and dark overlays.

Invariants: original abstract artwork, one coherent perspective, no person, no character, no object shaped like a logo, no interface, no readable text, no watermark. Return only the wallpaper.

Avoid: screenshot, software window, title bar, sidebar, navigation, panel, card, button, icon, input box, chat box, code editor, terminal, cursor, device frame, poster layout, typography, letters, words, numbers, logo, signature, watermark, brand mark, mascot, split screen, collage, blank white panel, harsh strobe, crushed shadows.
```

## Generic Template A: Original Background Without People

Replace every bracketed placeholder before use:

```text
Create one original, opaque, edge-to-edge 2560 x 1600 desktop wallpaper.

Environment: [season, landscape, architecture, abstract materials, and mood].
Composition: keep x=0%–52% calm and low-detail for native content. Place the primary focal structure within x=62%–88% and y=16%–72%, at least 8% from every edge. Continue one environment across the full canvas with coherent perspective and no seam.
Materials: [three to six concrete materials and their response to light].
Lighting: [direction, time of day, softness, and atmosphere].
Palette: [four to six colors], with controlled midtones and restrained highlights.

Return only the wallpaper. No person, character, interface, readable text, logo, signature, watermark, brand element, split screen, collage, or blank panel.
```

## Generic Template B: Original Fictional Adult

People-based themes are appropriate only for user customization or artwork with a complete creation record. Bundled releases should continue to prefer backgrounds without people.

```text
Create one original, opaque, edge-to-edge 2560 x 1600 desktop wallpaper featuring one clearly adult fictional person created from scratch.

The person must not resemble any known or supplied individual and must not use a recognizable franchise costume, mascot, trademark, signature accessory, or protected character design. Create an original face, hairstyle, wardrobe, color language, and pose.

Keep x=0%–52% calm and low-detail for native content. Place the complete fictional adult, including face and hands, within x=62%–88% and y=16%–72%, at least 8% from every edge. Use natural anatomy, coherent lighting, and one continuous environment.

Return only the wallpaper. No childlike appearance, duplicate person, malformed hands, interface, readable text, logo, signature, watermark, brand element, split screen, or collage.
```

## Export And Acceptance

Keep drafts outside release directories. Export all three approved theme images
only after they pass these checks:

- `home-hero.jpg` is a `2400 x 600` source with crop margin and its retained
  region is checked in the roughly `5.6:1` hero preview; `background.jpg` and
  `task-background.jpg` are `1920 x 1200`; none has transparent gaps.
- A zoomed inspection finds no text, logo, watermark, interface remnant, or brand-like shape.
- Native text and controls remain readable in both light and dark appearances.
- Essential content survives Paletide's home/task previews and all three crop
  editors at wide and narrow window sizes.
- Source, generation date, tool, and rights notes are archived.
- New themes use a unique `preset-<slug>` ID. Never reuse or rename any of the
  six existing compatibility IDs.

Before release, run the macOS tests and live switching checks to confirm that users can apply, pause, and restore the official appearance.
