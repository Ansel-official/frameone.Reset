import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:frameone/state/app_state.dart';
import 'package:provider/provider.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    super.key,
    required this.onCaptured,
    this.active = true,
    this.onBack,
  });
  final Future<void> Function(Uint8List bytes, String name) onCaptured;
  final bool active;
  final VoidCallback? onBack;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _cameraIndex = 0;
  bool _initializing = false;
  bool _capturing = false;
  String? _error;
  bool _grid = false;
  FlashMode _flash = FlashMode.off;
  double _exposure = 0;
  double _zoom = 1;
  double _maxZoom = 1;
  int _timerSeconds = 0;
  int _countdown = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadCameras();
  }

  @override
  void didUpdateWidget(covariant CaptureScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      if (widget.active) _initializeCamera();
      if (!widget.active) _disposeCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _disposeCamera();
    } else if (state == AppLifecycleState.resumed && widget.active) {
      _initializeCamera();
    }
  }

  Future<void> _loadCameras() async {
    setState(() => _initializing = true);
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      setState(() {
        _cameras = cameras;
        _error = cameras.isEmpty ? '没有检测到可用相机。你仍可导入照片进行编辑。' : null;
      });
      if (cameras.isNotEmpty && widget.active) {
        setState(() => _initializing = false);
        await _initializeCamera();
      }
    } catch (error) {
      if (mounted) setState(() => _error = '相机不可用：$error');
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _initializeCamera() async {
    if (!widget.active || _cameras.isEmpty || _initializing) return;
    await _disposeCamera();
    if (!mounted) return;
    setState(() => _initializing = true);
    try {
      final controller = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      _controller = controller;
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.setFlashMode(_flash);
      await controller.setExposureOffset(_exposure);
      final maxZoom = await controller.getMaxZoomLevel();
      final minZoom = await controller.getMinZoomLevel();
      await controller.setZoomLevel(_zoom.clamp(minZoom, maxZoom));
      if (!mounted) return;
      setState(() {
        _maxZoom = maxZoom;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '无法启动相机：$error\n请检查系统相机权限。');
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _disposeCamera() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    _zoom = 1;
    await _initializeCamera();
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    if (_countdown > 0) return;
    if (_timerSeconds > 0) {
      setState(() => _countdown = _timerSeconds);
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return timer.cancel();
        setState(() => _countdown--);
        if (_countdown <= 0) {
          timer.cancel();
          _takePicture(controller);
        }
      });
      return;
    }
    await _takePicture(controller);
  }

  Future<void> _takePicture(CameraController controller) async {
    if (_capturing || !mounted) return;
    setState(() => _capturing = true);
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      await widget.onCaptured(bytes, file.name);
    } catch (error) {
      if (mounted) setState(() => _error = '拍摄失败：$error');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _focus(
    TapDownDetails details,
    BoxConstraints constraints,
  ) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.setFocusPoint(
        Offset(
          details.localPosition.dx / constraints.maxWidth,
          details.localPosition.dy / constraints.maxHeight,
        ),
      );
      await controller.setExposurePoint(
        Offset(
          details.localPosition.dx / constraints.maxWidth,
          details.localPosition.dy / constraints.maxHeight,
        ),
      );
    } on CameraException {
      // Windows CameraX 暂不支持点击对焦。
    }
  }

  Future<void> _setZoom(double value) async {
    setState(() => _zoom = value);
    try {
      await _controller?.setZoomLevel(value);
    } on CameraException {
      // Keep the requested value for the next camera initialization.
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _disposeCamera();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final controller = _controller;
    final initialized = controller?.value.isInitialized ?? false;
    final cameraName = _cameras.isEmpty ? '无相机' : _cameras[_cameraIndex].name;
    final busy = state.busy || _capturing;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          '拍摄',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
        ),
        actions: [
          IconButton(
            tooltip: '三分构图线',
            onPressed: () => setState(() => _grid = !_grid),
            icon: Icon(
              Icons.grid_3x3_outlined,
              color: _grid
                  ? Theme.of(context).colorScheme.primary
                  : Colors.white,
            ),
          ),
          IconButton(
            tooltip: '切换相机',
            onPressed: _cameras.length > 1 ? _switchCamera : null,
            icon: const Icon(Icons.cameraswitch_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    onTapDown: (details) => _focus(details, constraints),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (initialized)
                          FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width:
                                  controller!.value.previewSize?.height ??
                                  constraints.maxWidth,
                              height:
                                  controller.value.previewSize?.width ??
                                  constraints.maxHeight,
                              child: CameraPreview(controller),
                            ),
                          )
                        else
                          Container(
                            color: const Color(0xff141719),
                            alignment: Alignment.center,
                            child: _initializing
                                ? const CircularProgressIndicator(
                                    strokeWidth: 2,
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.photo_camera_outlined,
                                        size: 42,
                                        color: Colors.white38,
                                      ),
                                      const SizedBox(height: 16),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 32,
                                        ),
                                        child: Text(
                                          _error ?? '相机未启动',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      if (_error != null) ...[
                                        const SizedBox(height: 18),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            side: const BorderSide(
                                              color: Colors.white24,
                                            ),
                                          ),
                                          onPressed: _initializeCamera,
                                          child: const Text('重试'),
                                        ),
                                      ],
                                    ],
                                  ),
                          ),
                        if (_grid)
                          IgnorePointer(
                            child: CustomPaint(
                              painter: const _GridPainter(),
                              size: Size(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              ),
                            ),
                          ),
                        if (_countdown > 0)
                          Container(
                            color: Colors.black38,
                            alignment: Alignment.center,
                            child: Text(
                              '$_countdown',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 76,
                                fontWeight: FontWeight.w300,
                              ),
                            ),
                          ),
                        if (initialized)
                          Positioned(
                            left: 16,
                            top: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              color: Colors.black54,
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.circle,
                                    size: 6,
                                    color: Color(0xffd9f99d),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$cameraName  ·  ${_exposure >= 0 ? '+' : ''}${_exposure.toStringAsFixed(1)} EV',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Container(
              color: const Color(0xff0d0f10),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildTool(
                        icon: Icons.bolt_outlined,
                        label: _flash == FlashMode.off ? '闪光关闭' : '闪光开启',
                        onTap: () async {
                          final next = _flash == FlashMode.off
                              ? FlashMode.auto
                              : FlashMode.off;
                          try {
                            await controller?.setFlashMode(next);
                            if (mounted) setState(() => _flash = next);
                          } on CameraException {
                            if (mounted) {
                              setState(() => _error = '此相机不支持闪光灯控制。');
                            }
                          }
                        },
                      ),
                      _buildTool(
                        icon: Icons.timer_outlined,
                        label: _timerSeconds == 0 ? '定时关闭' : '$_timerSeconds 秒',
                        onTap: () => setState(
                          () => _timerSeconds = _timerSeconds == 0
                              ? 3
                              : (_timerSeconds == 3 ? 10 : 0),
                        ),
                      ),
                      _buildTool(
                        icon: Icons.exposure,
                        label:
                            '${_exposure >= 0 ? '+' : ''}${_exposure.toStringAsFixed(1)} EV',
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          backgroundColor: const Color(0xff171a1c),
                          builder: (context) => _CameraControlSheet(
                            exposure: _exposure,
                            zoom: _zoom,
                            maxZoom: _maxZoom,
                            onExposure: (value) async {
                              setState(() => _exposure = value);
                              try {
                                await controller?.setExposureOffset(value);
                              } on CameraException {
                                if (mounted) {
                                  setState(() => _error = '此相机不支持曝光补偿。');
                                }
                              }
                            },
                            onZoom: _setZoom,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      const SizedBox(width: 64),
                      GestureDetector(
                        onTap: _capture,
                        child: Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          padding: const EdgeInsets.all(5),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: busy ? Colors.white38 : Colors.white,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 64,
                        child: IconButton(
                          tooltip: '返回资料库',
                          onPressed: widget.onBack,
                          icon: const Icon(
                            Icons.photo_library_outlined,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'JPEG · 点击画面对焦 · 原图保存',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTool({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 88,
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 21),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white38
      ..strokeWidth = 0.6;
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
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}

class _CameraControlSheet extends StatelessWidget {
  const _CameraControlSheet({
    required this.exposure,
    required this.zoom,
    required this.maxZoom,
    required this.onExposure,
    required this.onZoom,
  });
  final double exposure;
  final double zoom;
  final double maxZoom;
  final ValueChanged<double> onExposure;
  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '相机控制',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              '曝光补偿',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            Slider(
              value: exposure,
              min: -2,
              max: 2,
              divisions: 16,
              onChanged: onExposure,
            ),
            const SizedBox(height: 12),
            const Text(
              '变焦',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            Slider(
              value: zoom.clamp(1, maxZoom),
              min: 1,
              max: maxZoom,
              onChanged: onZoom,
            ),
          ],
        ),
      ),
    );
  }
}
