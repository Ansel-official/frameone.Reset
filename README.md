<div align="center">

<img src="assets/branding/icon.png" width="96" alt="FrameOne 图标">

# FrameOne 1.0

**本地、极简、专业的拍摄与照片后期工作台**

[![CI](https://github.com/Ansel-official/frameone.Reset/actions/workflows/ci.yml/badge.svg)](https://github.com/Ansel-official/frameone.Reset/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter&logoColor=white)
![Platforms](https://img.shields.io/badge/platforms-Windows%20%7C%20Android%20%7C%20Web-lightgrey)

</div>

FrameOne 把 **拍摄 → 资料库 → 编辑 → 输出** 串成一条链路，全部在本机完成：没有账号、没有云端上传、没有遥测，也没有生成式模型。界面以中性底色、细分隔线与系统字体为主，提供亮/暗两套主题。

Windows、Android、Web 三端共用 `lib/` 下的同一套代码，当前版本 **1.0.0**。

## 状态

- 版本：1.0.0（`pubspec.yaml` 中为 `1.0.0+1`）
- 平台：Windows（`windows/`）、Android（`android/`）、Web（`web/`）
- 质量门槛：`flutter analyze` + `flutter test`，CI 配置见 [`.github/workflows/ci.yml`](.github/workflows/ci.yml)
- 隐私：照片、LUT、预设与设置只保存在本机；Android 清单移除了 INTERNET、网络状态、录音与外部存储权限
- 已知限制见文末

## 功能

### 资料库

- 导入 JPEG、PNG、WebP、BMP、TIFF（单文件 ≤ 80 MB、单张 ≤ 8000 万像素），自动生成 640 px 缩略图。
- 文件名搜索、收藏、5 星标记，以及按导入时间、名称、评级排序。
- 桌面右键 / 移动端长按打开管理菜单：编辑、收藏、5 星、导出、移除；删除前可确认。
- 照片元数据与调整参数持久化；照片、缩略图与 LUT 写入应用文档目录的 `FrameOne/` 下。

### 拍摄

- 基于 `camera` 的预览与拍照，Windows 由 `camera_windows` 提供实现，Web 由 `camera_web` 提供实现。
- 设备切换、3 / 10 秒定时、九宫格构图线、闪光、曝光补偿、变焦、点击对焦。
- 拍照结果直接写入资料库；相机缺失或能力不支持时给出提示（点击对焦在不支持的平台上自动忽略），仍可导入照片编辑。

### 编辑

非破坏性调整，参数随照片自动保存，撤销 / 重做最多 80 步：

| 分组 | 参数 |
| --- | --- |
| 光线 | 曝光、对比度、高光、阴影、白色、黑色 |
| 颜色 | 色温、色调、饱和度、自然饱和度 |
| 细节 | 清晰度、锐化、颗粒、褪色 |
| 效果 | 镜头暗角、LUT 强度 |
| 裁剪 | 90° 旋转、比例（原始 / 1:1 / 4:5 / 3:2 / 16:9 / 9:16） |
| 机位 | 偏航 / 俯仰 / 翻滚（±30°）、变焦（0.8–1.8×） |

- 预览按长边降采样渲染（桌面 1600 px、移动 1200 px）以保证流畅；导出时按原图或所选尺寸重新计算。
- 导出支持 JPEG（质量 60–100）与 PNG，长边可选原始 / 2048 / 1920 / 1080 px；超出安全像素预算时会提示改用较小尺寸。

### LUT 与预设

- 4 个内置 LUT（中性、暖阳、冷调、黑白）。
- 导入标准 `.cube`：支持 1D / 3D、尺寸 2–65、`DOMAIN_MIN` / `DOMAIN_MAX`、三线性插值，单文件 ≤ 8 MB。
- 可将当前基础调色（含已选 LUT）烘焙为 17³ `.cube` 导出；裁剪、机位、颗粒、暗角等几何 / 空间效果不会写入 LUT。
- 7 个内置风格预设（干净、柔肤、日光、暖片、青影、银盐、夜行），并支持保存 / 删除自定义预设。

### 插件

- FrameOne Plugin API 1.0：声明式 `.fplugin` / JSON 清单，只允许 `grain`、`vignette`、`border`、`monochrome` 四种白名单像素操作，不执行任意 Dart 或本机代码。
- 内置 4 个插件「胶片颗粒 / 光学暗角 / 纯色边框 / 黑白转换」；第三方插件可安装、启停、卸载，最多 16 个，清单 ≤ 256 KB、参数 ≤ 16 个。

### 设置

- 主题：浅色 / 跟随系统 / 深色；5 种强调色。
- 构图线、直方图显示、删除前确认、资料库缩略图密度（170–300）。
- 导出默认值：JPEG 质量 85 / 92 / 95 / 100，长边原始 / 2048 / 1920 / 1080 px。
- 设置页内附完整快捷键说明。

### 快捷键

| 操作 | 快捷键 |
| --- | --- |
| 导入照片（资料库） | `I` |
| 打开相机（资料库） | `C` |
| 编辑第一张照片（资料库） | `E` |
| 上一张 / 下一张（编辑器） | `←` / `→` |
| 撤销 / 重做 | `Ctrl+Z` / `Ctrl+Shift+Z` |
| 导出（编辑器） | `Ctrl+S` |
| 重置全部调整 | `R` |
| 按住对比原图 | `Space` |
| 返回 | `Esc` |

## 技术栈

- Flutter 3.47 / Dart 3.13，Material 3；状态管理使用 `provider` 的 `ChangeNotifier`。
- `camera` + `camera_windows` / `camera_web` 负责拍摄；`image` 负责解码、像素管线与编码导出。
- `file_picker` 负责导入 / 导出文件；`path_provider` 与 `shared_preferences` 负责本地文件与设置；`uuid` 生成照片 ID。
- `flutter_lints` 做静态分析，`flutter test` 运行单元与控件测试。

## 快速开始

### 前置依赖

| 用途 | 需要 |
| --- | --- |
| 通用开发 | Flutter 3.47.0 stable（Dart 3.13.0） |
| Windows 构建 | Visual Studio 2022，勾选「使用 C++ 的桌面开发」 |
| Android 构建 | Android SDK + JDK；发布签名另需 `android/key.properties`（不要提交） |
| Web | Chrome / Edge 等现代浏览器，无需额外工具链 |
| 图标脚本（可选） | Node.js 18+ |

### 运行

```bash
git clone https://github.com/Ansel-official/frameone.Reset.git
cd frameone.Reset
flutter pub get
flutter run -d windows    # 或 -d chrome，或已连接的 Android 设备
```

### 检查与构建

```powershell
# Windows：依赖 + 静态分析 + 测试
powershell -ExecutionPolicy Bypass -File scripts\check.ps1

# 构建产物
powershell -ExecutionPolicy Bypass -File scripts\build_windows.ps1   # dist/windows/
powershell -ExecutionPolicy Bypass -File scripts\build_android.ps1   # dist/android/，默认 debug APK
```

```bash
# Linux / macOS / Windows Git Bash
bash scripts/check.sh
bash scripts/build_android.sh            # 加 --release 需 android/key.properties
```

`build_windows` 的 `.sh` 版本用于在 Windows 的 Git Bash 中执行；Windows 桌面构建无法在 Linux / macOS 上交叉编译。Android 发布构建可通过 `-Release`（PowerShell）或 `--release`（Bash）开启，并可用 `-SplitPerAbi` / `--split-per-abi` 拆分 ABI。

图标由同一份绘制逻辑生成，修改后可重新运行：

```bash
node scripts/generate_icons.mjs
```

## 目录结构

```
lib/
  main.dart                 应用入口、五个主面板的壳、编辑器路由与快捷键
  theme.dart                亮 / 暗主题与控件样式
  models/                   Adjustments、PhotoAsset、LookPreset、LutFile、PluginManifest、AppSettings
  plugins/                  Plugin API、像素操作白名单与内置插件
  screens/                  library / capture / editor / luts / plugins / settings
  services/                 image_engine（解码与像素管线）、lut_engine、storage_service
  state/app_state.dart      全局状态（ChangeNotifier）
  widgets/                  BrandMark、EmptyState、HistogramChart、PhotoTile 等通用控件
test/                       调整参数、图像管线、LUT / 透视、编辑器与资料库控件测试
assets/branding/            应用图标源文件
scripts/                    build_windows / build_android / check（.ps1 与 .sh）、generate_icons.mjs
android/ windows/ web/      三端 runner 与平台配置
.github/workflows/ci.yml    CI：flutter analyze + flutter test
analysis_options.yaml       flutter_lints 配置
CHANGELOG.md / CONTRIBUTING.md / LICENSE
```

## 测试与 CI

```bash
flutter test
```

`test/` 覆盖调整参数序列化、图像引擎（曝光、裁剪、旋转、三轴透视、LUT 烘焙）、LUT 解析与采样，以及编辑器 / 资料库控件的基本交互。

CI 在 push 或 pull request 到 `main` 时运行与本地一致的静态分析和测试（Flutter 3.47.0，Ubuntu）。

## 已知限制

- 不解析 EXIF（拍摄时间、相机参数），资料库中的时间取导入时刻。
- V1.0 不包含相机厂商 RAW 解码。
- 裁剪为固定比例居中裁剪，没有自由裁剪框。
- LUT 只做颜色映射；几何、锐化、暗角、颗粒需通过编辑器参数或插件应用。
- 插件只能使用白名单像素操作，不支持任意脚本或本机代码。
- Web 版照片仅保存在内存中，刷新后需重新导入；设置、预设与插件清单仍写入浏览器本地存储。

## 常见问题

**相机打不开怎么办？**  
确认系统已授予相机权限；Windows 需要 `camera_windows` 支持的相机设备。没有可用相机时仍可导入照片进行编辑与导出。

**为什么导出比预览慢？**  
预览按长边 1600 / 1200 px 渲染，导出会在原图或所选尺寸上重新逐像素计算。原图超过安全像素预算（桌面 8000 万、Android 2400 万像素）时会提示选择较小尺寸。

**照片保存在哪里？**  
应用文档目录下的 `FrameOne/photos`、`FrameOne/thumbnails` 与 `FrameOne/luts`；照片元数据、设置、预设与插件清单存放在 SharedPreferences。移除照片会同时删除应用目录内的副本。

**LUT 导入失败？**  
请确认文件为 `.cube`，包含 `LUT_1D_SIZE` 或 `LUT_3D_SIZE`（2–65），数据行数与尺寸匹配，单文件不超过 8 MB。

**插件会执行第三方代码吗？**  
不会。V1.0 只解析声明式清单并调用内置白名单操作，插件不能运行 Dart、脚本或本机程序。

**支持 macOS / Linux 吗？**  
仓库目前只维护 Windows、Android、Web 三端，不包含 macOS / Linux runner。

## 贡献

欢迎提交 issue 与 pull request。开始之前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)，并在提交前运行 `scripts/check.ps1` 或 `scripts/check.sh`。

## 许可

MIT，见 [LICENSE](LICENSE)。
