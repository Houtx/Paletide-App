# 预设主题 · Preset packs

这个目录放 **Paletide 的内置预设主题**。安装时 `install-dream-skin-macos.sh` 会把每个 `preset-*/` 幂等地播种到用户主题库 `~/Library/Application Support/CodexDreamSkinStudio/themes/`，装完即可在**菜单栏「已保存的主题」**或 `switch-theme-macos.sh --id <id>` 里直接切换。

> This folder holds Paletide's bundled preset themes. Install seeds each `preset-*/` into the user theme library, so a fresh install ships with ready-to-use themes.

`dream-skin` 脚本名、`CodexDreamSkinStudio` 数据目录和六个现有
`preset-*` ID 均为原位升级所需的旧版兼容标识，不代表当前主题名称或
品牌；不要手动重命名或迁移它们。

## 内置素材组成

正式包包含 6 套无人物、无现成角色形象、无第三方商标的三图主题：

- `preset-romantic-rose/`：**云窝小獭**，暖象牙、苔绿与珊瑚色的可爱动物主题。
- `preset-midnight-aurora/`：**轨道星港**，炭黑、青色、金色与珊瑚色的科技飞船主题。
- `preset-sakura-dawn/`：**环潮远境**，石墨、矿物金、青绿与暗红的行星主题。
- `preset-amber-dusk/`：**雾杉晨谷**，雾灰、杉绿、柔金与水蓝的风景主题。
- `preset-forest-mist/`：**深海流萤**，墨绿黑、深青、薄荷、琥珀与少量粉色的深海主题。
- `preset-cyber-neon/`：**纸境工坊**，白色、钴蓝、朱红、玉绿与黄色的纸艺主题。

十八张图像均为 Paletide 专用的 AI 原创素材，生成时未使用参考图输入，不含
Codex UI、人物、文字、Logo 或水印。旧目录 ID 仅用于让已安装用户在更新
组件后原位获取新主题。

所有随应用发布的视觉文件都必须登记在 [`../ASSET_MANIFEST.json`](../ASSET_MANIFEST.json)，记录相对路径、SHA-256、用途、生成方法、权利证据、许可和商用审核结果。人类可读的授权说明见 [`../ASSET_LICENSES.md`](../ASSET_LICENSES.md)，生成与审核记录见 [`../references/asset-provenance.md`](../references/asset-provenance.md)。未登记或哈希不匹配的素材不得进入正式包。

安装后可直接切换：

```bash
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh \
  --id preset-romantic-rose
```

## 一套预设的结构

```
preset-<slug>/
├── theme.json          # schemaVersion 1，保留单图兼容字段
├── home-hero.jpg       # 首页顶部窗口图（2400 × 600）
├── background.jpg      # 首页背景图（1920 × 1200）
└── task-background.jpg # 任务页背景图（1920 × 1200）
```

- 目录名与 `theme.json` 的 `id` **必须**都是 `preset-<slug>` 形式（`slug` 用小写英文 + 连字符）。播种只管理 `preset-*`，绝不会碰用户自己「换一张图」保存的 `custom-*` 主题。
- 根 `image` 保留为 `background.jpg`，供旧组件回退；`artworks.homeHero`、
  `artworks.homeBackground` 和 `artworks.taskBackground` 分别指向三张当前素材。
- 每个图像字段只能是**本目录内**的文件名（不能是路径），格式 `png` / `jpg` / `jpeg` / `webp`，≤ 16 MB。
- 三张图的主视觉放在右侧约 58%～88%，左侧保持低信息、低对比。禁止效果截图、
  窗口 mockup 或任何带 UI 的图片进入预设包。

## 素材红线（务必阅读）

内置预设会随仓库分发，**不是**「个人本地示意」。为避免把维护者和使用者拖进法律风险，只接受：

- ✅ **原创**或你**拥有授权**的图像；
- ✅ 明确 **CC0 / 公有领域 / 允许再分发**的素材；
- ✅ 纯程序化生成的抽象 / 渐变 / 几何背景（见下）。
- ✅ 为本项目生成且可提供完整生成与审核记录的原创无人物图像。

除非维护者事先完成独立权利审核并在 `NOTICE.md` 逐项记录，否则**不接受**（PR 会被拒绝）：

- ❌ 真人肖像、模仿可识别真人的生成图或带人物的素材；
- ❌ 动漫 / 游戏 / 影视角色、截图或其他可识别 IP；
- ❌ 任何你无权再分发的第三方素材。

提交预设即视为你声明：对该素材拥有分发与再授权的权利。合并前还必须补齐 `ASSET_MANIFEST.json`、`ASSET_LICENSES.md` 与来源记录；仅有口头声明不能作为正式包的权利证据。

## 两种贡献方式

### A. 旧程序化生成器（仅限恢复）

`generate-presets.mjs` 保留了旧版五套抽象渐变的确定性生成逻辑。它不会生成当前三图素材，
而且会覆盖五套当前预设的 `background.jpg` 和 `theme.json`，因此**默认禁止运行**。
只有在确实需要恢复旧测试固定件时，才能显式确认：

```bash
PALETIDE_ALLOW_LEGACY_PRESET_OVERWRITE=1 \
  node macos/presets/generate-presets.mjs
```

### B. 提供三图素材

新预设必须同时提供首页顶部图、首页背景图和任务页背景图，并为每张图保留可核验的来源证据。
正式收录前还必须更新素材清单、授权说明与生成审核记录；未登记或哈希不匹配的图片无法构建进客户包。

生成纯背景前建议直接使用 [`docs/reference-background-prompt-guide.md`](../../docs/reference-background-prompt-guide.md) 的 16:9 通用模板、浅/暗兼容约束和负面词；八种概念图的逐张拆解另见 [`docs/background-generation-prompts.md`](../../docs/background-generation-prompts.md)。

## 提交前自检

```bash
# 单独校验一套预设是否是合法可注入的主题包
node macos/scripts/injector.mjs --check-payload --theme-dir macos/presets/preset-<slug>/

# 跑完整测试（含预设合法性 + 播种幂等）
cd macos && npm test
```

`theme.json` 字段含义见 `../assets/theme.json` 与 `scripts/write-theme.mjs`；`colors` 十个键请与背景图协调（`accent` / `secondary` / `highlight` 会体现在原生控件的强调色上）。
