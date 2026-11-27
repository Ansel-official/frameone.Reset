import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:frameone/models/adjustments.dart';
import 'package:frameone/models/lut_file.dart';
import 'package:frameone/plugins/plugin_api.dart';
import 'package:frameone/services/lut_engine.dart';
import 'package:image/image.dart' as img;

class RenderRequest {
  const RenderRequest({
    required this.bytes,
    required this.adjustments,
    this.lut,
    this.maxDimension = 1800,
  });

  final Uint8List bytes;
  final Adjustments adjustments;
  final LutFile? lut;
  final int maxDimension;
}

class RenderResult {
  const RenderResult(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

class HistogramData {
  const HistogramData(this.red, this.green, this.blue, this.luma);
  final List<int> red;
  final List<int> green;
  final List<int> blue;
  final List<int> luma;
}

class ImageEngine {
  static Future<RenderResult> render(RenderRequest request) async {
    if (kIsWeb) return _render(request);
    return compute(_render, request);
  }

  static RenderResult _render(RenderRequest request) {
    final image = _process(request);
    return RenderResult(img.encodePng(image), image.width, image.height);
  }

  static img.Image _process(RenderRequest request) {
    final decoded = img.decodeImage(request.bytes);
    if (decoded == null) {
      throw const FormatException('无法读取图片。支持 JPEG、PNG、WebP、BMP、TIFF 等格式。');
    }
    var image = decoded;
    if (math.max(image.width, image.height) > request.maxDimension) {
      image = image.width >= image.height
          ? img.copyResize(
              image,
              width: request.maxDimension,
              interpolation: img.Interpolation.average,
            )
          : img.copyResize(
              image,
              height: request.maxDimension,
              interpolation: img.Interpolation.average,
            );
    }
    final pixelBudget = defaultTargetPlatform == TargetPlatform.android
        ? 24000000
        : 80000000;
    if (image.width * image.height > pixelBudget) {
      throw const FormatException('输出超过安全像素预算，请选择较小的导出尺寸。');
    }
    image = _geometry(image, request.adjustments);
    image = _grade(image, request.adjustments, request.lut);
    image = _details(image, request.adjustments);
    for (final entry in request.adjustments.pluginSettings.entries) {
      if (entry.key == 'grain' || entry.key == 'vignette') continue;
      image = PluginOperations.apply(image, entry.key, entry.value);
    }
    if (image.width * image.height > pixelBudget) {
      throw const FormatException('输出超过安全像素预算，请选择较小的导出尺寸。');
    }
    return image;
  }

  static Future<Uint8List> exportJpeg(
    RenderRequest request, {
    int quality = 95,
  }) async {
    if (kIsWeb) return _exportJpeg(_ExportRequest(request, quality));
    return compute(_exportJpeg, _ExportRequest(request, quality));
  }

  static Uint8List _exportJpeg(_ExportRequest request) {
    final image = _process(request.request);
    return img.encodeJpg(image, quality: request.quality);
  }

  static img.Image _geometry(img.Image source, Adjustments settings) {
    var image = source;
    if (settings.rotation != 0) {
      image = img.copyRotate(image, angle: settings.rotation * 90);
    }
    final ratio = settings.cropRatio.value;
    if (ratio != null && ratio > 0) {
      final currentRatio = image.width / image.height;
      late final int width;
      late final int height;
      if (currentRatio > ratio) {
        height = image.height;
        width = (height * ratio).round();
      } else {
        width = image.width;
        height = (width / ratio).round();
      }
      image = img.copyCrop(
        image,
        x: (image.width - width) ~/ 2,
        y: (image.height - height) ~/ 2,
        width: width,
        height: height,
      );
    }
    if (settings.yaw != 0 ||
        settings.pitch != 0 ||
        settings.roll != 0 ||
        settings.zoom != 1) {
      image = _perspective(
        image,
        yaw: settings.yaw,
        pitch: settings.pitch,
        roll: settings.roll,
        zoom: settings.zoom,
      );
    }
    return image;
  }

  static img.Image _perspective(
    img.Image source, {
    required double yaw,
    required double pitch,
    required double roll,
    required double zoom,
  }) {
    final transform = PerspectiveTransform(
      width: source.width,
      height: source.height,
      yaw: yaw,
      pitch: pitch,
      roll: roll,
      zoom: zoom,
    );
    final output = img.Image(
      width: source.width,
      height: source.height,
      numChannels: source.numChannels,
    );
    img.fill(output, color: img.ColorRgba8(0, 0, 0, 0));
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        final (sx, sy) = transform.map(x, y);
        if (sx < -1 || sy < -1 || sx > source.width || sy > source.height) {
          continue;
        }
        final (red, green, blue, alpha) = _bilinear(source, sx, sy);
        output.setPixelRgba(x, y, red, green, blue, alpha);
      }
    }
    return output;
  }

  static (int, int, int, num) _bilinear(img.Image source, double x, double y) {
    final x0 = x.floor().clamp(0, source.width - 1);
    final y0 = y.floor().clamp(0, source.height - 1);
    final x1 = (x0 + 1).clamp(0, source.width - 1);
    final y1 = (y0 + 1).clamp(0, source.height - 1);
    final tx = (x - x.floor()).clamp(0, 1).toDouble();
    final ty = (y - y.floor()).clamp(0, 1).toDouble();
    final a = source.getPixel(x0, y0);
    final b = source.getPixel(x1, y0);
    final c = source.getPixel(x0, y1);
    final d = source.getPixel(x1, y1);
    double interpolate(num a, num b, num c, num d) => mix(
      mix(a.toDouble(), b.toDouble(), tx),
      mix(c.toDouble(), d.toDouble(), tx),
      ty,
    );
    return (
      interpolate(a.r, b.r, c.r, d.r).round(),
      interpolate(a.g, b.g, c.g, d.g).round(),
      interpolate(a.b, b.b, c.b, d.b).round(),
      source.numChannels >= 4 ? interpolate(a.a, b.a, c.a, d.a) : 255,
    );
  }

  static img.Image _grade(
    img.Image source,
    Adjustments settings,
    LutFile? lut,
  ) {
    final sampler = lut == null ? null : LutSampler(lut);
    final strength = settings.lutStrength.clamp(0, 100) / 100;
    final output = img.Image.from(source);
    for (final pixel in output) {
      final graded = _gradeRgb(
        pixel.r / 255,
        pixel.g / 255,
        pixel.b / 255,
        settings,
      );
      var values = graded;
      if (sampler != null) {
        final mapped = sampler.sample(values[0], values[1], values[2]);
        values = [
          mix(values[0], mapped[0], strength),
          mix(values[1], mapped[1], strength),
          mix(values[2], mapped[2], strength),
        ];
      }
      pixel
        ..r = channel(values[0])
        ..g = channel(values[1])
        ..b = channel(values[2]);
    }
    return output;
  }

  static List<double> _gradeRgb(
    double red,
    double green,
    double blue,
    Adjustments settings,
  ) {
    var values = [red, green, blue];
    final exposure = math.pow(2, settings.exposure).toDouble();
    final temperature = settings.temperature / 100;
    final tint = settings.tint / 100;
    values = [
      values[0] * exposure * (1 + temperature * 0.22) * (1 - tint * 0.08),
      values[1] * exposure * (1 + tint * 0.16),
      values[2] * exposure * (1 - temperature * 0.22) * (1 + tint * 0.08),
    ];

    final lumaBefore =
        values[0] * 0.2126 + values[1] * 0.7152 + values[2] * 0.0722;
    final highlightMask = smoothstep(0.45, 1, lumaBefore);
    final shadowMask = 1 - smoothstep(0, 0.6, lumaBefore);
    final whiteMask = smoothstep(0.7, 1, lumaBefore);
    final blackMask = 1 - smoothstep(0, 0.35, lumaBefore);
    final tone =
        -settings.highlights / 100 * highlightMask * 0.42 +
        settings.shadows / 100 * shadowMask * 0.42 +
        settings.whites / 100 * whiteMask * 0.25 -
        settings.blacks / 100 * blackMask * 0.25;
    final contrast = 1 + settings.contrast / 100;
    final saturation = 1 + settings.saturation / 100;
    final luma = values[0] * 0.2126 + values[1] * 0.7152 + values[2] * 0.0722;
    final maxChannel = values.reduce(math.max);
    final minChannel = values.reduce(math.min);
    final vibrance =
        settings.vibrance / 100 * (1 - (maxChannel - minChannel)) * 0.5;

    values = [
      for (var index = 0; index < 3; index++)
        (values[index] - 0.5) * contrast +
            0.5 +
            tone +
            (values[index] - luma) * (saturation - 1 + vibrance),
    ];
    final fade = settings.fade / 100 * 0.6;
    values = [
      for (final value in values) mix(value, 0.12 + value * 0.76, fade),
    ];
    return values;
  }

  static img.Image _details(img.Image source, Adjustments settings) {
    var image = source;
    if (settings.clarity != 0) image = _clarity(image, settings.clarity);
    if (settings.sharpness > 0) image = _sharpen(image, settings.sharpness);
    final grain = settings.pluginSettings['grain']?['amount'] ?? settings.grain;
    final vignette =
        settings.pluginSettings['vignette']?['amount'] ?? settings.vignette;
    if (vignette != 0 || grain != 0) {
      image = PluginOperations.apply(image, 'grain', {'amount': grain});
      image = PluginOperations.apply(image, 'vignette', {'amount': vignette});
    }
    return image;
  }

  static img.Image _clarity(img.Image source, double amount) {
    final output = img.Image.from(source);
    final strength = amount / 100 * 0.65;
    for (var y = 1; y < source.height - 1; y++) {
      for (var x = 1; x < source.width - 1; x++) {
        final center = source.getPixel(x, y);
        final around = [
          source.getPixel(x - 1, y),
          source.getPixel(x + 1, y),
          source.getPixel(x, y - 1),
          source.getPixel(x, y + 1),
        ];
        final centerLuma =
            center.r * 0.2126 + center.g * 0.7152 + center.b * 0.0722;
        final average =
            around.fold<double>(
              0,
              (sum, pixel) =>
                  sum + pixel.r * 0.2126 + pixel.g * 0.7152 + pixel.b * 0.0722,
            ) /
            4;
        final delta = (centerLuma - average) * strength;
        final pixel = output.getPixel(x, y);
        pixel
          ..r = channel(pixel.r / 255 + delta / 255)
          ..g = channel(pixel.g / 255 + delta / 255)
          ..b = channel(pixel.b / 255 + delta / 255);
      }
    }
    return output;
  }

  static img.Image _sharpen(img.Image source, double amount) {
    final output = img.Image.from(source);
    final strength = amount / 100 * 1.4;
    for (var y = 1; y < source.height - 1; y++) {
      for (var x = 1; x < source.width - 1; x++) {
        final center = source.getPixel(x, y);
        final average = <num>[0, 0, 0];
        for (final offset in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
          final pixel = source.getPixel(x + offset.$1, y + offset.$2);
          average[0] += pixel.r;
          average[1] += pixel.g;
          average[2] += pixel.b;
        }
        final pixel = output.getPixel(x, y);
        pixel
          ..r = channel(
            (center.r + (center.r * 5 - average[0]) * strength / 4) / 255,
          )
          ..g = channel(
            (center.g + (center.g * 5 - average[1]) * strength / 4) / 255,
          )
          ..b = channel(
            (center.b + (center.b * 5 - average[2]) * strength / 4) / 255,
          );
      }
    }
    return output;
  }

  static HistogramData histogram(img.Image image) {
    const bins = 64;
    final red = List<int>.filled(bins, 0);
    final green = List<int>.filled(bins, 0);
    final blue = List<int>.filled(bins, 0);
    final luma = List<int>.filled(bins, 0);
    final stride = math.max(1, image.width * image.height ~/ 60000);
    var count = 0;
    for (final pixel in image) {
      if ((pixel.x + pixel.y * image.width) % stride != 0) continue;
      red[(pixel.r / 256 * bins).floor().clamp(0, bins - 1)]++;
      green[(pixel.g / 256 * bins).floor().clamp(0, bins - 1)]++;
      blue[(pixel.b / 256 * bins).floor().clamp(0, bins - 1)]++;
      final value = pixel.r * 0.2126 + pixel.g * 0.7152 + pixel.b * 0.0722;
      luma[(value / 256 * bins).floor().clamp(0, bins - 1)]++;
      count++;
    }
    return HistogramData(
      red.map((value) => value * 1000 ~/ math.max(1, count)).toList(),
      green.map((value) => value * 1000 ~/ math.max(1, count)).toList(),
      blue.map((value) => value * 1000 ~/ math.max(1, count)).toList(),
      luma.map((value) => value * 1000 ~/ math.max(1, count)).toList(),
    );
  }

  static LutFile adjustmentsToLut(
    Adjustments settings,
    String name, {
    LutFile? sourceLut,
  }) {
    const size = 17;
    final data = <double>[];
    final sourceSampler = sourceLut == null ? null : LutSampler(sourceLut);
    for (var z = 0; z < size; z++) {
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          var values = _gradeRgb(
            x / (size - 1),
            y / (size - 1),
            z / (size - 1),
            settings,
          );
          if (sourceSampler != null) {
            final mapped = sourceSampler.sample(
              values[0],
              values[1],
              values[2],
            );
            final strength = settings.lutStrength.clamp(0, 100) / 100;
            values = [
              mix(values[0], mapped[0], strength),
              mix(values[1], mapped[1], strength),
              mix(values[2], mapped[2], strength),
            ];
          }
          data.addAll(values.map(clamp01));
        }
      }
    }
    return LutFile(
      id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      size: size,
      data: data,
      domainMin: const [0, 0, 0],
      domainMax: const [1, 1, 1],
      builtIn: false,
    );
  }
}

class _ExportRequest {
  const _ExportRequest(this.request, this.quality);
  final RenderRequest request;
  final int quality;
}
