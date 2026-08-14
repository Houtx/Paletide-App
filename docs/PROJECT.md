# Paletide 项目记录

> 面向维护者的项目说明。用户安装与使用方式见 [`../README.md`](../README.md)。

## 1. 产品定位

Paletide 是面向 macOS 普通用户的原生主题管理器，适用于 Codex / ChatGPT 桌面端：

- 用 SwiftUI 提供主题库、标准主题工作室、可编辑图层的设计师模式、运行状态、诊断、暂停和恢复入口
- 通过仅监听 `127.0.0.1` 的 CDP 向 Codex Desktop 注入主题
- 不修改官方 `.app`、`app.asar`、代码签名、API Key 或 Base URL
- 保留 Codex 原生控件和交互，不使用整窗静态图片模拟界面
- 所有用户图片和主题状态都保存在本机

本项目是独立第三方工具，并非 OpenAI 官方产品。

## 2. 产品与开源原则

1. 首发平台为 macOS，安装、切换和恢复都必须通过图形界面完成。
2. 默认流程不要求终端、SwiftBar 或用户自行安装 Node.js。
3. macOS 2.1.0 起安装即用，不要求 Paletide 账号、授权码、授权服务器或授权用 Keychain 项；本地主题功能不得依赖 Paletide 网络服务。
4. 项目源码按 MIT License 开放；代码、素材和第三方依赖必须保留各自的许可与来源记录。
5. 内置素材以原创抽象图形为主，保留源文件和生成记录。
6. 不随发行包提供可识别个人、受保护角色、商标、签名或第三方品牌素材。
7. 用户导入的图片不上传、不重新分发，并在导入前提示确认使用权。
8. 失败必须有明确提示、可取消操作和可执行的恢复路径。
9. 每个正式版本都要通过自动测试、签名检查和实机主题切换验证。

## 3. 运行架构

```text
Paletide.app
    |  选择、编辑、复制主题 / 诊断 / 恢复
    v
本机主题引擎与状态目录
    |  CDP，仅 127.0.0.1
    v
Codex Desktop
    |  注入 CSS 与主题数据
    v
原生侧栏、输入框和任务视图 + 主题外观
```

详细平台路径见 [`platforms.md`](./platforms.md)。

## 4. 仓库结构

```text
Paletide/
├── README.md
├── README.en.md
├── docs/
│   ├── PROJECT.md
│   ├── platforms.md
│   ├── promo-copy.md
│   ├── reference-background-prompt-guide.md
│   ├── reference-background-prompt-guide.en.md
│   ├── background-generation-prompts.md
│   └── images/
│       └── presets/
│           └── romantic-rose-source.png
├── macos/
│   ├── app/               # SwiftUI 应用源码
│   ├── assets/            # 注入负载与应用资源
│   ├── presets/           # 内置主题包
│   ├── scripts/           # 安装、运行、诊断、恢复与打包
│   └── tests/
└── windows/               # Windows 兼容实现
```

## 5. macOS 本机路径

| 用途 | 路径 |
|---|---|
| 已安装引擎 | `~/.codex/codex-dream-skin-studio`（`legacy compatibility` 路径） |
| 状态与用户主题 | `~/Library/Application Support/CodexDreamSkinStudio`（`legacy compatibility` 路径） |
| 正式应用 | `/Applications/Paletide.app` |

应用和引擎不能依赖源码仓库的本地路径。用户移动或删除源码目录后，已安装版本仍应正常运行。

## 6. 内置素材基线

当前 macOS 发行包含「云窝小獭」「轨道星港」「环潮远境」「雾杉晨谷」「深海流萤」和「纸境工坊」六套原创三图主题，不含可识别人物、现成角色或第三方品牌元素。

| 资产 | 路径 | 说明 |
|---|---|---|
| 主题包 | `macos/presets/preset-*/` | 每套包含顶部图、首页背景图、任务页背景图与 `theme.json` |
| 生成源与记录 | `macos/references/generated/` | 完整提示词、源图哈希、审核结果与派生脚本 |
| 生成规范 | `docs/reference-background-prompt-guide.md` | 三图尺寸、商用素材规则与验收清单 |

六个既有 `preset-*` 目录名只用于识别已有安装，属于 `legacy compatibility`，不作为展示名。新增主题必须使用新的唯一 ID，并同时提供 `theme.json`、`home-hero.jpg`、`background.jpg` 和 `task-background.jpg`。根 `image` 仍指向首页背景，供旧组件回退。

## 7. 安全边界

- CDP 只能监听回环地址，不能暴露到局域网或公网。
- 不修改 Codex 官方安装目录、资源包或签名。
- 不读取或改写用户的 API Key 与 Base URL。
- 配置文件必须使用严格 UTF-8、原子写入和可恢复备份。
- 导入失败不能破坏当前主题；恢复操作必须清理注入状态并重新启动官方外观。
- 主题编辑必须先写入本地草稿和暂存目录；只有显式“保存并应用”才允许更新活动主题。
- 自定义效果只能使用受校验的颜色、枚举和有限范围数值，不能注入用户 CSS、HTML 或 JavaScript。
- 持续动效只允许出现在首页，必须响应“减少动态效果”、窗口缩放和页面隐藏状态；任务正文区保持静态可读。
- 日志、发布包和文档不得包含密钥、认证文件、私人对话或用户图片。
- Paletide 唯一主动联网行为是读取公共 GitHub Release 元数据以检查更新；请求不得附带设备标识、主题、图片或 Codex 内容。

## 8. 发布检查

正式发布 macOS 版本前：

1. 更新 `macos/VERSION` 与 `macos/CHANGELOG.md`。
2. 运行 `cd macos && npm test`。
3. 设置 `DISTRIBUTION=1`、`CODE_SIGN_IDENTITY` 与 `NOTARY_PROFILE`，运行 `macos/scripts/build-release.sh` 构建 `paletide-macos-v<版本号>.zip`、`paletide-macos-v<版本号>.dmg` 与 SHA-256 文件。
4. 确认应用为 Apple Silicon 与 Intel 通用二进制，且应用和 DMG 均已通过 Developer ID 签名、公证、票据装订与 Gatekeeper 验证。
5. 在真实 Codex 首页和任务页测试应用、切换、取消、暂停、诊断和恢复。
6. 在干净用户环境验证首次安装和升级安装。
7. 检查发行包只包含批准的内置素材与文档。
8. 确认 App、运行引擎和发行包中没有旧授权脚本、公钥、授权服务器地址、授权 UI 或授权门禁入口。

## 9. 常用维护动作

| 动作 | 命令或位置 |
|---|---|
| 运行 macOS 测试 | `cd macos && npm test` |
| 检查本机环境 | `macos/scripts/doctor-macos.sh` |
| 构建本地测试包 | `macos/scripts/build-release.sh`（产物明确标注不可分发） |
| 构建正式包 | `DISTRIBUTION=1 CODE_SIGN_IDENTITY='Developer ID Application: ...' NOTARY_PROFILE='...' macos/scripts/build-release.sh` |
| 拷贝正式客户包 | 使用同一组正式分发环境变量运行 `macos/scripts/build-client-release.sh <output.zip>` |
| 修改主题生成规范 | `docs/reference-background-prompt-guide.md` 与英文版 |
| 修改宣传文案 | `docs/promo-copy.md` |

架构、素材政策或发布流程发生变化时，应同步更新本文件与 `docs/platforms.md`。
