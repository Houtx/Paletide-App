# Paletide

<p align="center">
  <strong>中文</strong> · <a href="./README.en.md">English</a>
</p>

<p align="center">
  <strong>让工作台随色彩流动。</strong><br>
  适用于 Codex / ChatGPT macOS 桌面端的非官方主题工具 · 本机运行 · 不改官方安装包
</p>

<p align="center">
  三幅画面，一种心情 · 写代码，也要有氛围感
</p>

<p align="center">
  非 OpenAI 官方产品。不修改 <code>.app</code> / <code>app.asar</code> / WindowsApps。
</p>

<p align="center">
  <a href="https://github.com/Houtx/Paletide-App"><code>Houtx/Paletide-App</code></a>
</p>

## 获取源码

本项目的 GitHub 仓库为 [`Houtx/Paletide-App`](https://github.com/Houtx/Paletide-App)，当前保持为私有仓库。克隆前需要先登录已获授权的 GitHub 账号：

```bash
git clone https://github.com/Houtx/Paletide-App.git
cd Paletide-App
```

## 内置主题

正式 macOS 包内置 6 套无人像、无现成角色形象、无第三方商标的三图主题：**云窝小獭、轨道星港、环潮远境、雾杉晨谷、深海流萤、纸境工坊**，分别覆盖可爱动物、科技飞船、行星、风景、深海和纸艺类别。六个既有 `preset-*` 内部 ID 仅为旧版本原位升级保留，不代表当前主题名。

每套包含首页顶部窗口图、首页背景图和任务页背景图。共 18 张图都是为 Paletide 生成的原创素材，未使用参考图输入；来源、用途、SHA-256、许可和商用审核结果记录在 [`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json)，人类可读的授权说明见 [`macos/ASSET_LICENSES.md`](./macos/ASSET_LICENSES.md) 与 [`macos/references/asset-provenance.md`](./macos/references/asset-provenance.md)。

从仓库安装并一键切换（macOS）。下面的脚本名和引擎目录为旧版本升级保留的 `legacy compatibility` 路径：

```bash
cd macos
./scripts/install-dream-skin-macos.sh --no-launch
~/.codex/codex-dream-skin-studio/scripts/switch-theme-macos.sh \
  --id preset-romantic-rose
```

Windows 使用本地主题仓库与系统托盘；当前兼容实现继续使用单图主题，未包含 macOS 1.6.0 的三图编辑器。首次从仓库使用以下 `legacy compatibility` 脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\scripts\install-dream-skin.ps1
powershell -ExecutionPolicy Bypass -File .\windows\scripts\start-dream-skin.ps1
```

macOS 中选择一张图后，Paletide 会先把它填入三个画面位，用户可以再分别替换；每个画面位都有实时比例裁切预览，可直接拖动调整显示区域。用户图片只保存在本机，不会被加入内置素材清单；公开分发自定义主题前，仍需由用户确认相应版权、肖像权和商标权。

## 它能做什么

- **真·可交互**：侧栏、建议卡、项目选择、输入框都是原生控件，不是整窗假截图贴上去
- **三层画面**：首页顶部窗口图、首页背景图和任务页背景图各司其职，保留原生控件交互
- **所见即所得**：导入时可切换首页/任务页预览，并在实时比例裁切区里拖动每张图的焦点
- **向后兼容**：旧的单图主题无需重做，会自动用同一张图填充三个画面位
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
