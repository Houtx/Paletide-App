# 隐私与本地处理

Paletide 是适用于 Codex 桌面端的非官方主题工具。

- 不需要注册 Paletide 账号、购买或输入授权码，不包含广告、行为分析或遥测。
- Paletide 不连接授权服务器，不生成授权用的匿名安装 ID，也不在 macOS 钥匙串中保存 Paletide 授权数据。安装组件、编辑和应用主题、诊断、暂停及恢复均不依赖 Paletide 网络服务。
- Paletide 启动时会在后台检查最新版本，“关于与更新”页也可由用户手动检查。检查过程仅向 `https://api.github.com/repos/Houtx/Paletide-App-Public-Release/releases/latest` 发送普通 HTTPS GET 请求；GitHub 可以看到连接 IP 和标准 HTTPS 请求元数据。
- 更新检查不会发送安装或设备 ID、主题图片、自定义主题内容或 Codex 对话。它不是行为分析或遥测，检查失败也不会影响主题功能。
- 发现新版本后，Paletide 只会在用户确认时用默认浏览器打开固定地址 `https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg`。Paletide 不会自动下载、执行或替换 App；用户需自行打开 DMG 并覆盖安装。
- 导入的图片和自定义主题仅保存在当前 Mac 的 `~/Library/Application Support/CodexDreamSkinStudio` 中，Paletide 不会上传它们。该目录名是为了保留老用户数据而延续的旧版兼容标识。
- 图片分析完全在本机完成；Paletide 不会读取或上传 Codex 对话或 Codex 账号信息。
- 主题通过绑定到 `127.0.0.1` 的本机调试连接应用，不会对局域网或互联网开放端口。
- “恢复官方外观”会停止主题会话并以普通方式重开 Codex。“暂停”只移除当前注入，调试端口可能保留到 Codex 退出。
- 诊断报告只包含应用/组件版本、系统版本与运行状态；不包含设备 ID、主题图片、`auth.json`、`config.toml`、API 密钥、完整用户路径或进程命令。导出只在用户主动选择保存位置时发生。
- 官方 Codex 应用自身的网络通信和数据处理仍遵循 OpenAI 的条款与隐私政策，不属于 Paletide 的处理范围。

用户应仅导入自己创作、已获授权或有权使用的图片。
