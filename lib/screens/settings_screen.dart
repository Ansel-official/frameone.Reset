import 'package:flutter/material.dart';
import 'package:frameone/state/app_state.dart';
import 'package:frameone/widgets/common.dart';
import 'package:provider/provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onOpenSourceLicense});
  final VoidCallback onOpenSourceLicense;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final settings = state.settings;
    final storage = state.photos.fold<int>(
      0,
      (sum, photo) => sum + photo.bytesLength,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _Section(
            title: '外观',
            children: [
              const _SettingRow(
                title: '主题',
                description: '选择适合工作环境的明暗界面。',
                control: _ThemeControl(),
              ),
              const SizedBox(height: 16),
              _SettingRow(
                title: '强调色',
                description: '用于选中状态、滑轨与关键操作。',
                control: Wrap(
                  spacing: 9,
                  children:
                      [
                        0xffd9f99d,
                        0xff9ecfff,
                        0xffffc09f,
                        0xffe0b7ff,
                        0xffffdf8f,
                      ].map((color) {
                        final selected = settings.accent == color;
                        return GestureDetector(
                          onTap: () => state.updateSettings(
                            settings.copyWith(accent: color),
                          ),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: selected
                                ? const Icon(
                                    Icons.check,
                                    size: 15,
                                    color: Colors.black,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                ),
              ),
            ],
          ),
          _Section(
            title: '编辑与资料库',
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('拍摄与预览构图线'),
                subtitle: const Text('显示三分之一参考线'),
                value: settings.showGrid,
                onChanged: (value) =>
                    state.updateSettings(settings.copyWith(showGrid: value)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('显示直方图'),
                subtitle: const Text('在编辑器画布右上角显示 RGB 与亮度分布'),
                value: settings.showHistogram,
                onChanged: (value) => state.updateSettings(
                  settings.copyWith(showHistogram: value),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('删除前确认'),
                subtitle: const Text('移除本地照片前显示确认对话框'),
                value: settings.confirmDelete,
                onChanged: (value) => state.updateSettings(
                  settings.copyWith(confirmDelete: value),
                ),
              ),
              const SizedBox(height: 12),
              Text('资料库缩略图密度', style: Theme.of(context).textTheme.bodyMedium),
              Slider(
                value: settings.librarySize,
                min: 170,
                max: 300,
                divisions: 13,
                label: settings.librarySize.round().toString(),
                onChanged: (value) =>
                    state.updateSettings(settings.copyWith(librarySize: value)),
              ),
            ],
          ),
          _Section(
            title: '导出默认值',
            children: [
              _SettingRow(
                title: 'JPEG 质量',
                description: '95% 适合分享与归档；100% 文件更大。',
                control: DropdownButton<int>(
                  value: settings.exportQuality,
                  items: const [
                    DropdownMenuItem(value: 85, child: Text('85%')),
                    DropdownMenuItem(value: 92, child: Text('92%')),
                    DropdownMenuItem(value: 95, child: Text('95%')),
                    DropdownMenuItem(value: 100, child: Text('100%')),
                  ],
                  onChanged: (value) => state.updateSettings(
                    settings.copyWith(exportQuality: value ?? 95),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _SettingRow(
                title: '默认输出尺寸',
                description: '可在每次导出时覆盖。',
                control: DropdownButton<int>(
                  value: settings.exportMaxDimension,
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('原始尺寸')),
                    DropdownMenuItem(value: 2048, child: Text('2048 px')),
                    DropdownMenuItem(value: 1920, child: Text('1920 px')),
                    DropdownMenuItem(value: 1080, child: Text('1080 px')),
                  ],
                  onChanged: (value) => state.updateSettings(
                    settings.copyWith(exportMaxDimension: value ?? 0),
                  ),
                ),
              ),
            ],
          ),
          _Section(
            title: '快捷键',
            children: const [
              _Shortcut('导入照片', 'I（资料库）'),
              _Shortcut('打开相机', 'C（资料库）'),
              _Shortcut('上一张 / 下一张', '← / →（编辑器）'),
              _Shortcut('撤销 / 重做', 'Ctrl+Z / Ctrl+Shift+Z'),
              _Shortcut('导出', 'Ctrl+S'),
              _Shortcut('重置全部调整', 'R'),
              _Shortcut('按住对比原图', 'Space'),
              _Shortcut('返回', 'Esc'),
            ],
          ),
          _Section(
            title: '关于 FrameOne',
            children: [
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: BrandMark(),
                title: Text('FrameOne 1.0.0'),
                subtitle: Text('PHOTO WORKSPACE · VERSION 1.0'),
              ),
              const SizedBox(height: 8),
              Text(
                '为拍摄与后期设计的一体化工作台。支持 Android APK 与 Windows EXE，核心图像处理、LUT 与插件均在本地运行。',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  'MIT 开源',
                  '无账号',
                  '无遥测',
                  '无 AI 生成',
                  '离线优先',
                ].map((label) => Chip(label: Text(label))).toList(),
              ),
              const SizedBox(height: 14),
              _SettingRow(
                title: '本地资料库',
                description:
                    '${state.photos.length} 张照片 · ${formatBytes(storage)}',
                control: const SizedBox(),
              ),
              OutlinedButton.icon(
                onPressed: onOpenSourceLicense,
                icon: const Icon(Icons.copyright, size: 17),
                label: const Text('查看开源许可'),
              ),
              const SizedBox(height: 12),
              Text(
                '当前格式支持：JPEG、PNG、WebP、BMP、TIFF。V1.0 不包含相机厂商 RAW 解码。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.description,
    required this.control,
  });
  final String title;
  final String description;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final information = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 3),
            Text(description, style: Theme.of(context).textTheme.bodySmall),
          ],
        );
        if (constraints.maxWidth < 540) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [information, const SizedBox(height: 12), control],
          );
        }
        return Row(
          children: [
            Expanded(child: information),
            const SizedBox(width: 16),
            control,
          ],
        );
      },
    );
  }
}

class _ThemeControl extends StatelessWidget {
  const _ThemeControl();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return SegmentedButton<ThemeMode>(
      segments: const [
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(Icons.light_mode_outlined, size: 16),
          label: Text('浅色'),
        ),
        ButtonSegment(
          value: ThemeMode.system,
          icon: Icon(Icons.brightness_auto_outlined, size: 16),
          label: Text('系统'),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(Icons.dark_mode_outlined, size: 16),
          label: Text('深色'),
        ),
      ],
      selected: {state.settings.themeMode},
      showSelectedIcon: false,
      onSelectionChanged: (value) =>
          state.updateSettings(state.settings.copyWith(themeMode: value.first)),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.action, this.keys);
  final String action;
  final String keys;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(action, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Text(
            keys,
            style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
          ),
        ],
      ),
    );
  }
}
