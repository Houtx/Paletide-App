# Paletide 背景图生成指南

这份指南用于制作铺在 Codex 原生控件下方的**纯背景图**。推荐使用 `2560 x 1440`、16:9、不透明 PNG 或高质量 JPEG。输出中不得包含窗口、侧栏、卡片、输入框、文字、Logo 或水印。

English guide: [`reference-background-prompt-guide.en.md`](./reference-background-prompt-guide.en.md)

## 内置商业安全基线：珊瑚流光

首选内置主题展示名为「珊瑚流光」，英文名为 `Coral Flow`。它使用原创抽象图形，不包含人物、角色、商标或第三方品牌元素。

| 资产 | 路径 | 用途 |
|---|---|---|
| 可切换主题 | `macos/presets/preset-romantic-rose/` | 内含 `theme.json` 与 `background.jpg`，可以直接安装或切换 |
| 安全源图 | `docs/images/presets/romantic-rose-source.png` | 生成发行背景时使用的纯图像源文件 |
| 提示词库 | [`background-generation-prompts.md`](./background-generation-prompts.md) | 生成新的原创抽象背景或原创虚构人物背景 |

`preset-romantic-rose` 和 `romantic-rose-source.png` 是为已有安装保留的 `legacy compatibility` 路径，不代表主题内容。产品界面和宣传材料只使用「珊瑚流光 / Coral Flow」这个展示名。

其他内置抽象主题位于 `macos/presets/preset-*/`。只有同一目录内同时存在 `theme.json` 与背景图片时，才是一套可切换主题。`docs/images/` 只保存文档源文件，不是运行时主题库。

## 商用素材规则

内置发行素材必须满足以下要求：

1. 优先使用团队原创、程序化生成或权利范围清晰的抽象图形。
2. 不使用可识别个人、公众人物、影视动漫形象、品牌吉祥物、商标、签名或受保护的服装设计。
3. 不在提示词中要求模仿具体艺术家、作品、品牌或系列的标志性风格。
4. 生成记录、源文件和授权证明应随发行版本归档；无法确认来源的素材不得进入内置主题。
5. 用户自行导入的图片只保存在本机。应用应提示用户确认其拥有必要的使用权，但不把用户图片重新分发。

## 画布与构图

Paletide 使用 `cover` 铺满窗口，因此不同窗口比例会裁掉少量边缘。推荐使用下面的布局：

| 区域 | 推荐坐标 | 要求 |
|---|---:|---|
| 原生内容安全区 | `x=0%–52%` | 低信息、低对比，避免强光和密集纹理 |
| 自然过渡区 | `x=45%–62%` | 与主视觉连续衔接，不能像左右拼图 |
| 主视觉安全区 | `x=62%–88%` | 把关键光线、结构或主体放在这里 |
| 纵向安全区 | `y=16%–72%` | 关键细节不要贴近标题栏或输入区 |
| 边缘保护 | 距边至少 `8%` | 避免裁切重要内容 |

抽象主题可使用下面的配置作为起点：

```json
{
  "appearance": "auto",
  "art": {
    "focusX": 0.72,
    "focusY": 0.45,
    "safeArea": "left",
    "taskMode": "ambient"
  }
}
```

## 可直接复制：珊瑚流光无人物背景

```text
Use case: premium abstract desktop wallpaper
Asset type: adaptive application background
Primary request: Create one original, opaque, edge-to-edge 2560 x 1440 wallpaper. Show only the continuous underlying artwork, with no interface or readable text.

Scene: a calm contemporary field of flowing coral-red, warm rose, soft cyan, pearl white, and restrained graphite ribbons. Build layered translucent arcs, fine luminous particles, subtle glass-like refractions, and a gentle sense of motion. Keep the artwork elegant, quiet, and suitable for long work sessions.

Composition: reserve x=0%–52% as a low-detail native-content area with soft midtones and broad atmospheric gradients. Concentrate the main ribbon intersection and the clearest highlights within x=62%–88% and y=20%–68%. Blend through the center as one continuous scene with no vertical seam or split-panel effect. Keep important detail at least 8% from every edge.

Materials and lighting: translucent frosted glass, satin light trails, fine mineral grain, soft volumetric haze, diffused upper-right light, controlled reflections, and enough shadow detail for both light and dark overlays.

Invariants: original abstract artwork, one coherent perspective, no person, no character, no object shaped like a logo, no interface, no readable text, no watermark. Return only the wallpaper.

Avoid: screenshot, software window, title bar, sidebar, navigation, panel, card, button, icon, input box, chat box, code editor, terminal, cursor, device frame, poster layout, typography, letters, words, numbers, logo, signature, watermark, brand mark, mascot, split screen, collage, blank white panel, harsh strobe, crushed shadows.
```

## 通用模板 A：无人物原创背景

复制后替换所有方括号内容：

```text
Create one original, opaque, edge-to-edge 2560 x 1440 desktop wallpaper.

Environment: [season, landscape, architecture, abstract materials, and mood].
Composition: keep x=0%–52% calm and low-detail for native content. Place the primary focal structure within x=62%–88% and y=16%–72%, at least 8% from every edge. Continue one environment across the full canvas with coherent perspective and no seam.
Materials: [three to six concrete materials and their response to light].
Lighting: [direction, time of day, softness, and atmosphere].
Palette: [four to six colors], with controlled midtones and restrained highlights.

Return only the wallpaper. No person, character, interface, readable text, logo, signature, watermark, brand element, split screen, collage, or blank panel.
```

## 通用模板 B：原创虚构成年人物

人物主题只适合用户自定义或拥有完整创作记录的素材。内置发行仍建议优先使用无人物背景。

```text
Create one original, opaque, edge-to-edge 2560 x 1440 desktop wallpaper featuring one clearly adult fictional person created from scratch.

The person must not resemble any known or supplied individual and must not use a recognizable franchise costume, mascot, trademark, signature accessory, or protected character design. Create an original face, hairstyle, wardrobe, color language, and pose.

Keep x=0%–52% calm and low-detail for native content. Place the complete fictional adult, including face and hands, within x=62%–88% and y=16%–72%, at least 8% from every edge. Use natural anatomy, coherent lighting, and one continuous environment.

Return only the wallpaper. No childlike appearance, duplicate person, malformed hands, interface, readable text, logo, signature, watermark, brand element, split screen, or collage.
```

## 导出与验收

生成草稿应先保存在发行目录之外。通过以下检查后，再导出为主题目录中的 `background.jpg`：

- 尺寸为 16:9，推荐 `2560 x 1440`，无透明缺口。
- 放大检查后没有文字、Logo、水印、界面残影或品牌形状。
- 浅色和暗色外观下，原生文字与控件仍清晰可读。
- 首页和任务页、宽窗口和窄窗口都没有关键内容被裁掉。
- 文件来源、生成日期、使用工具和权利说明已归档。
- 新主题使用唯一的 `preset-<slug>` ID；不要改动 `legacy compatibility` ID `preset-romantic-rose`。

发布前还应运行 macOS 测试与实机切换检查，确认主题可应用、可暂停、可恢复官方外观。
