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

| 功能 | macOS | Windows |
|------|:-----:|:-------:|
| 安装脚本 | ✅ | ✅ |
| 启动 + 注入 | ✅ | ✅ |
| 一键恢复 | ✅ | ✅ |
| 实机 verify / 截图 | ✅ | ✅ |
| 用户选图定制 | ✅（原生导入界面） | ✅（系统托盘「更换背景图」） |
| 三图主题与拖拽裁切预览 | ✅（1.6.0+） | ❌（继续使用单图） |
| 应用更新提示 | ✅（1.8.0+，GitHub Release + 手动安装 DMG） | ❌（后续开发） |
| 本地主题保存 / 切换 | ✅（菜单栏） | ✅（系统托盘） |
| 官方签名校验 | ✅ | Store 签名类型 + 包身份 |
| 客户部署提示词 | ✅ | ❌（可用 Mac 文案改写） |
| 打客户 ZIP | ✅ `DISTRIBUTION=1 build-client-release.sh`（强制签名与公证门禁） | 手动压缩 `windows/` |

macOS 更新检查只读取 `Houtx/Paletide-App-Public-Release` 的公开 latest Release，要求存在固定资产 `paletide-macos.dmg`，并始终打开固定 latest-download URL。应用不会自动下载、执行或替换自身；Windows 当前不跟随实现。

## 自适应图像主题契约

两个平台继续共用 `schemaVersion: 1`、根 `image`、`appearance` 和 `art` 约定。macOS 1.6.0 在此基础上新增可选 `artworks`，把画面拆成首页顶部窗口图、首页背景图和任务页背景图。旧主题没有 `artworks` 时，三个画面位都回退到根 `image` 和 `art.focusX/focusY`；Windows 当前也继续使用这条单图路径。图像分析和预览都在本机完成，不会上传图片，也不依赖外部 AI/API。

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
      "focusY": 0.5
    }
  }
}
```

- `appearance`：`auto | light | dark`。`auto` 跟随 Codex/ChatGPT 与系统外观；`light` / `dark` 为显式覆盖。图像亮度只参与配色和构图，不会反向覆盖用户选择的外观。
- `art.focusX` / `art.focusY`：`0..1` 的归一化焦点坐标（左/上为 `0`，右/下为 `1`）。用于控制背景定位，超出范围的值会被拒绝或限制。
- `art.safeArea`：`auto | left | right | center | none`。`auto` 根据左右信息量推断适合放置原生首页内容的一侧；其余值显式指定安全区，`none` 表示不保留安全区。
- `art.taskMode`：`auto | ambient | banner | off`。`auto` 对超宽图使用横幅/纵向渐隐，对普通比例图使用低噪环境背景；`off` 在任务页关闭背景图。
- `artworks.homeHero | homeBackground | taskBackground`：macOS 可选的三图扩展。每个角色指向主题目录内的图片，并可保存独立 `focusX/focusY`。根 `image` 仍指向首页背景图，供旧组件回退。

显式的 `appearance` 优先于 Codex/ChatGPT 外观；焦点、安全区和任务模式的显式值优先于图像分析。首页保留更完整的主视觉和原生控件，任务页默认降低背景干扰以保证代码、消息和输入框可读。

### 平台差异

- macOS 原生导入界面首次选图会把同一张图填入三个画面位，但允许逐张替换。选中某个画面位后，可在实时比例预览中拖动画面保存独立焦点；编辑过程不会实时重新注入 Codex，点击「导入并应用」后才发布主题。
- macOS 脚本仍接受旧的 `--file`、`--focus-x/y` 单图参数；三图模式使用 `--home-hero-file`、`--home-background-file`、`--task-background-file` 与对应的 `--*-focus-x/y`。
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
