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
  <a href="https://paletide.haoyunqiankun.com/">官网</a> ·
  <a href="https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg">下载 macOS 版</a> ·
  <a href="https://github.com/Houtx/Paletide-App">GitHub 源码</a>
</p>

## 下载与源码

Paletide 以 [MIT License](./LICENSE) 开源。当前正式产品仅支持 **macOS 13 及以上版本**，同时兼容 Apple Silicon 与 Intel Mac。

`main` 当前面向尚未发布的 macOS **2.1.0**：安装和使用不需要 Paletide 账号、授权码或授权服务器，也不会创建 Paletide 授权用的钥匙串项目。公共下载地址在 2.1.0 发布前仍指向旧的 `v2.0.0` DMG，该已发布版可能仍显示原有激活页；只有更新公共 Release 后，固定下载地址才会提供免授权安装包。

- 官网：[`paletide.haoyunqiankun.com`](https://paletide.haoyunqiankun.com/)
- 最新 macOS DMG：[固定下载地址](https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg)
- 源码仓库：[`Houtx/Paletide-App`](https://github.com/Houtx/Paletide-App)

当前公开 DMG 尚未使用 Apple Developer ID 签名或公证。首次打开可能需要在「系统设置 > 隐私与安全性」中确认「仍要打开」；不要通过关闭系统级安全保护来绕过提示。

公开仓库可直接克隆：

```bash
git clone https://github.com/Houtx/Paletide-App.git
cd Paletide-App
```

> [!IMPORTANT]
> `windows/` 保存的是尚未完成的早期实现和后续开发参考，不属于当前正式产品，没有公开安装包，也不承诺现阶段可用或与 macOS 功能一致。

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

macOS 默认的标准主题工作室会把选中的图片填入三个画面位，允许分别替换、裁切、调色并设置材质与受控动效。2.0 的设计师模式另外提供可编辑图层、宽屏/紧凑构图、顶部装饰和输入区角贴，但不替换 Codex 原生导航、文案或交互。编辑过程只更新 Paletide 预览，点击保存并应用后才会更新 Codex。用户图片和构图源数据只保存在本机；公开分发前仍需由用户确认相应版权、肖像权、字体和商标授权。

## 它能做什么

- **真·可交互**：侧栏、建议卡、项目选择、输入框都是原生控件，不是整窗假截图贴上去
- **三层画面**：首页顶部窗口图、首页背景图和任务页背景图各司其职，保留原生控件交互
- **主题工作室**：编辑或复制主题，分别调整三张图片、自动/自定义配色、玻璃质感与受控动效
- **设计师模式**：从模板或空白画布编排透明图片、装饰文字和形状，并分别微调宽屏与紧凑布局
- **所见即所得**：可切换首页/任务页和浅色/深色预览，保存前不会修改正在运行的 Codex
- **向后兼容**：旧的单图主题无需重做，会自动用同一张图填充三个画面位
- **可存主题**：macOS 原生应用可以保存、编辑、复制和切换本地主题
- **小白界面**：macOS 提供原生主题库、图片导入、运行状态与一键恢复，不需要终端
- **安装即用**：macOS 不要求注册、购买授权码或连接 Paletide 授权服务器
- **可恢复**：一键还原官方外观
- **相对安全**：本机回环 CDP 注入，不改官方二进制与签名

## 快速开始

正式使用请下载 macOS 原生应用。仓库中的平台状态如下：

| 平台 | 状态 | 目录 / 入口 |
|------|------|------|
| macOS 13+（Apple Silicon / Intel） | 正式支持 | [`macos/`](./macos/) · `Paletide.app` |
| Windows | 尚未完成，暂不支持 | [`windows/`](./windows/) · 仅供后续开发参考 |

更细的说明：

- Mac：[`macos/README.md`](./macos/README.md)
- Windows 后续开发参考：[`windows/SKILL.md`](./windows/SKILL.md)
- 路径对照：[`docs/platforms.md`](./docs/platforms.md)
- 可直接复制的参考生图模板：[`docs/reference-background-prompt-guide.md`](./docs/reference-background-prompt-guide.md)
- 项目记录：[`docs/PROJECT.md`](./docs/PROJECT.md)

公开下载始终指向公共发行仓库 Latest Release 中的 `paletide-macos.dmg`。源码构建产物可带版本号；历史脚本与本机数据目录会继续兼容，但不代表当前产品名。

## 反馈与贡献

- **Issue：** 请用 [Issue 模板](./.github/ISSUE_TEMPLATE/)（Bug / 功能）；已关闭空白 Issue。提交前建议先跑 Verify / Restore 自检。
- **PR：** 请按 [PR 模板](./.github/pull_request_template.md) 写清改动，并勾选对应自测（如 `macos/tests/run-tests.sh`、verify / restore）。
- **安全问题：** 请按[安全策略](./.github/SECURITY.md)通过 GitHub 私密报告，不要在公开 Issue 中粘贴漏洞细节、凭证或未脱敏诊断信息。

## 安全边界

- CDP 只绑 `127.0.0.1`，主题运行期间勿跑来路不明的本机程序
- 不修改官方安装目录与代码签名
- **不会**自动改写 API Key / Base URL；中转与换肤分开

## 许可与声明

- 源代码和清单内已审核的项目素材按 [`LICENSE`](./LICENSE)（MIT）开源；补充声明见 [`macos/NOTICE.md`](./macos/NOTICE.md)
- 非 OpenAI 官方产品；Codex 及相关权利归其权利人
- 内置视觉素材均须登记在 [`macos/ASSET_MANIFEST.json`](./macos/ASSET_MANIFEST.json) 并通过商用审核；用户自行导入的素材不包含在软件许可中

---

Star 一下，然后让 Paletide 把工作台变成今天想要的样子。
