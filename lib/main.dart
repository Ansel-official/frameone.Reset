import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frameone/models/lut_file.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/services/lut_engine.dart';
import 'package:frameone/screens/capture_screen.dart';
import 'package:frameone/screens/editor_screen.dart';
import 'package:frameone/screens/library_screen.dart';
import 'package:frameone/screens/luts_screen.dart';
import 'package:frameone/screens/plugins_screen.dart';
import 'package:frameone/screens/settings_screen.dart';
import 'package:frameone/state/app_state.dart';
import 'package:frameone/theme.dart';
import 'package:frameone/widgets/common.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.initialize();
  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const FrameOneApp(),
    ),
  );
}

class FrameOneApp extends StatelessWidget {
  const FrameOneApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'FrameOne 1.0',
      debugShowCheckedModeBanner: false,
      theme: FrameOneTheme.light(Color(state.settings.accent)),
      darkTheme: FrameOneTheme.dark(Color(state.settings.accent)),
      themeMode: state.settings.themeMode,
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  bool _shortcutsReady = false;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.photo_library_outlined),
      selectedIcon: Icon(Icons.photo_library),
      label: '资料库',
    ),
    NavigationDestination(
      icon: Icon(Icons.photo_camera_outlined),
      selectedIcon: Icon(Icons.photo_camera),
      label: '拍摄',
    ),
    NavigationDestination(
      icon: Icon(Icons.tune_outlined),
      selectedIcon: Icon(Icons.tune),
      label: '风格',
    ),
    NavigationDestination(
      icon: Icon(Icons.extension_outlined),
      selectedIcon: Icon(Icons.extension),
      label: '插件',
    ),
    NavigationDestination(
      icon: Icon(Icons.settings_outlined),
      selectedIcon: Icon(Icons.settings),
      label: '设置',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_shortcutsReady) {
        _shortcutsReady = true;
        FocusManager.instance.primaryFocus?.requestFocus();
      }
    });
  }

  void _openEditor(PhotoAsset photo) {
    final state = context.read<AppState>();
    state.selectPhoto(photo.id);
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const EditorScreen()));
  }

  void _openCapture() {
    setState(() => _index = 1);
  }

  KeyEventResult _handleShellKey(FocusNode node, KeyEvent event) {
    if (_index != 0 || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (FocusManager.instance.primaryFocus?.context?.widget is EditableText) {
      return KeyEventResult.ignored;
    }
    final state = context.read<AppState>();
    if (event.logicalKey == LogicalKeyboardKey.keyI) {
      state.importPhotos();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyC) {
      _openCapture();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyE &&
        state.photos.isNotEmpty) {
      _openEditor(state.photos.first);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _deletePhoto(PhotoAsset photo) async {
    final state = context.read<AppState>();
    if (!state.settings.confirmDelete) {
      await state.deletePhoto(photo.id);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除这张照片？'),
        content: Text('“${photo.name}”将从 FrameOne 资料库和本地存储中移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed == true) await state.deletePhoto(photo.id);
  }

  Future<void> _exportLut(LutFile lut) async {
    final path = await FilePicker.saveFile(
      dialogTitle: '导出 LUT',
      fileName: '${lut.name}.cube',
      bytes: Uint8List.fromList(utf8.encode(LutParser.serialize(lut))),
    );
    if (path != null && mounted) context.read<AppState>().showNotice('LUT 已导出');
  }

  Future<void> _exportPluginTemplate() async {
    const template = '''
{
  "apiVersion": 1,
  "id": "community.my-look",
  "name": "我的颗粒",
  "version": "1.0.0",
  "author": "Your Name",
  "description": "使用安全操作白名单创建的照片效果。",
  "operation": "grain",
  "parameters": {
    "amount": {"label": "强度", "default": 25, "min": 0, "max": 100, "step": 1}
  }
}
''';
    final path = await FilePicker.saveFile(
      dialogTitle: '保存插件模板',
      fileName: 'my-look.fplugin',
      bytes: Uint8List.fromList(utf8.encode(template)),
    );
    if (path != null && mounted) context.read<AppState>().showNotice('插件模板已保存');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    final pages = [
      LibraryScreen(
        onOpen: _openEditor,
        onCapture: _openCapture,
        onDelete: _deletePhoto,
      ),
      CaptureScreen(
        active: _index == 1,
        onCaptured: state.addCapturedPhoto,
        onBack: () => setState(() => _index = 0),
      ),
      LutsScreen(
        luts: state.luts,
        selectedId: state.adjustments.lutId,
        onSelect: (lut) => state.updateAdjustments(
          lut.id == state.adjustments.lutId
              ? state.adjustments.copyWith(clearLut: true)
              : state.adjustments.copyWith(lutId: lut.id),
        ),
        onImport: state.importLut,
        onDelete: state.deleteLut,
        onExport: _exportLut,
      ),
      PluginsScreen(
        plugins: state.plugins,
        onImport: state.importPlugin,
        onToggle: state.togglePlugin,
        onDelete: state.deletePlugin,
        onTemplate: _exportPluginTemplate,
      ),
      SettingsScreen(onOpenSourceLicense: _showLicense),
    ];

    final content = Stack(
      children: [
        IndexedStack(index: _index, children: pages),
        if (state.busy)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (state.notice != null)
          Positioned(
            top: desktop ? 16 : 70,
            left: desktop ? 230 : 12,
            right: 16,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Material(
                  elevation: 6,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.notice!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: '关闭',
                          onPressed: state.dismissNotice,
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    final focusedContent = Focus(
      autofocus: true,
      onKeyEvent: _handleShellKey,
      child: content,
    );

    if (!desktop) {
      return PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _index = 0);
        },
        child: Scaffold(
          body: SafeArea(bottom: false, child: focusedContent),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (value) => setState(() => _index = value),
            height: 64,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: _destinations,
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 206,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const BrandMark(),
                      const SizedBox(width: 10),
                      Text(
                        'FRAMEONE',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'PHOTO WORKSPACE  /  1.0',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                ...List.generate(_destinations.length, (index) {
                  final destination = _destinations[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    child: ListTile(
                      dense: true,
                      selected: _index == index,
                      selectedTileColor: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.1),
                      selectedColor: Theme.of(context).colorScheme.primary,
                      leading: destination.icon,
                      title: Text(
                        destination.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      onTap: () => setState(() => _index = index),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
                const Spacer(),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 14,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          '本地处理 · 无遥测',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: focusedContent),
        ],
      ),
    );
  }

  void _showLicense() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('MIT 开源许可'),
        content: const SingleChildScrollView(
          child: Text(
            'Copyright (c) 2026 FrameOne contributors\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software.\n\nThe software is provided "as is", without warranty of any kind. 完整条款见项目中的 LICENSE 文件。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}
