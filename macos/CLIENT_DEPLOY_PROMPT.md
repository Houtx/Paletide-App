# Paletide 1.5 macOS 支持提示词

普通用户应直接使用 `Paletide.app`，不再需要把安装 ZIP 发给 Codex 代为部署。

仅在应用的「运行检查」失败时，将下面这段话和检查结果发给支持人员或 Codex：

```text
请诊断我本机的 Paletide macOS 应用。先阅读我提供的「运行检查」输出，再检查下列目录中与故障相关的日志：
~/Library/Application Support/CodexDreamSkinStudio/

上面的目录名是 Paletide 为兼容旧版本而保留的内部路径，请不要重命名、迁移或删除。

安全边界：
- 不修改官方 Codex/ChatGPT `.app`、`app.asar` 或代码签名。
- 不读取或上传 auth.json、API Key、对话内容和客户数据。
- 不关闭非 Codex 进程，不降低系统安全设置。
- 修复后运行 doctor-macos.sh 和 verify-dream-skin-macos.sh 完成真实验证。

最终说明失败原因、实际修复、验证结果和恢复官方外观的方法。
```
