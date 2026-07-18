# Paletide

<p align="center">
  <strong>中文</strong> · <a href="./README.en.md">English</a>
</p>

<p align="center">
  <strong>让工作台随色彩流动。</strong><br>
  适用于 Codex / ChatGPT macOS 桌面端的非官方主题工具 · 本机运行 · 不改官方安装包
</p>

<p align="center">
  一张图，一种心情 · 写代码，也要有氛围感
</p>

<p align="center">
  非 OpenAI 官方产品。不修改 <code>.app</code> / <code>app.asar</code> / WindowsApps。
</p>

## 内置主题

正式包内置 6 套无人物、无第三方商标的主题：原创生成主题 **珊瑚流光 / Coral Flow**，以及 **午夜极光、樱粉晨曦、琥珀黄昏、森野薄雾、赛博霓虹** 5 套确定性程序化主题。`preset-romantic-rose` 是为旧版本保留的 `legacy compatibility` 内部 ID，对外显示名已统一为「珊瑚流光」。

珊瑚流光是为本项目生成的原创抽象背景，另外 5 套由仓库内的确定性脚本生成；均不包含真人、角色形象或第三方 Logo。每个随包视觉文件的来源、用途、SHA-256、许可和商用审核结果都记录在 [`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json)，人类可读的授权说明见 [`macos/ASSET_LICENSES.md`](./macos/ASSET_LICENSES.md) 与 [`macos/references/asset-provenance.md`](./macos/references/asset-provenance.md)。

从仓库安装并一键切换（macOS）。下面的脚本名和引擎目录为旧版本升级保留的 `legacy compatibility` 路径：

```bash
cd macos
./scripts/install-dream-skin-macos.sh --no-launch
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh \
  --id preset-romantic-rose
```

Windows 使用本地主题仓库与系统托盘，并会预置同一套「珊瑚流光」。首次从仓库使用以下 `legacy compatibility` 脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\scripts\install-dream-skin.ps1
powershell -ExecutionPolicy Bypass -File .\windows\scripts\start-dream-skin.ps1
```

启动后可直接从「已保存主题 → 珊瑚流光」切换；不需要跨目录手动导入。托盘里的「更换背景图」仍可导入你自己的纯背景，保存后继续一键切换。用户导入的图片只保存在本机，不会被加入内置素材清单；公开分发自定义主题前，仍需由用户确认相应版权、肖像权和商标权。

## 它能做什么

- **真·可交互**：侧栏、建议卡、项目选择、输入框都是原生控件，不是整窗假截图贴上去
- **真背景层**：一张 16:9 纯壁纸连续铺满整窗，首页突出氛围，任务页自动降低干扰
- **可换图**：换一张喜欢的纯背景，自适应焦点、安全区和配色后变成你的主题
- **可存主题**：macOS 原生应用与 Windows 系统托盘都能保存/切换本地主题
- **小白界面**：macOS 提供原生主题库、图片导入、运行状态与一键恢复，不需要终端
- **可恢复**：一键还原官方外观
- **相对安全**：本机回环 CDP 注入，不改官方二进制与签名

## 快速开始

仓库内按平台放了现成脚本。Paletide 的主要产品是 macOS 原生应用，Windows 目录保留兼容实现：

| 平台 | 目录 | 入口 |
|------|------|------|
| Apple Silicon / Intel Mac | [`macos/`](./macos/) | `Paletide.app`（推荐） |
| Windows | [`windows/`](./windows/) | `legacy compatibility`：`scripts/install-dream-skin.ps1` → `start-dream-skin.ps1` |

更细的说明：

- Mac：[`macos/README.md`](./macos/README.md)
- Windows：[`windows/SKILL.md`](./windows/SKILL.md)
- 路径对照：[`docs/platforms.md`](./docs/platforms.md)
- 可直接复制的参考生图模板：[`docs/reference-background-prompt-guide.md`](./docs/reference-background-prompt-guide.md)
- 项目记录：[`docs/PROJECT.md`](./docs/PROJECT.md)

正式 macOS 发行包使用 `paletide-macos-v<版本号>.dmg` 和 `paletide-macos-v<版本号>.zip` 命名。历史脚本与本机数据目录会继续兼容，不代表当前产品名。

## 反馈与贡献

- **Issue：** 请用 [Issue 模板](./.github/ISSUE_TEMPLATE/)（Bug / 功能）；已关闭空白 Issue。提交前建议先跑 Verify / Restore 自检。
- **PR：** 请按 [PR 模板](./.github/pull_request_template.md) 写清改动，并勾选对应自测（如 `macos/tests/run-tests.sh`、verify / restore）。

## 安全边界

- CDP 只绑 `127.0.0.1`，主题运行期间勿跑来路不明的本机程序
- 不修改官方安装目录与代码签名
- **不会**自动改写 API Key / Base URL；中转与换肤分开

## 许可与声明

- 见 [`LICENSE`](./LICENSE)（MIT）与 [`macos/NOTICE.md`](./macos/NOTICE.md)
- 非 OpenAI 官方产品；Codex 及相关权利归其权利人
- 内置视觉素材均须登记在 [`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json) 并通过商用审核；用户自行导入的素材不包含在软件许可中

---

Star 一下，然后让 Paletide 把工作台变成今天想要的样子。
