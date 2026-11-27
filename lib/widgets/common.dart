import 'package:flutter/material.dart';
import 'package:frameone/services/image_engine.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MarkPainter(color ?? Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.065
      ..strokeCap = StrokeCap.square;
    final rect = Rect.fromLTWH(
      width * 0.12,
      height * 0.24,
      width * 0.76,
      height * 0.57,
    );
    canvas.drawRect(rect, paint);
    canvas.drawCircle(rect.center, width * 0.17, paint);
    final path = Path()
      ..moveTo(width * 0.31, height * 0.24)
      ..lineTo(width * 0.39, height * 0.14)
      ..lineTo(width * 0.61, height * 0.14)
      ..lineTo(width * 0.69, height * 0.24);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.color != color;
}

class HistogramChart extends StatelessWidget {
  const HistogramChart({super.key, required this.data, this.height = 72});
  final HistogramData? data;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _HistogramPainter(data, Theme.of(context).colorScheme.outline),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _HistogramPainter extends CustomPainter {
  _HistogramPainter(this.data, this.gridColor);
  final HistogramData? data;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xff0c0e10),
    );
    final grid = Paint()
      ..color = gridColor.withValues(alpha: 0.3)
      ..strokeWidth = 0.5;
    for (var index = 1; index < 4; index++) {
      final x = size.width * index / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    final histogram = data;
    if (histogram == null) return;
    _draw(canvas, size, histogram.red, const Color(0x66ff6b6b));
    _draw(canvas, size, histogram.green, const Color(0x667ad98c));
    _draw(canvas, size, histogram.blue, const Color(0x667aa7ff));
    _draw(canvas, size, histogram.luma, const Color(0x88f1f2ec));
  }

  void _draw(Canvas canvas, Size size, List<int> values, Color color) {
    if (values.isEmpty) return;
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    if (maxValue == 0) return;
    final path = Path()..moveTo(0, size.height);
    for (var index = 0; index < values.length; index++) {
      path.lineTo(
        index / (values.length - 1) * size.width,
        size.height - values[index] / maxValue * size.height * 0.92,
      );
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HistogramPainter oldDelegate) => oldDelegate.data != data;
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actions = const [],
  });
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.photo_library_outlined, size: 38, weight: 1),
              const SizedBox(height: 22),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 24),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}
