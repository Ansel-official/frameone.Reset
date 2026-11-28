# 贡献指南

FrameOne 是一个本地优先的照片工作台：拍摄、整理、调色、导出都在本机完成。欢迎提交 issue 和 pull request。

## 环境准备

| 用途 | 需要 |
| --- | --- |
| 通用开发 | Flutter 3.47.0 stable（Dart 3.13.0） |
| Windows 构建 | Visual Studio 2022，勾选「使用 C++ 的桌面开发」 |
| Android 构建 | Android SDK + JDK；发布签名另需 `android/key.properties` |
| Web | Chrome 或 Edge，无额外工具链 |
| 图标脚本（可选） | Node.js 18+ |

## 本地检查

提交前请运行：

```powershell
# Windows
powershell -ExecutionPolicy Bypass -File scripts\check.ps1
```

```bash
# Linux / macOS / Windows Git Bash
bash scripts/check.sh
```

脚本依次执行 `flutter pub get`、`flutter analyze`、`flutter test`。也可以用 `flutter test` 单独运行测试。

## 代码约定

- 遵循 `analysis_options.yaml` 中的 `flutter_lints` 规则，提交前确保 `flutter analyze` 通过。
- 保持本地优先：不引入账号、云同步、遥测或远程模型调用。
- 图像处理放在 `lib/services/` 或 `lib/plugins/`；界面状态集中在 `lib/state/app_state.dart`。
- 新增插件操作时，必须同时更新 `lib/plugins/builtin_plugins.dart` 的操作白名单、`lib/plugins/plugin_api.dart` 中 `PluginOperations.apply` 的实现与参数范围校验。
- 不要提交构建产物、签名文件或本机路径，`.gitignore` 已覆盖主要产物。

## 分支与提交

- 从 `main` 切出 `feat/…`、`fix/…`、`docs/…`、`chore/…` 分支。
- 提交信息建议使用 Conventional Commits 前缀：`feat`、`fix`、`docs`、`test`、`ci`、`chore`。
- 一次提交尽量只做一件事，避免混入无关的格式化或重命名。
- Pull request 请说明：改动动机、改动点、验证方式；界面变化请附截图或录屏。

## 报告问题

提交 issue 时请附：

- 平台与版本（Windows / Android / Web，及 FrameOne 版本号）
- 复现步骤与预期结果、实际结果
- 相关日志或截图（注意隐去本地路径等个人信息）

## 许可

向本仓库提交贡献即表示同意以 [MIT 许可](LICENSE) 发布。
