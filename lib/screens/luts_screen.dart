import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import 'package:frameone/models/adjustments.dart';
import 'package:frameone/models/lut_file.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/services/image_engine.dart';
import 'package:frameone/services/lut_engine.dart';
import 'package:frameone/services/storage_service.dart';
import 'package:frameone/state/app_state.dart';
import 'package:provider/provider.dart';

class LutsScreen extends StatelessWidget {
  const LutsScreen({
    super.key,
    required this.luts,
    required this.selectedId,
    required this.onSelect,
    required this.onImport,
    required this.onDelete,
    required this.onExport,
  });
  final List<LutFile> luts;
  final String? selectedId;
  final ValueChanged<LutFile> onSelect;
  final VoidCallback onImport;
  final ValueChanged<String> onDelete;
  final ValueChanged<LutFile> onExport;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final selected = luts.where((lut) => lut.id == selectedId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('色彩风格'),
        actions: [
          TextButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.add, size: 17),
            label: const Text('导入 LUT'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (state.currentPhoto != null)
            _LutPreview(
              photo: state.currentPhoto!,
              luts: luts,
              selectedId: selectedId,
            ),
          const Divider(),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: luts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 5),
              itemBuilder: (context, index) {
                final lut = luts[index];
                final active = lut.id == selectedId;
                return Container(
                  decoration: BoxDecoration(
                    color: active
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.08)
                        : null,
                    border: Border.all(
                      color: active
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).dividerColor,
                    ),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: ListTile(
                    leading: SizedBox(
                      width: 100,
                      child: ClipRect(child: LutSwatch(lut: lut)),
                    ),
                    title: Text(
                      lut.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${lut.is3d ? '3D' : '1D'} · ${lut.size}${lut.is3d ? '³' : ''} · ${lut.builtIn ? '内置' : '已导入'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!lut.builtIn)
                          IconButton(
                            tooltip: '导出 .cube',
                            onPressed: () => onExport(lut),
                            icon: const Icon(Icons.ios_share, size: 17),
                          ),
                        if (!lut.builtIn)
                          IconButton(
                            tooltip: '删除 LUT',
                            onPressed: () => onDelete(lut.id),
                            icon: const Icon(Icons.delete_outline, size: 17),
                          ),
                        IconButton(
                          tooltip: active ? '取消选择' : '应用 LUT',
                          onPressed: () => onSelect(lut),
                          icon: Icon(
                            active
                                ? Icons.check_circle
                                : Icons.add_circle_outline,
                            size: 19,
                            color: active
                                ? Theme.of(context).colorScheme.primary
                                : null,
                          ),
                        ),
                      ],
                    ),
                    onTap: () => onSelect(lut),
                  ),
                );
              },
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 15,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'LUT 只做颜色映射。几何、锐化、暗角和颗粒需通过编辑器参数或插件应用。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (selected != null)
                  Text(
                    '当前：${selected.name}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LutSwatch extends StatelessWidget {
  const LutSwatch({super.key, required this.lut});
  final LutFile lut;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: CustomPaint(painter: _LutSwatchPainter(lut)),
    );
  }
}

class _LutSwatchPainter extends CustomPainter {
  _LutSwatchPainter(this.lut);
  final LutFile lut;

  @override
  void paint(Canvas canvas, Size size) {
    if (lut.data.isEmpty) return;
    final sampler = LutSampler(lut);
    const samples = 24;
    for (var index = 0; index < samples; index++) {
      final position = index / (samples - 1);
      final values = sampler.sample(position, position, position);
      canvas.drawRect(
        Rect.fromLTRB(
          index / samples * size.width,
          0,
          (index + 1) / samples * size.width,
          size.height,
        ),
        Paint()
          ..color = Color.fromARGB(
            255,
            channel(values[0]),
            channel(values[1]),
            channel(values[2]),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_LutSwatchPainter oldDelegate) => oldDelegate.lut != lut;
}

class _LutPreview extends StatefulWidget {
  const _LutPreview({
    required this.photo,
    required this.luts,
    required this.selectedId,
  });
  final PhotoAsset photo;
  final List<LutFile> luts;
  final String? selectedId;

  @override
  State<_LutPreview> createState() => _LutPreviewState();
}

class _LutPreviewState extends State<_LutPreview> {
  Uint8List? _bytes;
  Object? _error;

  @override
  void didUpdateWidget(covariant _LutPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId ||
        oldWidget.luts != widget.luts ||
        oldWidget.photo.id != widget.photo.id) {
      _render();
    }
  }

  @override
  void initState() {
    super.initState();
    _render();
  }

  Future<void> _render() async {
    try {
      final source = await StorageService.instance.readBytes(widget.photo);
      final lut = widget.luts
          .where((item) => item.id == widget.selectedId)
          .firstOrNull;
      final settings = Adjustments(lutId: lut?.id, lutStrength: 100);
      final result = await ImageEngine.render(
        RenderRequest(
          bytes: source,
          adjustments: settings,
          lut: lut,
          maxDimension: 900,
        ),
      );
      if (mounted) {
        setState(() {
          _bytes = result.bytes;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 170,
      color: const Color(0xff0d0f10),
      child: Row(
        children: [
          Expanded(
            child: _bytes == null
                ? Center(
                    child: _error == null
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white38,
                          ),
                  )
                : Image.memory(_bytes!, fit: BoxFit.contain),
          ),
          Container(
            width: 210,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前照片预览',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.photo.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '切换下方 LUT 实时查看色彩差异',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.38),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
