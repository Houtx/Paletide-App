# Paletide AI Handoff

> 最后核对：2026-08-14。先读根目录 `AGENTS.md`，再读本文件。这里是项目地图和当时的工作区快照，不是替代代码的永久事实；开始工作前仍要运行 `git status` 并核对相关源码。

## 1. 三十秒认识项目

Paletide 是官方 Codex / ChatGPT Desktop 的第三方本地主题工具。它启动官方桌面应用的 loopback CDP，在渲染器中注入 CSS、主题数据和少量路由标记；真实侧栏、输入框、建议卡、任务页和交互仍由官方应用提供。

- macOS 是主产品：SwiftUI 原生应用、六套三图主题、标准主题工作室、设计师模式、本地图片分析、实时预览、安装、诊断、暂停和恢复。
- 当前只支持 macOS。`windows/` 保留的是后续开发代码，不属于当前产品发布范围，也没有 macOS 三图编辑器。
- 不修改官方 `.app`、WindowsApps、`app.asar` 或代码签名，也不读取或改写 API Key、Base URL、`auth.json`。
- CDP 只能绑定回环地址。它不能防止同一用户下的其他本机进程访问，所以不用主题时应执行 Restore。
- 用户图片、主题和图片分析留在本机。Paletide 唯一主动联网行为是读取公开 GitHub Release 元数据以检查更新，不上传设备标识、主题、图片或 Codex 内容。

```text
Paletide.app / Windows scripts
  -> 安装受管主题引擎
  -> 启动官方 Codex / ChatGPT Desktop + 127.0.0.1 CDP
  -> 验证官方进程、签名、端口、Browser ID 和页面目标
  -> injector 注入 CSS + renderer payload + theme.json
  -> 原生 Codex UI 保持可交互
```

## 2. 当前状态，动手前必读

### 主分支目标状态

- 分支：`main`，跟踪 `origin/main`；2026-08-14 开源准备基线为 `e0b909e`，开始工作时仍须重新核对 HEAD。
- macOS 当前开发版本是尚未发布的 `2.1.0`；公共 Latest 仍是 `v2.0.0`。Windows 暂不发布、不随本版本更新。
- `1.9.0` 主题工作室与 `2.0.0` 设计师模式已通过 `adfbc7f` 进入 `main`，后续三个提交收敛了 macOS 专用事务回归的 CI 边界。
- GitHub Actions run `29849258238` 已通过 Ubuntu 静态/Node 检查及 Windows PowerShell 5.1/7 回归。GitHub CI 不编译 Swift 或 DMG，发行仍必须在 macOS 本机执行完整测试。
- 公共仓库 Latest 仍是旧的授权版 `v2.0.0`。固定下载 URL 仍为 `https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg`；本次只改源码 `main`，不发布 2.1.0 DMG。
- `1.7.1` 曾引入授权与 48 小时断网宽限；`1.8.0` 增加更新提醒；`1.9.0` 增加标准主题工作室；`2.0.0` 增加独立设计师模式和官网入口；`2.1.0` 移除 macOS 授权体系并按 MIT License 开放源码。
- 仓库不是 shallow clone。开始工作时用 `git log`、`git tag` 和远端 Release 复核当前状态，不要仅依赖本快照。

### macOS 1.8.0 变化

`1.8.0` 在 `1.7.1` 基础上交付：

- 启动时后台请求公开 GitHub latest-release API；失败不得阻塞主题库、本地主题操作或运行时清理。
- “关于与更新”页支持手动检查，发现新版本后显示非模态横幅和导航提示。
- 只认严格的 `vMAJOR.MINOR.PATCH` / `MAJOR.MINOR.PATCH` 数字版本，并要求 Release 中存在固定资产 `paletide-macos.dmg`。
- 下载按钮始终打开固定地址 `https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg`，不采用 API 返回的任意下载 URL，不自动下载、执行或替换 App。
- `UpdateController.swift` 负责有大小上限、禁重定向的 GitHub 请求和版本比较；`AppModel` 只编排状态，`Views.swift` 展示更新入口。

### macOS 1.9.0 主题工作室变化（随 2.0.0 首次公开）

- “导入图片”升级为标准主题工作室：自定义主题可编辑/复制，内置主题只能创建 `custom-*` 副本；支持“常用 / 精细参数”、首页/任务页和浅色/深色预览。
- 三图可分别调整焦点、缩放和画面效果；配色支持本地自动取色、色板、自定义颜色、WCAG 对比度警告与一键修复。
- 可选 `effects` 契约提供画面、材质、光效和动效。旧主题缺少 `effects` 时不增加新属性、变量或节点，保持既有视觉。
- 持续动效只在首页运行，最多 8 个仅使用 `transform`/`opacity` 的装饰点；任务页、Resize、页面隐藏和 Reduce Motion 均会停用持续效果。
- `theme-schema.mjs` 统一校验主题；`theme-transaction.mjs` 负责 create/update/duplicate、显式继承/清除语义、内容哈希图片、可回收 owner 锁和原子提交。
- “仅保存”使用 App 内置引擎，不要求安装/更新运行组件，也不修改活动主题；保存成功但应用失败时会保留主题并引导从主题库重试。

### macOS 2.0.0 设计师模式变化

- 标准主题继续使用 `schemaVersion: 1` 且行为不变；设计师主题使用 `schemaVersion: 2`、`kind: "composition"`，旧编辑器/旧引擎必须明确拒绝，不能静默降级后丢失图层。
- 新建入口提供人物海报、霓虹舞台、纸艺手账和空白画布。三栏编辑器支持图片、装饰文字和矩形/椭圆/线条图层，以及选择、拖动、缩放、旋转、裁切、排序、复制、隐藏、锁定、吸附、撤销和重做。
- 编辑器分为首页和任务页，并通过 App 级单实例 `Window` 独立于主窗口呈现；默认 `1240 × 760`、最小 `940 × 620`，可拖动边缘自由调整尺寸。首页背景、主视觉、建议卡、输入区和侧栏分别支持独立背景；任务页单独编辑背景、焦点、缩放和画面效果。首页图片贴图支持滚轮缩放，连续滚动合并为一次撤销记录。
- 每个图层分别保存 `wide` 与 `compact` 几何；运行时以 `900px` 为切换断点。宽屏构图会生成紧凑初始值，用户可以在紧凑画布上单独移动、缩放或隐藏装饰。
- Core Graphics 构图器同时供最终效果预览与保存使用，输出宽屏/紧凑首页背景和 hero、静态任务背景，以及透明 `homeHeaderBadge` / `composerCornerDecal` 装饰。根级 `taskBackground` 保留可编辑源图，`artworks.taskBackground` 只保存中性参数的烘焙运行图，避免编辑时重复裁切和调色；背景输出 JPEG，透明装饰输出 PNG。
- `components` 只开放 hero 高度、内容宽度、外边距、卡片间距/重叠量，以及首页主视觉、建议卡、输入区和侧栏的受限材质/光效参数；不接受 CSS、选择器或脚本。
- 运行时只在首页创建两个高层装饰锚点，节点统一 `pointer-events: none`、`aria-hidden`。找不到原生锚点时隐藏对应装饰并标记兼容性降级，不猜测深层 DOM，也不替换文案或截获点击。
- 装饰动效仅允许 `off | float | pulse`，只动画 `transform` 与 `opacity`；任务页、Resize、后台页面、Reduce Motion、Pause、Restore、热重注入和异常清理都会暂停或移除。
- 每个设计师主题最多 20 个图层、12 个唯一图层图片素材。所有持久化图片引用必须是主题目录内的 `art-<sha256>.<ext>`；图层图片与根级任务背景源图单文件最多 50 MB且不计入运行总额，运行输出单文件最多 16 MB、去重后总计最多 32 MB，并继续限制单边 16384px、总像素 50MP。
- 第一版只保存到本机，不提供主题包导入、导出、分享、自动抠图、自定义字体、SVG/GIF/视频、远程 URL 或任意 CSS/HTML/JavaScript。
- 保存或应用失败时由当前编辑窗口立即展示错误；若保存成功而应用失败，会保留同一窗口、草稿与撤销栈，并切换为已保存主题的 edit origin，避免重试时创建重复主题。保存期间关闭按钮不可用，编辑器打开期间主窗口的主题操作也会停用。
- 所有标准/设计师选图入口在改写草稿前调用共享 `ThemeImageValidator`；保存前还会在后台去重复检继承图片、容器背景和隐藏图层。错误必须包含用途和文件名，PNG/JPEG/WebP 以真实文件内容识别并以规范哈希后缀持久化，HEIC/TIFF 按内容进入受控转换，不得再因误导后缀延迟到保存阶段失败。
- “关于与更新”页显示官网 `https://paletide.haoyunqiankun.com/`，打开失败会在 App 内明确提示。

### macOS 2.1.0 开源与无授权变化（尚未发布）

- 源码采用 MIT License。macOS App、打包引擎和发行包不再包含授权页面、授权状态、主题操作门禁、授权脚本、签名租约验证器或授权公钥。
- 安装、组件更新、启动、主题编辑/切换/应用、诊断、暂停和恢复均不需要 Paletide 账号、授权码、Keychain 数据、设备安装 ID 或授权服务器。
- 从旧版本升级不会读取旧授权数据；旧版留在 `~/Library/Application Support/Paletide` 或 Keychain 中的数据不再参与运行。2.1.0 不主动删除用户钥匙串或旧数据目录，避免无提示的数据变更。
- 更新检查仍读取 `Houtx/Paletide-App-Public-Release` 的公开 latest Release。这是 Paletide 唯一主动网络请求，失败时必须保持全部本地功能可用。
- 版本已同步到 `macos/VERSION`、`macos/package.json`、运行时版本常量、测试和用户文档。Windows 代码、版本和发布流程保持不变。
- 发布前必须确认源码、App bundle 和运行引擎中不存在 `LicenseController`、`license-check.mjs`、`license-lease.mjs`、`license-public-key.pem`、`require_valid_license` 或授权服务器地址，并运行完整 macOS 回归。

公共 DMG 仓库是 `Houtx/Paletide-App-Public-Release`。2026-07-22 发布的 Latest 为 `v2.0.0`，包含 `paletide-macos.dmg` 和 `SHA256SUMS.txt`；DMG 大小为 `10568016` bytes，SHA-256 为 `3abaee356c169294633157a67482ae0b82273a8e6ca6eae9c376f2719a33b922`。官网和 App 都依赖固定 latest-download URL；每次仍要独立验证 Release。

### 2026-07-22 发布快照

- 从 clean detached worktree 的 `6ff23cb` 运行 `macos/scripts/build-release.sh`，未跳过测试；完整覆盖 v1/v2 schema、事务、图片内容识别、构图 renderer、运行时清理、授权、Universal App、ad-hoc 签名、DMG 布局和 doctor 检查。
- 发布 DMG 确认为 macOS 13+、bundle id `com.feiaway.paletide`、版本 `2.0.0`、`arm64 + x86_64`，签名状态为 `Signature=adhoc`、`TeamIdentifier=not set`。本机尚无 Developer ID，因此 Release 标题、README 与正文均明确标注未 Developer ID 签名、未公证及“隐私与安全性 > 仍要打开”。
- 公共仓库 README 提交为 `6fbccf8`，轻量 tag `v2.0.0` 指向该提交。Release 为非 draft、非 prerelease、Latest；两个资产均为 `uploaded`。
- 已从 GitHub 重新下载 DMG 与校验文件，`shasum -a 256 -c SHA256SUMS.txt`、`hdiutil verify` 和逐字节比较均通过；固定 latest-download URL 302 到 `/releases/download/v2.0.0/paletide-macos.dmg`。
- `EngineController.needsInstallOrUpdate` 会比较版本与必需组件内容。用户升级 App 后若看到“更新组件”，必须先退出 Codex，再明确执行组件更新；不要部分覆盖正在运行的引擎。
- Windows 不属于 `2.0.0` 范围，不要修改或同步其版本、运行时或发布流程。
- 不要并发运行两套 macOS 测试或 DMG 构建。它们共享 `/tmp/com.feiaway.paletide-dmg-layout.lock`。
- 自动测试和发行校验已通过，但真实 Codex 首页/任务页、reload、Pause/Restore、重装、干净用户升级和截图仍属于人工 live signoff。

## 3. 仓库地图

| 路径 | 职责 |
|---|---|
| `AGENTS.md` | 必须遵守的编码、测试、安全和发布规则；优先级高于本文件。 |
| `README.md` / `README.en.md` | 产品级定位、双平台入口和用户可见安全边界。 |
| `docs/PROJECT.md` | 维护者架构、目录、素材与发布总览。 |
| `docs/platforms.md` | 平台能力、持久化路径、独立版本策略和主题 schema。 |
| `macos/app/Sources/` | SwiftUI 原生应用。 |
| `macos/scripts/` | 安装、启动、注入、主题事务、诊断、暂停、恢复和构建的实际引擎。 |
| `macos/assets/` | CSS、renderer payload、默认主题和 DMG 资源。 |
| `macos/presets/preset-*/` | 六套内置三图主题；目录 ID 是升级兼容契约。 |
| `macos/tests/` | Shell、Node 和 Swift 回归及打包测试。 |
| `macos/menubar/` | SwiftBar 兼容入口；正式应用也提供原生菜单栏入口。 |
| `windows/scripts/` | PowerShell 安装/配置/托盘/恢复及 Node injector。 |
| `windows/assets/` | Windows 单图主题 CSS、renderer 和默认主题。 |
| `windows/tests/` | PowerShell 与 Node 回归。 |
| `.github/workflows/ci.yml` | Linux 静态/Node 检查，以及 Windows PowerShell 5.1/7 测试。 |

### macOS SwiftUI 模块

| 文件 | 职责 |
|---|---|
| `PaletideApp.swift` | 应用入口、`WindowGroup` 和菜单栏入口。 |
| `Views.swift` | 主题库、运行状态、关于与更新、三图导入和裁切预览。 |
| `AppModel.swift` | 主状态机、用户确认、组件门禁、主题操作、诊断和后台刷新。 |
| `EngineController.swift` | Swift 与 shell 引擎边界；命令超时、取消和子进程树清理。 |
| `Models.swift` | 主题 schema、三图角色、运行状态和组件状态。 |
| `ThemePreviewAnalysis.swift` | 本地亮度、焦点和安全区分析。 |
| `ThemeCropMath.swift` | 非破坏性 `cover` 裁切、焦点和缩放换算。 |
| `ThemeDesignerViews.swift` | 设计师模板选择、三栏图层编辑器、画布手势和属性面板。 |
| `ThemeCompositionRenderer.swift` | Core Graphics 宽屏/紧凑构图、透明装饰输出和共享最终预览。 |
| `UpdateController.swift` | 公共 GitHub Release 检查、语义版本比较、响应边界与固定 DMG 下载通道。 |

应用本身不直接操作 CDP。发行包把 proven engine 放在 `Paletide.app/Contents/Resources/engine`，`EngineController` 调用其中脚本，并把稳定副本安装到用户目录。应用 bundle id 是 `com.feiaway.paletide`，构建目标为 macOS 13+ 的 `arm64 + x86_64` universal binary。

## 4. macOS 关键链路

### 安装组件

```text
AppModel.installComponents()
  -> EngineController.install()
  -> bundled scripts/install-dream-skin-macos.sh --no-launchers --no-launch
  -> 发现 bundle id com.openai.codex 的 Codex.app 或 ChatGPT.app
  -> 校验官方代码签名、OpenAI Team ID 2DC432GLL2、架构和 bundled Node
  -> 只停止身份完全匹配的旧 watcher
  -> 暂存并替换 ~/.codex/codex-dream-skin-studio
  -> 刷新 preset-*，保留 custom-* 用户主题
  -> 校验完整 payload，并备份可恢复的外观配置
```

组件安装/修复/更新与主题应用是两个显式步骤。浏览或应用主题不得暗中安装组件或重启 Codex；这条边界由 `component-setup-gate.test.swift` 和静态断言保护。

### 主题应用和主题工作室

标准主题继续使用 `schemaVersion: 1`。根 `image` 是旧组件和 Windows 的回退字段；macOS 可选扩展 `artworks.homeHero`、`homeBackground`、`taskBackground`、`colors` 和 `effects`。设计师主题单独使用 `schemaVersion: 2` 与 `kind: "composition"`，并增加 `variants`、`components`、完整源 `composition` 和根级任务背景源 `taskBackground`；两种契约的完整字段见 `docs/platforms.md`。

```text
applyTheme / saveThemeEditor / saveCompositionTheme
  -> 深度状态检查和必要的重启确认
  -> switch-theme-macos.sh 或 load-image-theme-macos.sh
  -> v2 先由 ThemeCompositionRenderer 生成宽屏/紧凑运行素材
  -> theme-transaction.mjs create/update/duplicate（结构化 options JSON）
  -> stage-theme.mjs 稳定读取并限制路径/大小
  -> injector.mjs --check-payload
  -> 内容哈希图片先发布，最后原子发布 theme.json 作为提交标记
  -> 可信 CDP 存在时 hot reapply，否则进入完整启动链路
```

- SwiftUI 可导入 PNG、JPEG、HEIC、TIFF、WebP。
- 源图每张最多 50 MB；准备后的 payload 图每张最多 16 MB，去重后三图总计最多 32 MB。
- 任一边最多 16384px，总像素最多 50MP。
- 路径必须位于受管主题目录，拒绝 symlink 逃逸、空文件、畸形配置和不支持格式。
- 新建、编辑和复制都在临时目录完整生成和验证；owner 锁可从崩溃/取消中恢复，失败不能破坏原主题或当前活动主题。
- v2 保存完整源图层及根级任务背景源图，但 runtime 只消费受控构图输出；`artworks.taskBackground` 必须使用中性焦点、缩放和效果，injector 不读取根级源图。编辑器和 injector 都不得把 v2 当作 v1 保存；设计师主题需要新版运行组件时，App 应先提示更新组件。
- v2 的 `kind: "composition"` 必须显式存在；Swift 主题库在把持久化图片名转换为编辑器绝对路径前，会验证所有运行图、装饰图、任务源图和图片图层均为主题目录内的非 symlink 哈希文件，行为与 Node schema/staging 的 containment 边界一致。

### 启动和注入

```text
start-dream-skin-macos.sh
  -> 重新发现并严格校验官方 app 与 bundled Node
  -> 复用已保存端口，或从 9341 起选择空闲端口
  -> 必要时先取得用户明确同意，再重启官方应用
  -> 使用 --remote-debugging-address=127.0.0.1 启动
  -> injector.mjs --watch
  -> 验证监听进程、Browser ID、loopback WebSocket、app:// 目标和真实 shell DOM
  -> 写 state.json，注入并执行 live verifier
```

`injector.mjs` 将本地图像转成 data URL，与 `dream-skin.css`、`renderer-inject.js` 和主题数据组成 payload。它注册 early script，监听 renderer、路由和主题文件变化并重新注入。`renderer-inject.js` 只加样式、根属性和路由 class；装饰层不得截获点击，真实控件必须保持交互。

### 暂停与恢复

- Pause 停止身份匹配的 watcher，在可信 CDP 上移除实时主题并记录 paused；Codex 和调试口可能仍在。
- Restore 停止 watcher、移除实时 DOM/CSS，按请求选择性恢复配置，并不带调试参数正常重开官方应用。
- 停进程前必须匹配 PID、启动时间、Node 路径、injector 路径、端口和应用身份。活 PID 身份不一致时保留 state 并失败关闭，绝不能猜测性 kill。
- 状态检查默认使用廉价的文件/进程路径；`--deep` 才探测 CDP。
- Pause、Restore、doctor 和清理路径必须始终可用，不能依赖账号、凭证或网络。

## 5. macOS 2.1.0 无授权契约与旧版迁移

macOS `1.7.0` 至 `2.0.0` 曾包含在线激活、Keychain 授权码、设备绑定签名租约和 48 小时离线宽限。该体系从 `2.1.0` 起整体退役；这是有意的产品契约，不是临时绕过或 fail-open：

- App 不展示授权管理页，不持有授权状态，也不在安装、启动、主题操作或组件更新前执行授权门禁。
- 打包引擎不包含 `license-check.mjs`、`license-lease.mjs` 或 `license-public-key.pem`；shell 与 injector 不动态加载授权模块，也不轮询租约。
- Paletide 不生成或发送授权用安装 ID，不访问旧授权服务器，不创建或读取 Paletide 授权 Keychain 项。
- 从 2.0.0 升级时，旧授权文件即使仍在用户目录中也会被忽略。迁移过程不自动删除 Keychain 或 `~/Library/Application Support/Paletide`，因为清除用户数据必须是单独、明确的维护动作。
- 公开 GitHub Release 更新检查保持不变，并且是 Paletide 唯一主动联网行为；请求失败不得影响任何本地功能。
- 回归测试必须用没有账号、授权码、租约、Keychain fixture 或网络的环境覆盖安装、启动、主题切换和打包，并断言旧授权文件、入口和服务地址不会重新进入源码或发行包。

`macos/CHANGELOG.md` 与 Git 历史中的 1.7.x 授权记录是已发布行为的历史事实，不能为减少关键字命中而改写或删除。

## 6. Windows 后续开发目录

`windows/` 当前不属于受支持产品，也不参与 macOS `2.1.0` 开发或发布。目录中保留了依赖 Store 版 `OpenAI.Codex`、Windows PowerShell 5.1+ 和 Node.js 22+ 的早期实现，供后续继续开发。

- 通过 Store 包清单的 AppUserModelId 和 `IApplicationActivationManager` 传递 CDP 参数，不直接执行受 WindowsApps ACL 限制的路径。
- 默认端口 `9335`，冲突时扫描后续空闲端口。
- watcher 持有 Browser WebSocket 作为身份锚；托盘支持导入单图、保存/切换、暂停、重应用和完整恢复。
- Store 包身份、PID、启动时间、Browser ID、Node 和 injector 路径必须完整匹配后才能停止进程。
- Windows 当前不消费 macOS `artworks` 三图扩展。除非用户明确恢复 Windows 开发，不要为 macOS 任务同步 Windows 版本、功能或文档声明。

Windows 的严格 UTF-8/TOML、路径 containment、进程身份和恢复规则与 macOS 同等重要。非 ASCII 的 PowerShell 5.1 源文件必须保留 UTF-8 BOM。

## 7. 本机持久化路径

### macOS

| 用途 | 路径 |
|---|---|
| 正式应用 | `/Applications/Paletide.app` |
| 应用内引擎 | `Paletide.app/Contents/Resources/engine` |
| 已安装引擎 | `~/.codex/codex-dream-skin-studio` |
| 主题、状态、日志 | `~/Library/Application Support/CodexDreamSkinStudio` |
| 当前主题 / 主题库 / 原图 | 上述目录下 `theme/`、`themes/`、`images/` |
| 会话 / 配置备份 | 上述目录下 `state.json`、`theme-backup.json` |
| Codex 配置 | `~/.codex/config.toml` |

### Windows

| 用途 | 路径 |
|---|---|
| 受管引擎 | `%LOCALAPPDATA%\CodexDreamSkin\engine` |
| 状态、日志和主题 | `%LOCALAPPDATA%\CodexDreamSkin` |
| Codex 配置 | `%USERPROFILE%\.codex\config.toml` |

`codex-dream-skin-studio`、`CodexDreamSkinStudio`、`CodexDreamSkin`、`dream-skin-*`、`data-dream-*`、旧 launchd label 和现有 `preset-*` ID 都是刻意保留的升级兼容契约。不要因为产品或仓库已经更名为 Paletide 就批量重命名。

## 8. 不可破坏的工程边界

1. CDP 只允许 `127.0.0.1` / loopback，不得暴露到局域网或公网。
2. 不修改、解包、重签或替换官方应用、`app.asar`、WindowsApps。
3. 不触碰 API Key、Base URL、`auth.json`、模型供应商配置或私人对话。
4. `config.toml` 必须严格 UTF-8、同目录原子写、可恢复备份，并保留中文路径、换行风格、注释和无关 TOML。无法可靠理解的 TOML 形状必须原样拒绝，不能“尽力重写”。
5. 受管路径要拒绝 symlink、junction/reparse point 和目录逃逸。状态不确定时 fail closed。
6. 已运行 Codex 的重启必须先得到用户明确确认；未知或身份不匹配的进程绝不结束。
7. 主题图片必须先校验格式、字节、尺寸和像素数；背景素材不得包含伪造的窗口、控件、文字、Logo 或水印。
8. 正式素材必须登记在 `macos/ASSET_MANIFEST.json`，同步许可/来源记录并通过哈希和商用审核。
9. 安装后的应用和引擎不能依赖源码仓库路径；用户移动或删除源码后仍要可用。
10. macOS CSS/renderer 改动必须在真实首页和任务页验证，并检查侧栏、项目选择、建议卡、输入框、任务侧面板、hover/focus 和 resize。

## 9. 测试与常用命令

| 目的 | 命令 |
|---|---|
| macOS 全量回归 | `cd macos && npm test` |
| macOS 环境/可选 live 诊断 | `macos/scripts/doctor-macos.sh` |
| Windows 全量回归 | `powershell -NoProfile -File windows\tests\run-tests.ps1` |
| macOS 本地测试发行 | `macos/scripts/build-release.sh` |
| 客户包复制 | `macos/scripts/build-client-release.sh <output.zip-or-dmg>` |
| 检查工作区 | `git status --short --branch && git diff --check` |

`npm test` 使用安装的 ChatGPT/Codex bundled Node，默认先找 `/Applications/ChatGPT.app/Contents/Resources/cua_node/bin/node`。CI 另外在 Linux 跑 shell/Node 静态检查和 portable regressions，并在 Windows 同时跑 PowerShell 5.1 与 PowerShell 7。

## 10. macOS 发布门禁

- 版本变更至少同步 `macos/VERSION`、`macos/package.json`、`macos/CHANGELOG.md`、`common-macos.sh`、`injector.mjs` 和用户说明中的硬编码版本；不要只改一个文件。
- `build-release.sh` 的默认产物仍标记为 `local-test-not-for-distribution`。当前用户在尚无 Developer ID 时允许临时发布经完整测试的 ad-hoc DMG，但 Release 必须醒目标注未签名、未公证及“隐私与安全性 > 仍要打开”步骤，不得伪称正式签名包。
- 正式构建必须设置 `DISTRIBUTION=1`、`CODE_SIGN_IDENTITY='Developer ID Application: ...'`、`NOTARY_PROFILE='...'`；正式模式不能 `--skip-tests`。
- 门禁包含 App 和 DMG 的 Developer ID 签名、Hardened Runtime、公证、staple、Gatekeeper、ZIP/DMG 打包及当前版本 `SHA256SUMS.txt`。
- 发布脚本不会强制 Git 工作区干净，也不会创建 Git tag。发布者必须额外确认提交、版本策略、远端 Release 和最终产物。
- 正式发布前仍要在干净用户环境完成 install -> live verify -> reload -> pause/restore -> reinstall，并确认官方 Codex 签名没有变化。

## 11. Git 演进

Git 历史从一次 `1.5.0` 整体导入开始。`macos/CHANGELOG.md` 中 `1.0.0` 到 `1.4.0` 是产品历史，不是仓库中可逐提交追溯的 commit。

| 日期 | 提交 | 关键变化 |
|---|---|---|
| 2026-07-18 | `d6062f8` | 整体导入 Paletide 1.5.0：macOS、Windows、CI、文档和约 2 万行实现。 |
| 2026-07-18 | `455ac14` | Windows 版本元数据对齐到 1.5.0。 |
| 2026-07-18 | `de10397` | 引导式 Finder DMG、Applications 拖放、说明目录和打包测试。 |
| 2026-07-18 | `8d2e5de` | 隔离 DMG 测试卷和并发构建。 |
| 2026-07-18 | `c3d6e37` | macOS 首页/任务页实时主题布局预览和分析测试。 |
| 2026-07-18 | `dde4ef1` | 1.5.1：窗口 resize 防抖，避免连续昂贵布局读取。 |
| 2026-07-18 | `1806289` | 1.5.2：组件安装门禁，禁止主题操作隐式安装/升级。 |
| 2026-07-19 | `1341353` | 单个大提交交付 1.6.0-1.6.5：三图主题、六套原创素材、裁切/缩放与视觉修复。 |
| 2026-07-19 | `ed32f95` | 仓库改名为 `Houtx/Paletide-App`；产品名和内部兼容路径不变。 |
| 2026-07-19 | `e075892` | 交付 macOS 1.7.1 授权续租、离线宽限、Keychain 非阻塞初始化和版本门禁。 |
| 2026-07-19 | `80117fc` | 修复 CI 中打包素材检查 helper 被 Node 测试 glob 误执行的问题。 |
| 2026-07-20 | `842a81b` | 交付 macOS 1.8.0 GitHub Release 更新检查、应用内提示、固定 DMG 下载通道和回归测试。 |
| 2026-07-22 | `adfbc7f` | 交付 macOS 1.9/2.0 主题工作室、设计师模式、图片即时校验和官网入口。 |
| 2026-07-22 | `6ed7b3c`、`4858e64`、`6ff23cb` | 修复 macOS 专用事务回归在 Linux portable CI 中的边界，并通过 CI。 |
| 2026-07-22 | 公共 `6fbccf8` / `v2.0.0` | 发布未 Developer ID 签名、未公证的公开 DMG；固定下载 URL 保持不变。 |
| 2026-08-14 | `e0b909e` | 为源码仓库公开化补齐 MIT License、贡献指南、行为准则、安全政策、Issue/PR 模板及中英文开源 README。 |

当前工作区继续开发尚未发布的 macOS `2.1.0`：移除 1.7.0 至 2.0.0 的授权体系，改为安装即用。完成提交、推送和公开发布后，应在此处补充最终提交与 Release 事实，不要提前把 2.1.0 写成公共 Latest。

早期产品演进可概括为：1.0 可逆 loopback CDP 注入；1.1 主题库/菜单栏/热切换；1.2 本地图像分析和严格安全；1.3 SwiftUI 原生应用与客户包；1.4 素材溯源及正式签名/公证门禁；1.5 Paletide 品牌升级并保留旧内部标识。

## 12. 接手任务时的建议顺序

1. 读 `AGENTS.md`，运行 `git status --short --branch`，先理解并保护现有工作区改动。
2. 默认任务范围是当前尚未发布的 macOS `2.1.0` 主线；只有用户明确恢复 Windows 开发时才进入 `windows/`。
3. 从 SwiftUI -> `EngineController` -> shell -> injector -> renderer 的调用链定位，不要只改用户界面或只改 payload 一端。
4. 先补与风险相称的自动测试，再跑对应平台全量测试；CSS/注入和进程生命周期变化还必须实机验证。
5. 发布前处理版本/CI 策略、更新 changelog 和用户文档、核对素材清单，并完成签名、公证及 live signoff。
