# Paletide AI Handoff

> 最后核对：2026-07-20。先读根目录 `AGENTS.md`，再读本文件。这里是项目地图和当时的工作区快照，不是替代代码的永久事实；开始工作前仍要运行 `git status` 并核对相关源码。

## 1. 三十秒认识项目

Paletide 是官方 Codex / ChatGPT Desktop 的第三方本地主题工具。它启动官方桌面应用的 loopback CDP，在渲染器中注入 CSS、主题数据和少量路由标记；真实侧栏、输入框、建议卡、任务页和交互仍由官方应用提供。

- macOS 是主产品：SwiftUI 原生应用、六套三图主题、本地图片分析、实时裁切/缩放预览、安装、诊断、暂停和恢复。
- 当前只支持 macOS。`windows/` 保留的是后续开发代码，不属于当前产品发布范围，也没有 macOS 三图编辑器和授权门禁。
- 不修改官方 `.app`、WindowsApps、`app.asar` 或代码签名，也不读取或改写 API Key、Base URL、`auth.json`。
- CDP 只能绑定回环地址。它不能防止同一用户下的其他本机进程访问，所以不用主题时应执行 Restore。
- 用户图片、主题和图片分析留在本机；macOS 授权功能会单独访问授权服务器，但不会上传图片。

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

- 分支：`main`，跟踪 `origin/main`。
- macOS 工作树源码版本是 `1.8.0`；Windows 暂不发布、不随本版本更新。
- `1.8.0` 更新检查功能已通过提交 `842a81b` 进入 `main`；接手时仍要用 `git status` 和 `git log` 复核是否有后续变化。
- `1.7.1` 已包含授权激活、签名租约、15 分钟续租、48 小时断网宽限、运行时门禁和 CI 平台独立版本校验；`1.8.0` 在此基础上增加应用更新提醒。
- 仓库不是 shallow clone。开始工作时用 `git log`、`git tag` 和远端 Release 复核当前状态，不要仅依赖本快照。

### macOS 1.8.0 变化

`1.8.0` 在 `1.7.1` 基础上交付：

- 启动时后台请求公开 GitHub latest-release API；失败不得阻塞主题库、Keychain、授权刷新或运行时清理。
- “关于与更新”页支持手动检查，发现新版本后显示非模态横幅和导航提示。
- 只认严格的 `vMAJOR.MINOR.PATCH` / `MAJOR.MINOR.PATCH` 数字版本，并要求 Release 中存在固定资产 `paletide-macos.dmg`。
- 下载按钮始终打开固定地址 `https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg`，不采用 API 返回的任意下载 URL，不自动下载、执行或替换 App。
- `UpdateController.swift` 负责有大小上限、禁重定向的 GitHub 请求和版本比较；`AppModel` 只编排状态，`Views.swift` 展示更新入口。

公共 DMG 仓库是 `Houtx/Paletide-App-Public-Release`。2026-07-20 发布的 Latest 为 `v1.8.0`，包含 `paletide-macos.dmg` 和 `SHA256SUMS.txt`；DMG SHA-256 为 `9c1dc2db017fce4f45a494443c2986b94951c585c3e393642a7e9f890607d5d4`。官网和 App 都依赖固定 latest-download URL；每次仍要独立验证 Release。

### 2026-07-20 验证快照

- 当前 macOS `1.8.0` 工作树运行 `cd macos && npm test`：完整通过，退出码 0。覆盖更新 API/版本/固定 URL、发布门禁、21 项素材登记、六套预设、授权租约、配置事务、Swift/Node 回归、universal app、签名、ZIP/DMG 和 doctor。
- 当前机器没有 `powershell` 或 `pwsh`，未运行 Windows PowerShell 测试。
- 不要并发运行两套 macOS 测试或 DMG 构建。它们共享 `/tmp/com.feiaway.paletide-dmg-layout.lock`；并发时其中一套会以“could not acquire the test layout lock”退出。
- 原 `main` 最近两次 CI 都因错误地强制 Windows 版本等于 `macos/VERSION` 而失败。`1.7.1` 将版本门禁收敛到当前受支持的 macOS 产品；Windows 后续开发时再建立独立版本门禁。
- 自动测试通过不等于发布验收完成。真实 Codex 首页/任务页、reload、暂停、恢复、重装、干净用户升级和截图仍需人工验证。

## 3. 仓库地图

| 路径 | 职责 |
|---|---|
| `AGENTS.md` | 必须遵守的编码、测试、安全和发布规则；优先级高于本文件。 |
| `README.md` / `README.en.md` | 产品级定位、双平台入口和用户可见安全边界。 |
| `docs/PROJECT.md` | 维护者架构、目录、素材与发布总览；授权细节以本文件和 macOS 文档为准。 |
| `docs/platforms.md` | 平台能力、持久化路径、独立版本策略和主题 schema。 |
| `macos/app/Sources/` | SwiftUI 原生应用。 |
| `macos/scripts/` | 安装、启动、注入、主题事务、诊断、暂停、恢复和构建的实际引擎。 |
| `macos/assets/` | CSS、renderer payload、默认主题、DMG 资源和当前授权公钥。 |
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
| `Views.swift` | 主题库、授权页、运行状态、三图导入和裁切预览。 |
| `AppModel.swift` | 主状态机、用户确认、组件/授权门禁、主题操作、诊断和后台刷新。 |
| `EngineController.swift` | Swift 与 shell 引擎边界；命令超时、取消和子进程树清理。 |
| `Models.swift` | 主题 schema、三图角色、运行状态和组件状态。 |
| `ThemePreviewAnalysis.swift` | 本地亮度、焦点和安全区分析。 |
| `ThemeCropMath.swift` | 非破坏性 `cover` 裁切、焦点和缩放换算。 |
| `LicenseController.swift` | macOS 授权客户端；在线请求、Keychain、租约验证与状态。 |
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
  -> 校验授权（macOS 1.7.0+）
  -> 只停止身份完全匹配的旧 watcher
  -> 暂存并替换 ~/.codex/codex-dream-skin-studio
  -> 刷新 preset-*，保留 custom-* 用户主题
  -> 校验完整 payload，并备份可恢复的外观配置
```

组件安装/修复/更新与主题应用是两个显式步骤。浏览或应用主题不得暗中安装组件或重启 Codex；这条边界由 `component-setup-gate.test.swift` 和静态断言保护。

### 主题应用和导入

主题契约保持 `schemaVersion: 1`。根 `image` 是旧组件和 Windows 的回退字段；macOS 可选扩展 `artworks.homeHero`、`homeBackground`、`taskBackground`，每张图可保存独立 `focusX`、`focusY` 和 `zoom`。完整字段见 `docs/platforms.md`。

```text
applyTheme / importTheme
  -> 深度状态检查和必要的重启确认
  -> switch-theme-macos.sh 或 load-image-theme-macos.sh
  -> stage-theme.mjs 稳定读取并限制路径/大小
  -> injector.mjs --check-payload
  -> 先发布全部图片，最后原子发布 theme.json 作为提交标记
  -> 可信 CDP 存在时 hot reapply，否则进入完整启动链路
```

- SwiftUI 可导入 PNG、JPEG、HEIC、TIFF、WebP。
- 源图每张最多 50 MB；准备后的 payload 图每张最多 16 MB，去重后三图总计最多 32 MB。
- 任一边最多 16384px，总像素最多 50MP。
- 路径必须位于受管主题目录，拒绝 symlink 逃逸、空文件、畸形配置和不支持格式。
- 导入在临时目录完整生成和验证，失败不能破坏当前主题。

### 启动和注入

```text
start-dream-skin-macos.sh
  -> 重新发现并严格校验官方 app 与 bundled Node
  -> 校验本地签名授权（macOS 1.7.0+）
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
- Pause、Restore、doctor 和清理路径不能被授权门禁阻断。

## 5. macOS 授权设计

这部分从 macOS `1.7.0` 起生效，不是 Windows 行为：

- 首次激活向 `https://license.haoyunqiankun.com/v1/check` 发送授权码、匿名 `installation_id`、`product_id=paletide`、应用版本和随机 nonce。
- 授权码存 macOS Keychain；签名租约和 fallback installation ID 存 `~/Library/Application Support/Paletide`，目录权限 `0700`、文件权限 `0600`。
- installation ID 从 IOPlatformUUID 加固定域前缀后做 SHA-256 派生；不上传原始硬件 UUID。
- Swift 和 Node 分别严格验证 Ed25519 envelope 的 schema、产品、设备、nonce、时间和签名；Node 还 pin 住生产公钥指纹。
- 单次在线 lease 最长 24 小时；应用每 15 分钟尝试续租；离线宽限最长 48 小时，且不会超过授权本身到期时间。
- watcher 每 30 秒重新验证本地租约；失效时退出并尽力移除实时主题，这不是每 30 秒发起网络请求。
- 从本机移除授权只清 Keychain 和本地租约，不释放服务端设备名额。

修改这一链路时必须同时核对 Swift 与 Node 的验证语义、`license-public-key.pem` 指纹、打包清单、恢复可用性和对应测试。不要加入环境变量授权绕过或 fail-open 路径。

## 6. Windows 后续开发目录

`windows/` 当前不属于受支持产品，也不参与 macOS `1.8.0` 发布。目录中保留了依赖 Store 版 `OpenAI.Codex`、Windows PowerShell 5.1+ 和 Node.js 22+ 的早期实现，供后续继续开发。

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
| 授权租约 / fallback ID | `~/Library/Application Support/Paletide/` |
| 授权码 | macOS Keychain |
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

早期产品演进可概括为：1.0 可逆 loopback CDP 注入；1.1 主题库/菜单栏/热切换；1.2 本地图像分析和严格安全；1.3 SwiftUI 原生应用与客户包；1.4 素材溯源及正式签名/公证门禁；1.5 Paletide 品牌升级并保留旧内部标识。

## 12. 接手任务时的建议顺序

1. 读 `AGENTS.md`，运行 `git status --short --branch`，先理解并保护现有 dirty worktree。
2. 默认任务范围是当前 macOS `1.8.0`；只有用户明确恢复 Windows 开发时才进入 `windows/`。
3. 从 SwiftUI -> `EngineController` -> shell -> injector -> renderer 的调用链定位，不要只改用户界面或只改 payload 一端。
4. 先补与风险相称的自动测试，再跑对应平台全量测试；CSS/注入和进程生命周期变化还必须实机验证。
5. 发布前处理版本/CI 策略、更新 changelog 和用户文档、核对素材清单，并完成签名、公证及 live signoff。
