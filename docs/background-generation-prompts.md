# Paletide 候选主图提示词（非当前内置素材源）

本文件保留旧的抽象候选概念，可用于生成新主题的 16:10 纯主图，但**不是 1.6.0 六套内置主题的素材来源**。当前内置素材的完整提示词、源图和派生记录位于 `macos/references/generated/`。

旧兼容路径说明：

- `legacy compatibility` 主题路径：`macos/presets/preset-romantic-rose/`
- `legacy compatibility` 安全源图路径：`docs/images/presets/romantic-rose-source.png`
- 目录和源图文件名只是历史 `legacy compatibility` 记录，不代表当前内置主题内容或展示名

## 通用生成合约

将下面这段放在每个提示词的开头：

```text
Create one new original, opaque, edge-to-edge 2560 x 1600 desktop wallpaper. Return only the underlying artwork.

The result must be independently composed and must not reproduce any supplied interface, logo, brand identity, recognizable individual, franchise design, mascot, or artist's signature style. If a reference image is supplied, use it only for broad palette, lighting, material, and composition. Never trace it, erase elements from it, or retain its pixels.

Reserve x=0%–52% as a calm, low-detail area for native application content. Keep the main visual structure within x=62%–88% and y=16%–72%, with all essential detail at least 8% from every edge. Build one continuous scene with coherent light and depth; no vertical seam or split layout.
```

通用排除词：

```text
Avoid: screenshot, UI, UX, GUI, software window, title bar, sidebar, navigation, dashboard, panel, card, rounded rectangle, button, icon, input box, composer, chat box, code editor, terminal, cursor, device frame, poster layout, typography, letters, words, numbers, logo, signature, watermark, brand mark, mascot, recognizable person, copyrighted character, split screen, collage, blank white panel.
```

## 01. 珊瑚流光

适合作为默认商业主题，抽象、安静、兼容浅色与暗色界面。

```text
Use case: premium abstract workspace wallpaper.

Scene: an original contemporary flow field made from broad coral-red and warm-rose ribbons crossing translucent soft-cyan arcs. Add pearl-white atmospheric layers, restrained graphite depth, fine luminous mineral dust, and subtle glass refraction. The motion should feel calm and deliberate, like light moving through layered fabric and frosted glass.

Composition: keep the left 52% quiet with broad midtone gradients and only a few soft lines. Concentrate the clearest ribbon intersection and controlled highlights within x=64%–84% and y=24%–62%. Let every layer continue naturally through the center without forming a panel or border.

Materials: frosted glass, satin light trails, fine mineral grain, translucent resin, and soft volumetric haze.

Lighting: diffused light from the upper right, restrained bloom, readable shadow detail, and no harsh hotspot.

Palette: coral red, warm rose, soft cyan, pearl white, and restrained graphite.

Invariants: abstract artwork only, no person, no character, no recognizable object, no text, no interface, no logo, and no watermark.
```

## 02. 午夜极光

```text
Use case: quiet dark workspace wallpaper.

Scene: a deep neutral night field with original teal and green aurora curtains, sparse silver particles, distant mist, and subtle charcoal terrain contours. Keep the atmosphere refined and low-noise rather than theatrical.

Composition: maintain a calm charcoal-to-deep-green gradient across the left 52%. Place the brightest aurora fold within x=66%–84% and y=18%–58%. Preserve midtone detail so native controls remain legible.

Materials: atmospheric haze, soft cloud vapor, distant matte terrain, and fine suspended particles.

Lighting: diffuse aurora glow with no blown highlights or pure-black dead zones.

Palette: charcoal, deep green, teal, muted cyan, and restrained silver.

Invariants: landscape atmosphere only, no person, building, vehicle, text, interface, logo, or watermark.
```

## 03. 樱粉晨曦

```text
Use case: soft light workspace wallpaper.

Scene: an original abstract dawn made from pale pink mist, warm ivory light, translucent paper-like layers, subtle pearl grain, and a few flowing berry-colored accents. Do not include flowers, symbols, or recognizable objects.

Composition: keep x=0%–52% as a calm warm-ivory-to-pale-pink field. Place the main translucent folds within x=64%–86% and y=22%–66%. Use continuous atmospheric transitions and restrained contrast.

Materials: handmade paper fiber, translucent vellum, satin haze, and fine pearlescent grain.

Lighting: soft upper-left morning light with gentle edge glow and preserved midtones.

Palette: warm ivory, pale pink, dusty rose, muted berry, and a small cool-gray counterpoint.

Invariants: abstract artwork only, no person, character, text, interface, logo, signature, or watermark.
```

## 04. 琥珀黄昏

```text
Use case: warm low-glare workspace wallpaper.

Scene: an original abstract dusk with layered amber glass planes, muted gold light, smoke-gray depth, and fine copper particles. Use broad architectural curves without depicting a recognizable building.

Composition: leave the left 52% low-detail in warm gray and muted amber. Place layered curves and the strongest glow within x=65%–86% and y=20%–66%. Avoid orange saturation across the whole frame.

Materials: smoked glass, brushed copper, matte stone, fine dust, and translucent resin.

Lighting: low-angle diffused light from the right, soft reflections, and controlled highlights.

Palette: muted amber, warm gray, soft gold, copper, and charcoal.

Invariants: abstract environment only, no person, text, interface, logo, signature, or watermark.
```

## 05. 森野薄雾

```text
Use case: natural calm workspace wallpaper.

Scene: an original misty forest floor rendered as broad layers of moss, fern silhouettes, translucent fog, dark green stone, and tiny cool highlights. Keep all vegetation generic and naturally varied.

Composition: use soft fog and low-contrast foliage across the left 52%. Place the clearest mossy ridge and filtered light within x=64%–86% and y=22%–68%. Maintain continuous depth through the center.

Materials: damp stone, moss, soft fern leaves, suspended mist, and fine water droplets.

Lighting: diffused morning light through fog, with restrained highlights and open shadows.

Palette: forest green, moss, cool gray, muted mint, and a small pearl-white accent.

Invariants: natural environment only, no person, animal, structure, text, interface, logo, or watermark.
```

## 06. 赛博霓虹

```text
Use case: high-contrast abstract workspace wallpaper.

Scene: an original near-black spatial field with restrained cyan and magenta light paths, translucent geometric planes, fine gridless particles, and soft volumetric depth. Do not depict a city, device, circuit diagram, or brand-like symbol.

Composition: preserve a calm charcoal field across the left 52%. Concentrate intersecting light paths within x=65%–85% and y=20%–66%. Keep the strongest highlights small and protect readable midtones.

Materials: dark frosted glass, translucent resin, soft light tubes, and suspended mineral particles.

Lighting: controlled cyan and magenta edge light with deep but open charcoal shadows.

Palette: near-black, charcoal, cyan, magenta, and restrained neutral white.

Invariants: abstract artwork only, no person, character, city, text, interface, logo, signature, or watermark.
```

## 07. 通用无人物模板

```text
Use case: [quiet workspace / bright workspace / cinematic environment].

Scene: [describe one original environment or abstract system using concrete materials and atmosphere].

Composition: keep x=0%–52% calm and low-detail. Place the primary focal structure within x=62%–88% and y=16%–72%. Keep all important detail at least 8% from every edge. Continue one scene across the full canvas with coherent perspective and lighting.

Materials: [three to six concrete materials and how they react to light].
Lighting: [direction, softness, time, and atmosphere].
Palette: [four to six colors], using controlled midtones and restrained highlights.

Invariants: no person, character, readable text, interface, logo, signature, watermark, brand element, split screen, or collage.
```

## 08. 原创虚构成年人物模板

此模板用于用户自定义主题或有完整创作记录的素材，不作为默认内置素材路线。

```text
Use case: original fictional editorial wallpaper.

Subject: create one clearly adult fictional person from scratch. The face, hairstyle, wardrobe, accessories, pose, and color language must be original and must not resemble a known or supplied individual. Do not use a recognizable costume, mascot, trademark, signature prop, or protected character design.

Environment: [one continuous original setting with concrete materials and atmosphere].

Composition: keep x=0%–52% calm and low-detail. Place the complete fictional adult, including face and hands, within x=62%–88% and y=16%–72%, at least 8% from every edge. Use natural anatomy, a coherent perspective, and lighting shared by the subject and environment.

Materials: [clothing materials, environmental surfaces, and their light response].
Lighting: [direction, softness, and mood].
Palette: [four to six colors with controlled contrast].

Invariants: one clearly adult fictional person only, natural hands, no childlike appearance, no identifiable likeness, no protected design, no readable text, no interface, no logo, signature, watermark, split screen, or collage.
```

## 发布前验收

1. 确认主图是 `2560 x 1600`（16:10）的不透明纯背景，而不是界面截图或海报。
2. 用放大视图检查文字碎片、Logo、水印、可识别形象和异常生成痕迹。
3. 在浅色、暗色以及宽窄窗口中检查左侧内容可读性和右侧裁切。
4. 保存源文件、提示词、生成日期、工具版本和权利说明。
5. 从主图派生 `2400 x 600` 顶部图和两张 `1920 x 1200` 背景图；新主题使用新的 `macos/presets/preset-<slug>/`，不得复用六个既有兼容 ID。
6. 运行测试，并实测应用主题、暂停主题和恢复官方外观。
