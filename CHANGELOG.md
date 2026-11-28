# 更新日志

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [1.0.0] - 2026-11-28

首个公开版本：Windows、Android、Web 三端共用的本地照片工作台。

### 新增

- **资料库**：导入 JPEG、PNG、WebP、BMP、TIFF 照片（单文件 ≤ 80 MB、单张 ≤ 8000 万像素），生成 640 px 缩略图；文件名搜索、收藏、5 星标记、按时间/名称/评级排序；桌面右键与移动端长按管理菜单；移除前确认。
- **拍摄**：基于 `camera` 的预览与拍照，Windows 由 `camera_windows` 提供实现；设备切换、3/10 秒定时、九宫格构图线、闪光、曝光补偿、变焦与点击对焦；无可用相机时仍可导入照片编辑。
- **编辑**：非破坏性调整，覆盖光线、颜色、细节、效果、裁剪、三轴机位；滑杆实时预览，撤销/重做最多 80 步，调整参数随照片自动保存。
- **LUT**：4 个内置 LUT；导入标准 `.cube`（1D/3D，尺寸 2–65，支持 `DOMAIN_MIN`/`DOMAIN_MAX` 与三线性插值，单文件 ≤ 8 MB）；将当前调色烘焙为 17³ LUT 导出。
- **预设**：7 个内置风格（干净、柔肤、日光、暖片、青影、银盐、夜行），支持保存与删除自定义预设。
- **插件**：FrameOne Plugin API 1.0——声明式清单加 `grain`、`vignette`、`border`、`monochrome` 像素操作白名单；内置 4 个插件；第三方插件可安装、启停、卸载，不执行任意代码。
- **设置**：浅色/跟随系统/深色主题、5 种强调色、构图线、直方图、删除确认、缩略图密度、导出默认值与快捷键说明。
- **隐私**：照片、LUT、预设与设置只保存在本机；Android 清单移除 INTERNET、录音与外部存储权限。

### 工程

- 构建脚本 `scripts/build_windows`、`scripts/build_android`、`scripts/check`，各提供 PowerShell 与 Bash 版本。
- 图标生成脚本 `scripts/generate_icons.mjs`，从同一份绘制逻辑生成 Android、Windows、Web 图标。
- 使用 `flutter_lints` 做静态分析，`test/` 下覆盖调整参数序列化、图像管线、LUT/透视、编辑器与资料库控件。
