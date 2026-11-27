import 'dart:async';

import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:frameone/models/adjustments.dart';
import 'package:frameone/models/look_preset.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/models/plugin_manifest.dart';
import 'package:frameone/services/image_engine.dart';
import 'package:frameone/services/storage_service.dart';
import 'package:frameone/state/app_state.dart';
import 'package:frameone/widgets/common.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';

enum EditorTool {
  light,
  color,
  detail,
  geometry,
  camera,
  effects,
  looks,
  lut,
  plugins,
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  Uint8List? _originalBytes;
  Uint8List? _previewBytes;
  HistogramData? _histogram;
  EditorTool _tool = EditorTool.light;
  bool _loading = true;
  bool _rendering = false;
  bool _compare = false;
  String? _error;
  Adjustments? _lastAdjustments;
  String? _lastLutId;
  int _renderGeneration = 0;
  int _loadGeneration = 0;
  bool _renderRunning = false;
  bool _renderPending = false;
  Timer? _renderTimer;
  final _transformationController = TransformationController();
  final _panelController = ScrollController();
  double _stageZoom = 1;

  static const _tools = {
    EditorTool.light: ('光线', Icons.exposure),
    EditorTool.color: ('颜色', Icons.palette_outlined),
    EditorTool.detail: ('细节', Icons.grain),
    EditorTool.geometry: ('裁剪', Icons.crop),
    EditorTool.camera: ('机位', Icons.threesixty_outlined),
    EditorTool.effects: ('效果', Icons.blur_on),
    EditorTool.looks: ('预设', Icons.style_outlined),
    EditorTool.lut: ('LUT', Icons.color_lens_outlined),
    EditorTool.plugins: ('插件', Icons.extension_outlined),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPhoto());
  }

  @override
  void dispose() {
    _loadGeneration++;
    _renderGeneration++;
    _renderTimer?.cancel();
    _transformationController.dispose();
    _panelController.dispose();
    super.dispose();
  }

  Future<void> _loadPhoto() async {
    final generation = ++_loadGeneration;
    final state = context.read<AppState>();
    final photo = state.currentPhoto;
    if (photo == null) return;
    try {
      final bytes = await StorageService.instance.readBytes(photo);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _originalBytes = bytes;
        _previewBytes = bytes;
        _loading = false;
        _error = null;
      });
      _scheduleRender(immediate: true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '无法读取照片：$error';
        });
      }
    }
  }

  void _scheduleRender({bool immediate = false}) {
    _renderTimer?.cancel();
    if (immediate) {
      _render();
      return;
    }
    _renderTimer = Timer(const Duration(milliseconds: 120), _render);
  }

  Future<void> _render() async {
    final bytes = _originalBytes;
    if (bytes == null || !mounted) return;
    if (_renderRunning) {
      _renderPending = true;
      return;
    }
    _renderRunning = true;
    final state = context.read<AppState>();
    final generation = ++_renderGeneration;
    final lutId = state.adjustments.lutId;
    final lut = state.luts.where((item) => item.id == lutId).firstOrNull;
    setState(() => _rendering = true);
    try {
      final maxDimension = MediaQuery.sizeOf(context).width >= 860
          ? 1600
          : 1200;
      final result = await ImageEngine.render(
        RenderRequest(
          bytes: bytes,
          adjustments: state.processingAdjustments,
          lut: lut,
          maxDimension: maxDimension,
        ),
      );
      if (!mounted || generation != _renderGeneration) return;
      final decoded = img.decodePng(result.bytes);
      setState(() {
        _previewBytes = result.bytes;
        _histogram = decoded == null ? null : ImageEngine.histogram(decoded);
        _error = null;
      });
    } catch (error) {
      if (mounted && generation == _renderGeneration) {
        setState(() => _error = '预览失败：$error');
      }
    } finally {
      if (mounted && generation == _renderGeneration) {
        setState(() => _rendering = false);
      }
      _renderRunning = false;
      if (_renderPending) {
        _renderPending = false;
        if (mounted) _render();
      }
    }
  }

  void _selectTool(EditorTool tool) {
    setState(() => _tool = tool);
    if (_panelController.hasClients) _panelController.jumpTo(0);
  }

  void _update(Adjustments value) =>
      context.read<AppState>().updateAdjustments(value, record: false);

  void _updateRecorded(Adjustments value) =>
      context.read<AppState>().updateAdjustments(value);

  void _resetCategory() {
    final state = context.read<AppState>();
    final value = state.adjustments;
    final reset = switch (_tool) {
      EditorTool.light => value.copyWith(
        exposure: 0,
        contrast: 0,
        highlights: 0,
        shadows: 0,
        whites: 0,
        blacks: 0,
      ),
      EditorTool.color => value.copyWith(
        temperature: 0,
        tint: 0,
        saturation: 0,
        vibrance: 0,
      ),
      EditorTool.detail => value.copyWith(
        clarity: 0,
        sharpness: 0,
        grain: 0,
        fade: 0,
      ),
      EditorTool.geometry => value.copyWith(
        rotation: 0,
        cropRatio: CropRatio.original,
      ),
      EditorTool.camera => value.copyWith(yaw: 0, pitch: 0, roll: 0, zoom: 1),
      EditorTool.effects => value.copyWith(vignette: 0),
      EditorTool.lut => value.copyWith(clearLut: true, lutStrength: 100),
      EditorTool.looks || EditorTool.plugins => const Adjustments(),
    };
    state.updateAdjustments(reset);
  }

  Future<void> _saveLook() async {
    final controller = TextEditingController(
      text:
          '我的风格 ${context.read<AppState>().looks.length - builtInLooks.length + 1}',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('保存自定义预设'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(labelText: '预设名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && mounted) {
      await context.read<AppState>().saveLook(name);
    }
  }

  Future<void> _saveLut() async {
    final controller = TextEditingController(text: 'FrameOne Look');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导出为可复用 LUT'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '将当前基础调色与已选 LUT 烘焙为 17 × 17 × 17 的 .cube 文件。裁剪、机位、颗粒等几何/空间效果不会写入 LUT。',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'LUT 名称'),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('生成 LUT'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && mounted) {
      await context.read<AppState>().exportAdjustmentsAsLut(name);
    }
  }

  Future<void> _export() async {
    final state = context.read<AppState>();
    var quality = state.settings.exportQuality;
    var maxDimension = state.settings.exportMaxDimension;
    var extension = 'jpg';
    final result = await showDialog<(int, int, String)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('导出照片'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('格式', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'jpg', label: Text('JPEG')),
                    ButtonSegment(value: 'png', label: Text('PNG')),
                  ],
                  selected: {extension},
                  onSelectionChanged: (value) =>
                      setState(() => extension = value.first),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Text('JPEG 质量', style: TextStyle(fontSize: 12)),
                    const Spacer(),
                    Text('$quality%'),
                  ],
                ),
                Slider(
                  value: quality.toDouble(),
                  min: 60,
                  max: 100,
                  divisions: 8,
                  onChanged: (value) => setState(() => quality = value.round()),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: maxDimension,
                  decoration: const InputDecoration(labelText: '输出尺寸'),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('原始尺寸')),
                    DropdownMenuItem(value: 2048, child: Text('长边 2048 px')),
                    DropdownMenuItem(value: 1920, child: Text('长边 1920 px')),
                    DropdownMenuItem(value: 1080, child: Text('长边 1080 px')),
                  ],
                  onChanged: (value) =>
                      setState(() => maxDimension = value ?? 0),
                ),
                const SizedBox(height: 12),
                Text(
                  '修改会烘焙到新文件，原始照片保持不变。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, (quality, maxDimension, extension)),
              child: const Text('选择位置并导出'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    await state.updateSettings(
      state.settings.copyWith(
        exportQuality: result.$1,
        exportMaxDimension: result.$2,
      ),
    );
    final photo = state.currentPhoto;
    if (photo != null && result.$2 == 0) {
      final pixelBudget = defaultTargetPlatform == TargetPlatform.android
          ? 24000000
          : 80000000;
      if (photo.width * photo.height > pixelBudget) {
        state.showNotice('原图超过安全像素预算，请选择较小的输出尺寸以避免内存不足。');
        return;
      }
    }
    await state.exportCurrentPhoto(extension: result.$3);
  }

  Future<void> _delete() async {
    final state = context.read<AppState>();
    final photo = state.currentPhoto;
    if (photo == null) return;
    if (!state.settings.confirmDelete) {
      await state.deletePhoto(photo.id);
      if (mounted && state.currentPhoto != null) _loadPhoto();
      if (mounted && state.currentPhoto == null) Navigator.pop(context);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除当前照片？'),
        content: const Text('此操作会删除 FrameOne 资料库中的本地副本，且无法撤销。'),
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
    if (confirmed == true) {
      await state.deletePhoto(photo.id);
      if (mounted && state.currentPhoto != null) _loadPhoto();
      if (mounted && state.currentPhoto == null) Navigator.pop(context);
    }
  }

  void _navigatePhoto(int direction) {
    final state = context.read<AppState>();
    final index = state.photos.indexWhere(
      (photo) => photo.id == state.currentPhoto?.id,
    );
    final next = index + direction;
    if (next < 0 || next >= state.photos.length) return;
    state.selectPhoto(state.photos[next].id);
    _loadGeneration++;
    _renderGeneration++;
    _transformationController.value = Matrix4.identity();
    setState(() {
      _originalBytes = null;
      _previewBytes = null;
      _histogram = null;
      _loading = true;
      _compare = false;
      _lastAdjustments = null;
    });
    _loadPhoto();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final state = context.read<AppState>();
    final control =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final key = event.logicalKey;
    if (event is KeyDownEvent && control && key == LogicalKeyboardKey.keyZ) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        state.redo();
      } else {
        state.undo();
      }
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && control && key == LogicalKeyboardKey.keyS) {
      _export();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        !control &&
        key == LogicalKeyboardKey.arrowLeft) {
      _navigatePhoto(-1);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        !control &&
        key == LogicalKeyboardKey.arrowRight) {
      _navigatePhoto(1);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && !control && key == LogicalKeyboardKey.keyR) {
      state.resetAdjustments();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space) {
      setState(() => _compare = event is KeyDownEvent);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && key == LogicalKeyboardKey.escape) {
      Navigator.pop(context);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final photo = state.currentPhoto;
    if (photo == null) {
      return const Scaffold(
        body: EmptyState(title: '没有正在编辑的照片', message: '请从资料库选择一张照片。'),
      );
    }
    if (_lastAdjustments != state.adjustments ||
        _lastLutId != state.adjustments.lutId) {
      _lastAdjustments = state.adjustments;
      _lastLutId = state.adjustments.lutId;
      _scheduleRender();
    }
    final desktop = MediaQuery.sizeOf(context).width >= 860;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context);
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: const Color(0xff0d0f10),
          body: SafeArea(
            child: Column(
              children: [
                _buildTopBar(context, state, photo, desktop),
                const Divider(height: 1, color: Color(0xff292d30)),
                Expanded(
                  child: desktop
                      ? Row(
                          children: [
                            _buildToolRail(context),
                            Expanded(child: _buildStage(context, photo)),
                            Container(
                              width: 312,
                              color: const Color(0xff15181a),
                              child: _buildPanel(context, state),
                            ),
                          ],
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final panelHeight = (constraints.maxHeight - 112)
                                .clamp(110.0, 280.0);
                            return Column(
                              children: [
                                Expanded(child: _buildStage(context, photo)),
                                Container(
                                  color: const Color(0xff15181a),
                                  height: panelHeight,
                                  child: _buildPanel(context, state),
                                ),
                                _buildMobileTools(context),
                              ],
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppState state,
    PhotoAsset photo,
    bool desktop,
  ) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            IconButton(
              tooltip: '返回资料库',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, size: 19),
            ),
            if (desktop) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 220,
                child: Text(
                  photo.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (_rendering)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: Color(0xffd9f99d),
                  ),
                )
              else
                const Icon(Icons.check, size: 14, color: Color(0xffd9f99d)),
              const SizedBox(width: 4),
              const Text(
                '已自动保存',
                style: TextStyle(fontSize: 10, color: Colors.white38),
              ),
            ] else ...[
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  photo.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
            const Spacer(),
            if (desktop) ...[
              IconButton(
                tooltip: '上一张 (←)',
                onPressed: () => _navigatePhoto(-1),
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
              IconButton(
                tooltip: '下一张 (→)',
                onPressed: () => _navigatePhoto(1),
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
              const SizedBox(width: 6),
            ],
            IconButton(
              tooltip: photo.favorite ? '取消收藏' : '收藏',
              onPressed: () => state.toggleFavorite(photo.id),
              icon: Icon(
                photo.favorite ? Icons.star_rounded : Icons.star_border,
                size: 18,
                color: photo.favorite
                    ? const Color(0xffd9f99d)
                    : Colors.white70,
              ),
            ),
            if (desktop)
              IconButton(
                tooltip: '移除照片',
                onPressed: _delete,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: Colors.white70,
                ),
              ),
            IconButton(
              tooltip: '切换对比原图',
              onPressed: () => setState(() => _compare = !_compare),
              icon: Icon(
                Icons.compare_arrows,
                size: 18,
                color: _compare ? const Color(0xffd9f99d) : Colors.white70,
              ),
            ),
            if (desktop) ...[
              IconButton(
                tooltip: '撤销 (Ctrl+Z)',
                onPressed: state.canUndo ? state.undo : null,
                icon: const Icon(Icons.undo, size: 18),
              ),
              IconButton(
                tooltip: '重做 (Ctrl+Shift+Z)',
                onPressed: state.canRedo ? state.redo : null,
                icon: const Icon(Icons.redo, size: 18),
              ),
              const SizedBox(width: 6),
            ],
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ElevatedButton.icon(
                onPressed: state.busy ? null : _export,
                icon: const Icon(Icons.ios_share, size: 16),
                label: const Text('导出'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolRail(BuildContext context) {
    return Container(
      width: 70,
      color: const Color(0xff111315),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 6),
        children: EditorTool.values.map((tool) {
          final selected = _tool == tool;
          return InkWell(
            onTap: () => _selectTool(tool),
            child: Container(
              height: 62,
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xffd9f99d).withValues(alpha: 0.09)
                    : Colors.transparent,
                border: Border(
                  left: BorderSide(
                    color: selected
                        ? const Color(0xffd9f99d)
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _tools[tool]!.$2,
                    size: 19,
                    color: selected ? const Color(0xffd9f99d) : Colors.white54,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _tools[tool]!.$1,
                    style: TextStyle(
                      fontSize: 10,
                      color: selected
                          ? const Color(0xffd9f99d)
                          : Colors.white54,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMobileTools(BuildContext context) {
    return SizedBox(
      height: 60,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: EditorTool.values.map((tool) {
            final selected = _tool == tool;
            return InkWell(
              onTap: () => _selectTool(tool),
              child: Container(
                width: 62,
                margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xffd9f99d).withValues(alpha: 0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _tools[tool]!.$2,
                      size: 18,
                      color: selected
                          ? const Color(0xffd9f99d)
                          : Colors.white54,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _tools[tool]!.$1,
                      style: TextStyle(
                        fontSize: 9,
                        color: selected
                            ? const Color(0xffd9f99d)
                            : Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildStage(BuildContext context, PhotoAsset photo) {
    final bytes = _compare ? _originalBytes : _previewBytes;
    return Container(
      color: const Color(0xff0b0d0e),
      child: Stack(
        children: [
          Positioned.fill(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xffd9f99d),
                    ),
                  )
                : bytes == null
                ? Center(
                    child: Text(
                      _error ?? '无法生成预览',
                      style: const TextStyle(color: Colors.white54),
                    ),
                  )
                : Listener(
                    onPointerDown: (_) {},
                    child: GestureDetector(
                      onDoubleTap: () {
                        _transformationController.value = Matrix4.identity();
                        setState(() => _stageZoom = 1);
                      },
                      child: InteractiveViewer(
                        transformationController: _transformationController,
                        minScale: 1,
                        maxScale: 5,
                        onInteractionUpdate: (details) {
                          final scale = _transformationController.value
                              .getMaxScaleOnAxis();
                          if ((scale - _stageZoom).abs() > 0.02) {
                            setState(() => _stageZoom = scale);
                          }
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Image.memory(bytes, fit: BoxFit.contain),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          if (stateShowGrid(context))
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _StageGridPainter()),
              ),
            ),
          Positioned(
            left: 14,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              color: Colors.black54,
              child: Text(
                _compare
                    ? '原图'
                    : '${photo.resolution}  ·  ${(_stageZoom * 100).round()}%',
                style: const TextStyle(color: Colors.white70, fontSize: 10),
              ),
            ),
          ),
          if (context.watch<AppState>().settings.showHistogram &&
              _histogram != null)
            Positioned(
              right: 14,
              top: 12,
              child: SizedBox(
                width: 190,
                child: HistogramChart(data: _histogram, height: 58),
              ),
            ),
          Positioned(
            right: 14,
            bottom: 12,
            child: Row(
              children: [
                _stageButton(Icons.zoom_out_map, '适合画布', () {
                  _transformationController.value = Matrix4.identity();
                  setState(() => _stageZoom = 1);
                }),
                if (MediaQuery.sizeOf(context).width < 860)
                  _stageButton(Icons.undo, '撤销', context.read<AppState>().undo),
              ],
            ),
          ),
          if (_error != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 48,
              child: Container(
                color: const Color(0xff4a2020),
                padding: const EdgeInsets.all(10),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Color(0xffffb4b4),
                    fontSize: 11,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool stateShowGrid(BuildContext context) =>
      context.watch<AppState>().settings.showGrid;

  Widget _stageButton(IconData icon, String label, VoidCallback onTap) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 32,
          margin: const EdgeInsets.only(left: 5),
          color: Colors.black54,
          child: Icon(icon, size: 16, color: Colors.white70),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context, AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 43,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  _tools[_tool]!.$1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (_tool != EditorTool.looks)
                  TextButton(
                    onPressed: _resetCategory,
                    child: const Text(
                      '重置',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: Color(0xff292d30)),
        Expanded(
          child: SingleChildScrollView(
            controller: _panelController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: switch (_tool) {
              EditorTool.light => _lightPanel(state),
              EditorTool.color => _colorPanel(state),
              EditorTool.detail => _detailPanel(state),
              EditorTool.geometry => _geometryPanel(state),
              EditorTool.camera => _cameraPanel(state),
              EditorTool.effects => _effectsPanel(state),
              EditorTool.looks => _looksPanel(state),
              EditorTool.lut => _lutPanel(state),
              EditorTool.plugins => _pluginsPanel(state),
            },
          ),
        ),
      ],
    );
  }

  Widget _lightPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      children: [
        _slider(
          '曝光',
          value.exposure,
          -3,
          3,
          20,
          (v) => _update(value.copyWith(exposure: v)),
          (v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)} EV',
        ),
        _slider(
          '对比度',
          value.contrast,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(contrast: v)),
        ),
        _slider(
          '高光',
          value.highlights,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(highlights: v)),
        ),
        _slider(
          '阴影',
          value.shadows,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(shadows: v)),
        ),
        _slider(
          '白色',
          value.whites,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(whites: v)),
        ),
        _slider(
          '黑色',
          value.blacks,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(blacks: v)),
        ),
        _panelNote('曝光以 EV 为单位；高光与阴影使用亮度蒙版，避免整张照片一起变灰。'),
      ],
    );
  }

  Widget _colorPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      children: [
        _slider(
          '色温',
          value.temperature,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(temperature: v)),
          (v) => v < 0 ? '冷 ${v.round()}' : '暖 +${v.round()}',
        ),
        _slider(
          '色调',
          value.tint,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(tint: v)),
          (v) => v < 0 ? '绿 ${v.round()}' : '品红 +${v.round()}',
        ),
        _slider(
          '饱和度',
          value.saturation,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(saturation: v)),
        ),
        _slider(
          '自然饱和度',
          value.vibrance,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(vibrance: v)),
        ),
        _panelNote('自然饱和度优先影响低饱和颜色，适合保护已经鲜艳的主体。'),
      ],
    );
  }

  Widget _detailPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      children: [
        _slider(
          '清晰度',
          value.clarity,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(clarity: v)),
        ),
        _slider(
          '锐化',
          value.sharpness,
          0,
          100,
          100,
          (v) => _update(value.copyWith(sharpness: v)),
        ),
        _slider(
          '颗粒',
          value.grain,
          0,
          100,
          100,
          (v) => _update(value.copyWith(grain: v)),
        ),
        _slider(
          '褪色',
          value.fade,
          0,
          100,
          100,
          (v) => _update(value.copyWith(fade: v)),
        ),
        _panelNote('预览会限制分辨率以保持流畅；导出时在原始尺寸重新计算效果。'),
      ],
    );
  }

  Widget _geometryPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _PanelLabel('旋转'),
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => _updateRecorded(
                value.copyWith(rotation: (value.rotation + 3) % 4),
              ),
              icon: const Icon(Icons.rotate_left, size: 16),
              label: const Text('左转 90°'),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => _updateRecorded(
                value.copyWith(rotation: (value.rotation + 1) % 4),
              ),
              icon: const Icon(Icons.rotate_right, size: 16),
              label: const Text('右转 90°'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _PanelLabel('裁剪比例'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: CropRatio.values.map((ratio) {
            return ChoiceChip(
              label: Text(ratio.label),
              selected: value.cropRatio.label == ratio.label,
              onSelected: (_) =>
                  _updateRecorded(value.copyWith(cropRatio: ratio)),
              showCheckmark: false,
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        _panelNote('V1.0 提供无损居中裁剪；自由比例选择“原始”，再使用机位与变焦控制构图。'),
      ],
    );
  }

  Widget _cameraPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 92,
          color: const Color(0xff0c0f11),
          child: Center(
            child: _AxisDiagram(
              yaw: value.yaw,
              pitch: value.pitch,
              roll: value.roll,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _slider(
          '水平 / Yaw',
          value.yaw,
          -30,
          30,
          60,
          (v) => _update(value.copyWith(yaw: v)),
          (v) => '${v.toStringAsFixed(1)}°',
        ),
        _slider(
          '俯仰 / Pitch',
          value.pitch,
          -30,
          30,
          60,
          (v) => _update(value.copyWith(pitch: v)),
          (v) => '${v.toStringAsFixed(1)}°',
        ),
        _slider(
          '横滚 / Roll',
          value.roll,
          -30,
          30,
          60,
          (v) => _update(value.copyWith(roll: v)),
          (v) => '${v.toStringAsFixed(1)}°',
        ),
        _slider(
          '机位变焦',
          value.zoom,
          0.8,
          1.8,
          50,
          (v) => _update(value.copyWith(zoom: v)),
          (v) => '${v.toStringAsFixed(2)}×',
        ),
        _panelNote('Dreikantercamra 三轴机位通过单应变换实时重投影，可用于纠正透视与调整画面视线，不移动照片文件。'),
      ],
    );
  }

  Widget _effectsPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      children: [
        _slider(
          '镜头暗角',
          value.vignette,
          -100,
          100,
          100,
          (v) => _update(value.copyWith(vignette: v)),
        ),
        _panelNote('更多可组合效果位于“插件”。所有效果均在本地逐像素计算。'),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _saveLook,
          icon: const Icon(Icons.bookmark_add_outlined, size: 16),
          label: const Text('将当前效果保存为预设'),
        ),
      ],
    );
  }

  Widget _looksPanel(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '基础风格',
                style: TextStyle(fontSize: 12, color: Colors.white54),
              ),
            ),
            TextButton.icon(
              onPressed: _saveLook,
              icon: const Icon(Icons.add, size: 15),
              label: const Text('保存当前'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...state.looks.map(
          (look) => Container(
            margin: const EdgeInsets.only(bottom: 5),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xff2b3033)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: ListTile(
              dense: true,
              title: Text(look.name, style: const TextStyle(fontSize: 12)),
              subtitle: Text(
                look.category,
                style: const TextStyle(fontSize: 9, color: Colors.white38),
              ),
              trailing: look.custom
                  ? IconButton(
                      tooltip: '删除预设',
                      icon: const Icon(
                        Icons.close,
                        size: 14,
                        color: Colors.white38,
                      ),
                      onPressed: () => state.deleteLook(look.id),
                    )
                  : const Icon(
                      Icons.chevron_right,
                      size: 15,
                      color: Colors.white38,
                    ),
              onTap: () => state.applyLook(look),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _panelNote('预设保存完整参数，包括机位与插件；应用预设可继续微调，也可随时撤销。'),
      ],
    );
  }

  Widget _lutPanel(AppState state) {
    final value = state.adjustments;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${state.luts.length} 个 LUT',
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ),
            TextButton.icon(
              onPressed: state.importLut,
              icon: const Icon(Icons.add, size: 15),
              label: const Text('导入'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String?>(
          initialValue: value.lutId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: '当前 LUT'),
          items: [
            const DropdownMenuItem(value: null, child: Text('不使用 LUT')),
            ...state.luts.map(
              (lut) => DropdownMenuItem(
                value: lut.id,
                child: Text(
                  '${lut.name}  ·  ${lut.is3d ? '3D' : '1D'} ${lut.size}³',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: (id) =>
              _updateRecorded(value.copyWith(lutId: id, clearLut: id == null)),
        ),
        const SizedBox(height: 16),
        _slider(
          'LUT 强度',
          value.lutStrength,
          0,
          100,
          100,
          (v) => _update(value.copyWith(lutStrength: v)),
          (v) => '${v.round()}%',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _saveLut,
          icon: const Icon(Icons.download_outlined, size: 16),
          label: const Text('当前调色生成 LUT'),
        ),
        const SizedBox(height: 16),
        _panelNote(
          '支持标准 .cube 1D/3D、2–65 尺寸、DOMAIN 与三线性插值。Log 素材需先使用对应的输入色彩空间转换 LUT。',
        ),
      ],
    );
  }

  Widget _pluginsPanel(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${state.plugins.where((plugin) => plugin.enabled).length} 个已启用',
          style: const TextStyle(fontSize: 11, color: Colors.white54),
        ),
        const SizedBox(height: 10),
        ...state.plugins.map((plugin) {
          final active = valueHasPlugin(state.adjustments, plugin);
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xff2b3033)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.extension_outlined,
                    size: 18,
                    color: active ? const Color(0xffd9f99d) : Colors.white38,
                  ),
                  title: Text(
                    plugin.name,
                    style: const TextStyle(fontSize: 12),
                  ),
                  subtitle: Text(
                    'v${plugin.version} · ${plugin.description}',
                    style: const TextStyle(fontSize: 9, color: Colors.white38),
                  ),
                  trailing: Switch(
                    value: active && plugin.enabled,
                    onChanged: (enabled) => state.togglePluginParameter(
                      plugin,
                      plugin.parameters.isNotEmpty
                          ? plugin.parameters.keys.first
                          : '',
                      enabled,
                    ),
                  ),
                ),
                if (active && plugin.enabled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Column(
                      children: [
                        ...plugin.parameters.entries.map(
                          (entry) => _slider(
                            entry.value.label,
                            state.adjustments.pluginSettings[plugin
                                    .operation]?[entry.key] ??
                                entry.value.defaultValue,
                            entry.value.min,
                            entry.value.max,
                            ((entry.value.max - entry.value.min) /
                                    entry.value.step)
                                .round()
                                .clamp(1, 200),
                            (v) =>
                                state.setPluginParameter(plugin, entry.key, v),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        _panelNote('V1.0 第三方插件使用声明式安全清单，只调用白名单像素操作，不执行任意 Dart 或本机代码。'),
      ],
    );
  }

  bool valueHasPlugin(Adjustments adjustments, PluginManifest plugin) =>
      adjustments.pluginSettings.containsKey(plugin.operation);

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    int? divisions,
    ValueChanged<double> onChanged, [
    String Function(double)? format,
  ]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
              Text(
                format?.call(value) ?? value.round().toString(),
                style: const TextStyle(fontSize: 10, color: Colors.white38),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xffd9f99d),
              thumbColor: const Color(0xffd9f99d),
              inactiveTrackColor: const Color(0xff343a3e),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChangeStart: (_) =>
                  context.read<AppState>().beginAdjustmentEdit(),
              onChanged: onChanged,
              onChangeEnd: (_) => context.read<AppState>().endAdjustmentEdit(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelNote(String text) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(10),
    color: const Color(0xff202528),
    child: Text(
      text,
      style: const TextStyle(fontSize: 10, height: 1.5, color: Colors.white38),
    ),
  );
}

class _PanelLabel extends StatelessWidget {
  const _PanelLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontSize: 11, color: Colors.white70));
}

class _StageGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 0.5;
    for (var index = 1; index < 3; index++) {
      canvas.drawLine(
        Offset(size.width * index / 3, 0),
        Offset(size.width * index / 3, size.height),
        paint,
      );
      canvas.drawLine(
        Offset(0, size.height * index / 3),
        Offset(size.width, size.height * index / 3),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StageGridPainter oldDelegate) => false;
}

class _AxisDiagram extends StatelessWidget {
  const _AxisDiagram({
    required this.yaw,
    required this.pitch,
    required this.roll,
  });
  final double yaw;
  final double pitch;
  final double roll;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      height: 82,
      child: Transform.rotate(
        angle: roll * 3.1415926535 / 180,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(0, 1, yaw / 180)
            ..setEntry(1, 0, pitch / 180),
          child: CustomPaint(painter: _AxisPainter()),
        ),
      ),
    );
  }
}

class _AxisPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final body = Rect.fromCenter(center: center, width: 32, height: 23);
    canvas.drawRect(
      body,
      Paint()..color = const Color(0xffd9f99d).withValues(alpha: 0.14),
    );
    canvas.drawRect(
      body,
      Paint()
        ..color = const Color(0xffd9f99d)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      center + const Offset(9, -5),
      5,
      Paint()..color = const Color(0xffd9f99d),
    );
    final axis = Paint()..strokeWidth = 1;
    axis.color = const Color(0xffff8f8f);
    canvas.drawLine(
      center - const Offset(30, 0),
      center + const Offset(30, 0),
      axis,
    );
    axis.color = const Color(0xff8fd6a0);
    canvas.drawLine(
      center - const Offset(0, 30),
      center + const Offset(0, 30),
      axis,
    );
    axis.color = const Color(0xff8fbfff);
    canvas.drawLine(center, center + const Offset(-16, 16), axis);
  }

  @override
  bool shouldRepaint(_AxisPainter oldDelegate) => false;
}
