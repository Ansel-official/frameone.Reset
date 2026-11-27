import 'dart:math' as math;

import 'package:frameone/models/lut_file.dart';

class LutParseException implements Exception {
  const LutParseException(this.message);
  final String message;

  @override
  String toString() => message;
}

class LutSampler {
  const LutSampler(this.lut);
  final LutFile lut;

  List<double> sample(num red, num green, num blue) {
    final values = [red.toDouble(), green.toDouble(), blue.toDouble()];
    for (var channel = 0; channel < 3; channel++) {
      final min = lut.domainMin[channel];
      final max = lut.domainMax[channel];
      if (max <= min) {
        throw const LutParseException('LUT 的 DOMAIN_MAX 必须大于 DOMAIN_MIN。');
      }
      values[channel] = values[channel].clamp(min, max);
    }
    if (!lut.is3d) return _sample1d(values);
    return _sample3d(values);
  }

  List<double> _sample1d(List<double> values) {
    final last = lut.size - 1;
    final output = <double>[];
    for (var channel = 0; channel < 3; channel++) {
      final min = lut.domainMin[channel];
      final max = lut.domainMax[channel];
      final position = (values[channel] - min) / (max - min) * last;
      final lower = position.floor().clamp(0, last);
      final upper = position.ceil().clamp(0, last);
      final mix = position - lower;
      final a = lut.data[(lower * 3) + channel];
      final b = lut.data[(upper * 3) + channel];
      output.add(a + (b - a) * mix);
    }
    return output;
  }

  List<double> _sample3d(List<double> values) {
    final last = lut.size - 1;
    final coordinates = List.generate(3, (channel) {
      final min = lut.domainMin[channel];
      final max = lut.domainMax[channel];
      return ((values[channel] - min) / (max - min) * last).clamp(
        0,
        last.toDouble(),
      );
    });
    final lower = coordinates.map((value) => value.floor()).toList();
    final upper = coordinates.map((value) => value.ceil()).toList();
    final mix = List.generate(
      3,
      (channel) => coordinates[channel] - lower[channel],
    );
    final output = [0.0, 0.0, 0.0];

    for (var rz = 0; rz < 2; rz++) {
      for (var ry = 0; ry < 2; ry++) {
        for (var rx = 0; rx < 2; rx++) {
          final x = rx == 0 ? lower[0] : upper[0];
          final y = ry == 0 ? lower[1] : upper[1];
          final z = rz == 0 ? lower[2] : upper[2];
          final index = (x + lut.size * (y + lut.size * z)) * 3;
          final weight =
              (rx == 0 ? 1 - mix[0] : mix[0]) *
              (ry == 0 ? 1 - mix[1] : mix[1]) *
              (rz == 0 ? 1 - mix[2] : mix[2]);
          for (var channel = 0; channel < 3; channel++) {
            output[channel] += lut.data[index + channel] * weight;
          }
        }
      }
    }
    return output;
  }
}

class LutParser {
  static LutFile parse(
    String source, {
    String? name,
    String? id,
    String? path,
  }) {
    if (source.length > 8 * 1024 * 1024) {
      throw const LutParseException('LUT 文件超过 8 MB，请先精简文件。');
    }
    var size = 0;
    var is3d = true;
    String? title;
    var domainMin = [0.0, 0.0, 0.0];
    var domainMax = [1.0, 1.0, 1.0];
    final data = <double>[];

    for (final rawLine in source.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split(RegExp(r'\s+'));
      final keyword = parts.first.toUpperCase();
      if (keyword == 'TITLE') {
        title = line.substring(5).trim();
        if (title.startsWith('"') && title.endsWith('"') && title.length >= 2) {
          title = title.substring(1, title.length - 1);
        }
        continue;
      }
      if (keyword == 'LUT_3D_SIZE' || keyword == 'LUT_1D_SIZE') {
        is3d = keyword == 'LUT_3D_SIZE';
        if (parts.length < 2) {
          throw LutParseException('$keyword 缺少尺寸参数。');
        }
        final parsed = int.tryParse(parts[1]);
        if (parsed == null || parsed < 2 || parsed > 65) {
          throw const LutParseException('LUT 尺寸必须在 2–65 之间。');
        }
        size = parsed;
        continue;
      }
      if (keyword == 'DOMAIN_MIN' || keyword == 'DOMAIN_MAX') {
        if (parts.length < 4) {
          throw const LutParseException('DOMAIN 需要三个通道值。');
        }
        final parsed = parts.sublist(1, 4).map(double.tryParse).toList();
        if (parsed.any((value) => value == null || !value.isFinite)) {
          throw const LutParseException('DOMAIN 包含无效数值。');
        }
        if (keyword == 'DOMAIN_MIN') {
          domainMin = parsed.cast<double>();
        } else {
          domainMax = parsed.cast<double>();
        }
        continue;
      }
      if (keyword.startsWith('LUT_') || keyword.startsWith('DOMAIN_')) {
        throw LutParseException('不支持的 LUT 指令：$keyword');
      }
      if (parts.length < 3) {
        throw const LutParseException('LUT 数据每行需要 RGB 三个值。');
      }
      final values = parts.sublist(0, 3).map(double.tryParse).toList();
      if (values.any((value) => value == null || !value.isFinite)) {
        throw LutParseException('LUT 数据包含无效数值：$line');
      }
      data.addAll(values.cast<double>());
    }

    if (size == 0) {
      throw const LutParseException('缺少 LUT_1D_SIZE 或 LUT_3D_SIZE。');
    }
    final expected = is3d ? size * size * size * 3 : size * 3;
    if (data.length != expected) {
      throw LutParseException('LUT 数据不完整：预期 $expected 个值，实际 ${data.length} 个。');
    }
    for (var channel = 0; channel < 3; channel++) {
      if (domainMax[channel] <= domainMin[channel]) {
        throw const LutParseException('LUT 的 DOMAIN_MAX 必须大于 DOMAIN_MIN。');
      }
    }
    return LutFile(
      id: id ?? 'lut-${DateTime.now().microsecondsSinceEpoch}',
      name: title ?? name ?? 'Imported LUT',
      size: size,
      data: data,
      domainMin: domainMin,
      domainMax: domainMax,
      is3d: is3d,
      path: path,
    );
  }

  static String serialize(LutFile lut, {String? title}) {
    final safeTitle = (title ?? lut.name)
        .replaceAll('"', "'")
        .replaceAll(RegExp(r'[\r\n]'), ' ');
    final buffer = StringBuffer()
      ..writeln('TITLE "$safeTitle"')
      ..writeln(
        lut.is3d ? 'LUT_3D_SIZE ${lut.size}' : 'LUT_1D_SIZE ${lut.size}',
      )
      ..writeln('DOMAIN_MIN ${lut.domainMin.join(' ')}')
      ..writeln('DOMAIN_MAX ${lut.domainMax.join(' ')}');
    for (var index = 0; index < lut.length; index++) {
      buffer.writeln(lut.data.sublist(index * 3, index * 3 + 3).join(' '));
    }
    return buffer.toString();
  }
}

List<LutFile> createBuiltInLuts() {
  LutFile create(
    String id,
    String name,
    List<double> Function(double, double, double) fn,
  ) {
    const size = 9;
    final data = <double>[];
    for (var z = 0; z < size; z++) {
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          data.addAll(fn(x / (size - 1), y / (size - 1), z / (size - 1)));
        }
      }
    }
    return LutFile(
      id: id,
      name: name,
      size: size,
      data: data,
      domainMin: const [0, 0, 0],
      domainMax: const [1, 1, 1],
      builtIn: true,
    );
  }

  return [
    create('lut-neutral', '中性', (r, g, b) => [r, g, b]),
    create(
      'lut-warm',
      '暖阳',
      (r, g, b) => [
        (r * 1.05 + 0.015).clamp(0, 1),
        (g * 1.01 + 0.005).clamp(0, 1),
        (b * 0.94).clamp(0, 1),
      ],
    ),
    create(
      'lut-cool',
      '冷调',
      (r, g, b) => [
        (r * 0.95).clamp(0, 1),
        (g * 1.01).clamp(0, 1),
        (b * 1.06 + 0.008).clamp(0, 1),
      ],
    ),
    create('lut-mono', '黑白', (r, g, b) {
      final luma = r * 0.2126 + g * 0.7152 + b * 0.0722;
      return [luma, luma, luma];
    }),
  ];
}

double clamp01(double value) => value.clamp(0.0, 1.0);

double mix(double a, double b, double amount) => a + (b - a) * amount;

int channel(double value) => (clamp01(value) * 255).round();

class PerspectiveTransform {
  PerspectiveTransform({
    required this.width,
    required this.height,
    this.yaw = 0,
    this.pitch = 0,
    this.roll = 0,
    this.zoom = 1,
  }) : inverse = _createInverse(width, height, yaw, pitch, roll, zoom);

  final int width;
  final int height;
  final double yaw;
  final double pitch;
  final double roll;
  final double zoom;
  final List<double> inverse;

  static List<double> _createInverse(
    int width,
    int height,
    double yaw,
    double pitch,
    double roll,
    double zoom,
  ) {
    final yawRadians = yaw * math.pi / 180;
    final pitchRadians = pitch * math.pi / 180;
    final rollRadians = roll * math.pi / 180;
    final cy = math.cos(yawRadians);
    final sy = math.sin(yawRadians);
    final cx = math.cos(pitchRadians);
    final sx = math.sin(pitchRadians);
    final cz = math.cos(rollRadians);
    final sz = math.sin(rollRadians);

    final rx = [1.0, 0.0, 0.0, 0.0, cx, -sx, 0.0, sx, cx];
    final ry = [cy, 0.0, sy, 0.0, 1.0, 0.0, -sy, 0.0, cy];
    final rz = [cz, -sz, 0.0, sz, cz, 0.0, 0.0, 0.0, 1.0];
    final rotation = _multiply(rz, _multiply(ry, rx));
    final projection = List<double>.from(rotation)
      ..[2] = 0
      ..[5] = 0;
    for (var index = 0; index < 6; index++) {
      projection[index] /= zoom;
    }
    return _invert(projection);
  }

  static List<double> _multiply(List<double> a, List<double> b) =>
      List.generate(9, (index) {
        final row = index ~/ 3;
        final column = index % 3;
        return a[row * 3] * b[column] +
            a[row * 3 + 1] * b[3 + column] +
            a[row * 3 + 2] * b[6 + column];
      });

  static List<double> _invert(List<double> matrix) {
    final augmented = List.generate(
      3,
      (row) => [
        ...matrix.sublist(row * 3, row * 3 + 3),
        row == 0 ? 1.0 : 0.0,
        row == 1 ? 1.0 : 0.0,
        row == 2 ? 1.0 : 0.0,
      ],
    );
    for (var column = 0; column < 3; column++) {
      var pivot = column;
      for (var row = column + 1; row < 3; row++) {
        if (augmented[row][column].abs() > augmented[pivot][column].abs()) {
          pivot = row;
        }
      }
      if (augmented[pivot][column].abs() < 1e-10) {
        return [1, 0, 0, 0, 1, 0, 0, 0, 1];
      }
      if (pivot != column) {
        final temp = augmented[column];
        augmented[column] = augmented[pivot];
        augmented[pivot] = temp;
      }
      final divisor = augmented[column][column];
      for (var index = 0; index < 6; index++) {
        augmented[column][index] /= divisor;
      }
      for (var row = 0; row < 3; row++) {
        if (row == column) continue;
        final factor = augmented[row][column];
        for (var index = 0; index < 6; index++) {
          augmented[row][index] -= factor * augmented[column][index];
        }
      }
    }
    return [
      for (var row = 0; row < 3; row++)
        for (var column = 0; column < 3; column++) augmented[row][column + 3],
    ];
  }

  (double, double) map(int x, int y) {
    final nx = x / width * 2 - 1;
    final ny = y / height * 2 - 1;
    final denominator = inverse[6] * nx + inverse[7] * ny + inverse[8];
    if (denominator.abs() < 1e-10) return (-1000, -1000);
    final u = (inverse[0] * nx + inverse[1] * ny + inverse[2]) / denominator;
    final v = (inverse[3] * nx + inverse[4] * ny + inverse[5]) / denominator;
    return ((u * 0.5 + 0.5) * width, (v * 0.5 + 0.5) * height);
  }
}
