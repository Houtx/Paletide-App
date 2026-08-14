# 平台对照

## 运行模型

```text
用户本机主题工具
    │  启动官方 Codex + 本机 CDP
    ▼
官方 Codex Desktop（不改 asar / 签名）
    │  注入主题 CSS + 最小路由标记
    ▼
仍用原生侧栏 / 输入框 / 建议卡
```

macOS 不再创建全窗装饰 DOM；窗口连续缩放时暂停高开销模糊效果，尺寸稳定后只执行一次主题收敛。Windows 仍保留自身的装饰层实现，两端都会保持原生控件可交互。

## 路径速查

### macOS

| 用途 | 路径 |
|------|------|
| 源码（本整理包） | `Paletide/macos/` |
| 应用 | `/Applications/Paletide.app` |
| 安装后引擎 | `~/.codex/codex-dream-skin-studio`（`legacy compatibility` 路径） |
| 状态 / 日志 | `~/Library/Application Support/CodexDreamSkinStudio`（`legacy compatibility` 路径） |
| Codex 配置 | `~/.codex/config.toml`（仅外观相关项可能被改，可恢复） |

### Windows

| 用途 | 路径 |
|------|------|
| 源码（本整理包） | `Paletide/windows/` |
| 安装后的受管运行时 | `%LOCALAPPDATA%\CodexDreamSkin\engine`（`legacy compatibility` 路径） |
| 状态 / 日志 | `%LOCALAPPDATA%\CodexDreamSkin`（`legacy compatibility` 路径） |
| Codex 配置 | `%USERPROFILE%\.codex\config.toml` |
| 默认 CDP 端口 | 首选 `9335`，冲突时自动选空闲口（Mac 包默认从 `9341` 起） |

Windows 启动、失败回滚与恢复重开均从已注册的 `OpenAI.Codex` 包清单解析 AppUserModelId，并通过系统应用包激活接口传递 CDP 参数；不会直接执行受 WindowsApps ACL 限制的可执行文件路径。

## 能力矩阵

当前受支持的产品只有 macOS，`macos/VERSION` 只代表 macOS 产品版本。`windows/` 是留待后续开发的实现，不跟随当前 macOS 发布，也不应阻塞 macOS 版本一致性检查；恢复 Windows 开发时再单独建立其版本与发布门禁。

从 macOS 2.1.0 起，安装和使用 Paletide 不需要账号、授权码、激活流程、授权服务器或 Paletide 授权用的 Keychain 项。组件安装、主题编辑与应用、诊断、暂停和恢复都只使用本机资源。Paletide 唯一主动发起的网络请求是启动时或用户手动触发的公开 GitHub Release 更新检查；它不包含设备标识、主题、图片或 Codex 内容。此变更不修改 `windows/` 中保留的后续开发代码。

| 功能 | macOS | Windows |
|------|:-----:|:-------:|
| 安装脚本 | ✅ | ✅ |
| 启动 + 注入 | ✅ | ✅ |
| 一键恢复 | ✅ | ✅ |
| 实机 verify / 截图 | ✅ | ✅ |
| 用户选图定制 | ✅（原生导入界面） | ✅（系统托盘「更换背景图」） |
| 三图主题与拖拽裁切预览 | ✅（1.6.0+） | ❌（继续使用单图） |
| 主题工作室与受控视觉效果 | ✅（1.9.0+） | ❌（后续开发） |
| 应用更新提示 | ✅（1.8.0+，GitHub Release + 手动安装 DMG） | ❌（后续开发） |
| Paletide 账号 / 授权激活 | 不需要（2.1.0+） | 后续开发时单独决定 |
| 本地主题保存 / 切换 | ✅（菜单栏） | ✅（系统托盘） |
| 官方签名校验 | ✅ | Store 签名类型 + 包身份 |
| 客户部署提示词 | ✅ | ❌（可用 Mac 文案改写） |
| 打客户 ZIP | ✅ `DISTRIBUTION=1 build-client-release.sh`（强制签名与公证门禁） | 手动压缩 `windows/` |

macOS 更新检查只读取 `Houtx/Paletide-App-Public-Release` 的公开 latest Release，要求存在固定资产 `paletide-macos.dmg`，并始终打开固定 latest-download URL。应用不会自动下载、执行或替换自身；除这项公开版本检查外，Paletide 不主动请求其他网络服务。Windows 当前不跟随实现。

## 自适应图像主题契约

两个平台继续共用 `schemaVersion: 1`、根 `image`、`appearance` 和 `art` 约定。macOS 1.6.0 在此基础上新增可选 `artworks`，把画面拆成首页顶部窗口图、首页背景图和任务页背景图；macOS 1.9.0 继续以可选 `colors` 和 `effects` 扩展同一 schema。旧主题没有这些字段时保持原有画面和效果，不需要迁移；Windows 当前继续使用单图路径，也不实现主题工作室。图像分析和预览都在本机完成，不会上传图片，也不依赖外部 AI/API。

```json
{
  "schemaVersion": 1,
  "image": "background.jpg",
  "appearance": "auto",
  "art": {
    "focusX": 0.72,
    "focusY": 0.45,
    "safeArea": "auto",
    "taskMode": "auto"
  },
  "artworks": {
    "homeHero": {
      "image": "home-hero.jpg",
      "focusX": 0.72,
      "focusY": 0.5
    },
    "homeBackground": {
      "image": "background.jpg",
      "focusX": 0.72,
      "focusY": 0.5
    },
    "taskBackground": {
      "image": "task-background.jpg",
      "focusX": 0.72,
      "focusY": 0.5,
      "effects": {
        "opacity": 0.82,
        "brightness": 0.9,
        "saturation": 0.85,
        "blur": 2,
        "scrim": 0.25
      }
    }
  },
  "effects": {
    "artwork": {
      "opacity": 1,
      "brightness": 1,
      "saturation": 1,
      "blur": 0,
      "scrim": 0
    },
    "surface": {
      "material": "glass",
      "opacity": 0.8,
      "blur": 16,
      "border": 0.5,
      "cornerRadius": 12,
      "shadow": 0.5
    },
    "glow": { "mode": "soft", "intensity": 0.5 },
    "motion": { "mode": "subtle", "intensity": 0.5 }
  }
}
```

- `appearance`：`auto | light | dark`。`auto` 跟随 Codex/ChatGPT 与系统外观；`light` / `dark` 为显式覆盖。图像亮度只参与配色和构图，不会反向覆盖用户选择的外观。
- `art.focusX` / `art.focusY`：`0..1` 的归一化焦点坐标（左/上为 `0`，右/下为 `1`）。用于控制背景定位，超出范围的值会被拒绝或限制。
- `art.safeArea`：`auto | left | right | center | none`。`auto` 根据左右信息量推断适合放置原生首页内容的一侧；其余值显式指定安全区，`none` 表示不保留安全区。
- `art.taskMode`：`auto | ambient | banner | off`。`auto` 对超宽图使用横幅/纵向渐隐，对普通比例图使用低噪环境背景；`off` 在任务页关闭背景图。
- `artworks.homeHero | homeBackground | taskBackground`：macOS 可选的三图扩展。每个角色指向主题目录内的图片，并可保存独立 `focusX/focusY`。根 `image` 仍指向首页背景图，供旧组件回退。
- `colors`：沿用既有可选颜色覆盖。主题工作室的自动取色模式省略此对象；自定义模式只写入经过校验的六位 sRGB 十六进制颜色。
- `effects.artwork`：全局画面效果。`opacity` 为 `0..1`、`brightness` 为 `0.5..1.5`、`saturation` 为 `0..2`、`blur` 为 `0..16`、`scrim` 为 `0..0.85`。每个 `artworks.<role>.effects` 可以用同一组字段覆盖全局值。
- `effects.surface`：面板材质为 `solid | glass | crystal`，`opacity` 为 `0.35..1`、`blur` 为 `0..30`、`cornerRadius` 为 `8..20`，`border` 与 `shadow` 为 `0..1`。
- `effects.glow`：`mode` 为 `off | soft | vivid`，`intensity` 为 `0..1`。
- `effects.motion`：`mode` 为 `off | subtle | dynamic`，`intensity` 为 `0..1`。持续动效只在首页启用，并在系统减少动态效果、窗口缩放或页面隐藏时停用。

`effects` 整体、四个分组和组内字段都可以省略；Swift 预览与 renderer 使用同一套缺省值解析。单个 `artworks.<role>.effects` 可覆盖任意画面字段，但必须同时存在根 `effects`，未覆盖的值继承全局画面效果。主题工作室在用户主动修改效果后会写出完整规范化值，只读取或修改名称时保留原有 partial 形状。

显式的 `appearance` 优先于 Codex/ChatGPT 外观；焦点、安全区和任务模式的显式值优先于图像分析。首页保留更完整的主视觉和原生控件，任务页默认降低背景干扰以保证代码、消息和输入框可读。

### 设计师主题 v2 契约

macOS 2.0.0 的设计师主题使用 `schemaVersion: 2` 和 `kind: "composition"`。`composition` 只保存模板及最多 20 个可编辑图层；`variants` 保存宽屏/紧凑运行输出，`components` 保存受限的原生区域布局与材质参数。图片字段只能引用主题目录内的内容哈希文件名。

- `kind: "composition"` 在 v2 中必须显式存在；Swift 主题库与 Node schema 都会拒绝缺失或不匹配的 kind。根图、三张兼容运行图、宽屏/紧凑输出、装饰图、任务源图和图片图层会在转成编辑器路径前统一检查 basename、内容哈希文件名、普通文件、非符号链接与主题目录 containment。
- 首页图层按 `homeBackground | homeHero | suggestionCards | composer | sidebar` 分区。每个分区可单独指定一张背景图；宽屏与紧凑 variant 会分别生成对应运行素材，后三项没有可见图层时保持可选并不注入空背景。
- 根级 `taskBackground` 保存可继续编辑的任务页源图、焦点、缩放和画面效果。设计师保存请求必须提供该对象；落盘主题允许整体缺失，以兼容早期本地 v2 主题。
- `artworks.taskBackground` 保存 Core Graphics 已裁切、调色并压缩后的运行输出，其 `focusX/focusY/zoom` 固定为 `0.5/0.5/1`，画面效果固定为中性值。injector 只消费该运行输出，不读取根级源图，避免重复裁切、调色或压缩。
- `composition.taskBackgroundHidden` 是可选布尔值。设计师选择“隐藏背景”时写入 `true`：构图器只跳过任务页源图及其遮罩，仍会烘焙任务页图片、文字和形状图层。缺失该字段的早期 v2 主题继续保持原有 `taskMode: off` 行为，即隐藏整张已烘焙任务画面。
- 根级源图单文件最多 50 MB，不计入 32 MB 运行素材总额；运行输出仍执行单文件 16 MB、总计 32 MB 的限制。源图字段存在但引用越界、符号链接逃逸或文件缺失时，主题会被拒绝，而不是静默回退。

### 平台差异

- macOS 主题工作室首次选图会把同一张图填入三个画面位，但允许逐张替换。自定义主题可以继续编辑或复制，内置主题只能创建个人副本；草稿预览不会实时重新注入 Codex，只有明确选择「保存并应用」才更新活动主题。
- macOS 设计师编辑器分为首页与任务页，并使用独立的单实例窗口，默认 `1240 × 760`、最小 `940 × 620`，可自由拖动边缘调整尺寸或进入全屏。首页图片贴图可在画布内使用滚轮缩放，任务页单独编辑背景裁切和画面效果。保存错误由当前编辑窗口承接，只有保存与可选应用都成功后才关闭；编辑器打开期间主窗口不接受其他主题变更。
- macOS 脚本仍接受旧的 `--file`、`--focus-x/y` 单图参数和三图参数。原生应用通过受限的结构化 JSON 请求传递主题工作室配置，避免把颜色与效果展开成不受控的命令行字符串。
- 内部保存请求用显式模式区分“保持原值”“恢复自动取色/经典效果”和“写入自定义值”；只修改名称或裁切时，历史 partial/RGBA 配色不会被静默固化或改写。
- 自定义效果不接受 CSS、HTML、JavaScript、滤镜字符串、GIF 或视频。运行时只消费严格枚举和有限范围数值；动效装饰层不截获鼠标或键盘事件，并在 Pause、Restore 和异常清理时完整移除。
- Windows 安装会把运行所需的 `assets/` 与 `scripts/` 原子复制到 `legacy compatibility` 目录 `%LOCALAPPDATA%\CodexDreamSkin\engine`，所有快捷方式均指向该受管副本，因此安装后可移动或删除源码目录。安装还会初始化 `active-theme`、`themes` 与 `images`，并把「珊瑚流光」同时设为首次默认和可切换的已保存主题。系统托盘支持更换背景、保存当前主题、从「已保存主题」切换、暂停和恢复；图片与 `theme.json` 保存在主题仓库中，不写进 Codex 的 `config.toml`。安装会保留用户已有的 `appearanceTheme`；仅在识别到旧版精确托管的浅色三元组时按备份迁移。
- Windows 渲染器仍支持在注入前用 `window.__CODEX_DREAM_SKIN_CONFIG__` 提供内存级可选覆盖；该名称属于 `legacy compatibility` 命名空间（形状同上，颜色覆盖使用 `palette.accent`），普通用户应优先使用持久化主题仓库与托盘。

## 预设与图片类型

- macOS 内置的六套三图主题为「云窝小獭」「轨道星港」「环潮远境」「雾杉晨谷」「深海流萤」和「纸境工坊」，分别对应六个既有 `preset-*` 兼容 ID。每套包含带裁切余量的 `2400 × 600` 首页顶部图源素材、`1920 × 1200` 首页背景图和 `1920 × 1200` 任务页背景图。
- 18 张图都是为 Paletide 生成的原创素材，生成时未使用参考图，不包含 UI、人物、文字、Logo 或水印。旧的 `generate-presets.mjs` 只作为禁用默认执行的恢复固定件保留，不是当前素材来源。
- 所有随应用发布的视觉文件都登记在 `macos/ASSET_MANIFEST.json`，包含 SHA-256、来源方法、权利证据、许可和商用审核结果；人类可读记录见 `macos/ASSET_LICENSES.md` 与 `macos/references/asset-provenance.md`。未登记或哈希不匹配的素材不得进入正式包。
- Windows 的 `windows/assets/dream-reference.jpg` 仍是独立的单图兼容素材，并在首次初始化时播种；不应再将它描述为与 macOS 当前三图预设相同。
- Windows 导入会拒绝空文件或超过 16 MB 的输入。macOS 可接收每张最高 50 MB 的源图，转换后每张不超过 16 MB，去重后三图总量不超过 32 MB。两端 payload 构建还会拒绝任一边超过 16384px 或总像素超过 50MP 的声明尺寸；Windows 在复制导入图前复用 Node 元数据解析器执行同一限制。Windows 注入器用图片与主题内容的 SHA-256 修订值识别热更新，并在构建首帧 payload 前同步读取图片比例。
- macOS 三图素材建议使用 `2400 × 600` 顶部图源素材与 `1920 × 1200`（16:10）首页/任务页背景图。顶部窗口的实际目标容器约为 `5.6:1`，会以 `cover` 裁掉 4:1 源图的部分上下区域；应在拖拽预览中选择保留区域。输出必须是连续铺满画布的纯素材，禁止窗口、侧栏、卡片、输入框、文字、Logo 和水印。
- 可直接复制的无人物与参考图编辑模板见 `docs/reference-background-prompt-guide.md`；公共默认提示词不指定人物、真人或名人。

## 不要放进这个目录的东西

- API Key、`.codex/auth.json`
- 中转站密钥、服务器私钥
- 含客户隐私的实机截图（若要公开）
