# FrameOne 1.0

> 本地、极简、专业的拍摄与照片后期工作台。

FrameOne 是一个用 Flutter 写的照片工作台：**拍摄 → 资料库 → 编辑 → 输出** 一条链路，全部在本机上完成。没有账号、没有云端上传、没有生成式模型；界面用系统字体与细分隔线，暗房/亮房两套主题可切换。

支持 **Windows、Android、Web** 三端（同一套 `lib/` 代码）。

---

## 功能

### 资料库
- 导入本地照片，网格浏览；支持按标识分组、选中与删除。
- 照片元信息（尺寸、拍摄时间等）与编辑状态一起持久化。

### 拍摄
- 相机预览与拍照（`camera` / `camera_windows`）。
- 设备选择、定时、网格、镜像、补光/曝光能力探测。
- 拍照后直接进资料库。

### 编辑
非破坏性调整，参数全部可撤销/重做：

| 分组 | 参数 |
| --- | --- |
| 光线 | 曝光、对比度、高光、阴影、白色、黑色 |
| 颜色 | 色温、色调、饱和度、自然饱和度 |
| 细节 | 清晰度、锐化、颗粒、褪色 |
| 效果 | 暗角、LUT（下拉选择 + 强度） |
| 几何 | 旋转、裁切比例（原始 / 1:1 / 4:5 / 3:2 / 16:9 / 9:16）、偏航 / 俯仰 / 翻滚、缩放 |

- LUT：内置与自导入，独立引擎（`lib/services/lut_engine.dart`）。
- 插件：内置「胶片颗粒 / 光学暗角 / 纯色边框 / 黑白转换」，插件参数进入渲染管线。

### 风格与插件
- 风格（LOOK）预设的浏览、套用与自定义保存。
- 插件清单（`plugin_manifest.dart`）与插件 API（`plugin_api.dart`）。

### 设置
- 主题（亮房/暗房跟随系统或手动）、强调色、界面密度等本地偏好。

---

## 技术栈

- Flutter 3.35+ / Dart 3.9+，状态管理用 `provider`
- `camera` + `camera_windows`（拍摄）、`image`（解码与像素处理）、`file_picker`（导入导出）
- `path_provider` + `shared_preferences`（本地存储）、`uuid`、`intl`
- 静态分析：`flutter analyze`；测试：`flutter test`

## 目录结构

```
lib/
  main.dart                 应用入口 + 五个主面板的壳
  models/                   Adjustments、PhotoAsset、LookPreset、LutFile、PluginManifest、AppSettings
  plugins/                  插件 API 与内置插件
  screens/                  library / capture / editor / luts / plugins / settings
  services/                 image_engine（解码与像素管线）、lut_engine、storage_service
  state/app_state.dart      全局状态（ChangeNotifier）
  theme.dart, widgets/      主题与通用控件
scripts/                    build_windows / build_android / check（.ps1 与 .sh 各一份）
test/                       单元与控件测试
```

## 构建

```powershell
# 依赖 + 静态分析 + 测试
powershell -ExecutionPolicy Bypass -File scripts\check.ps1

# Windows
powershell -ExecutionPolicy Bypass -File scripts\build_windows.ps1

# Android（需要本地 SDK/JDK，仓库不包含工具链）
powershell -ExecutionPolicy Bypass -File scripts\build_android.ps1
```

Linux/macOS 用对应的 `.sh` 脚本。`.gitignore` 已排除 `.tools/`、`build/`、`dist/`、`.dart_tool/`，构建产物不会进仓库。

## 测试

```
flutter test
```

`test/` 下覆盖调整参数序列化、图像引擎、LUT、编辑器与资料库控件。

## 许可

MIT，见 [LICENSE](LICENSE)。
