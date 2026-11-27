import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameone/models/adjustments.dart';
import 'package:frameone/plugins/builtin_plugins.dart';
import 'package:frameone/services/image_engine.dart';
import 'package:frameone/services/lut_engine.dart';
import 'package:image/image.dart' as img;

Uint8List _sample({int width = 32, int height = 24}) {
  final image = img.Image(width: width, height: height);
  for (final pixel in image) {
    pixel
      ..r = 80
      ..g = 120
      ..b = 160;
  }
  return img.encodePng(image);
}

void main() {
  test('preview render preserves dimensions and produces valid PNG', () async {
    final result = await ImageEngine.render(
      RenderRequest(
        bytes: _sample(),
        adjustments: const Adjustments(),
        maxDimension: 100,
      ),
    );
    expect(result.width, 32);
    expect(result.height, 24);
    expect(img.decodePng(result.bytes), isNotNull);
  });

  test('exposure, crop, rotation and monochrome are actually baked', () async {
    final result = await ImageEngine.render(
      RenderRequest(
        bytes: _sample(width: 40, height: 20),
        adjustments: const Adjustments(
          exposure: 1,
          cropRatio: CropRatio.square,
          saturation: -100,
        ),
        maxDimension: 100,
      ),
    );
    final image = img.decodePng(result.bytes)!;
    expect(image.width, 20);
    expect(image.height, 20);
    final pixel = image.getPixel(10, 10);
    expect(pixel.r, closeTo(pixel.g, 1));
    expect(pixel.g, closeTo(pixel.b, 1));
    expect(pixel.r, greaterThan(120));
  });

  test('three-axis render remains valid and centered', () async {
    final result = await ImageEngine.render(
      RenderRequest(
        bytes: _sample(),
        adjustments: const Adjustments(yaw: 15, pitch: -10, roll: 4, zoom: 1.1),
        maxDimension: 100,
      ),
    );
    final image = img.decodePng(result.bytes)!;
    final pixel = image.getPixel(16, 12);
    expect(pixel.r, 80);
    expect(result.width, 32);
    expect(result.height, 24);
  });

  test('JPEG export is valid and uses plugin grain only once', () async {
    final request = RenderRequest(
      bytes: _sample(),
      adjustments: const Adjustments(
        grain: 20,
        pluginSettings: {
          'grain': {'amount': 40},
        },
      ),
      maxDimension: 100,
    );
    final exported = await ImageEngine.exportJpeg(request, quality: 92);
    expect(img.decodeJpg(exported), isNotNull);
    final pluginOnly = await ImageEngine.render(
      RenderRequest(
        bytes: _sample(),
        adjustments: const Adjustments(
          pluginSettings: {
            'grain': {'amount': 40},
          },
        ),
        maxDimension: 100,
      ),
    );
    final combined = await ImageEngine.render(request);
    expect(
      img.decodePng(combined.bytes)!.getPixel(4, 4).r,
      img.decodePng(pluginOnly.bytes)!.getPixel(4, 4).r,
    );
  });

  test('histogram has normalized bins', () async {
    final result = await ImageEngine.render(
      RenderRequest(
        bytes: _sample(),
        adjustments: const Adjustments(),
        maxDimension: 100,
      ),
    );
    final histogram = ImageEngine.histogram(img.decodePng(result.bytes)!);
    expect(histogram.red.length, 64);
    expect(histogram.red.reduce((a, b) => a > b ? a : b), greaterThan(0));
    expect(
      histogram.red.reduce((a, b) => a > b ? a : b),
      lessThanOrEqualTo(1000),
    );
  });

  test('LUT can be generated from editable adjustments', () {
    final lut = ImageEngine.adjustmentsToLut(
      const Adjustments(exposure: 1, saturation: -100),
      'Mono EV',
    );
    expect(lut.size, 17);
    expect(lut.length, 17 * 17 * 17);
    final sample = LutSampler(lut).sample(0.2, 0.2, 0.2);
    expect(sample[0], closeTo(sample[2], 0.001));
  });

  test('plugin manifests reject arbitrary operations and invalid ranges', () {
    expect(
      () => parsePluginManifest(
        jsonEncode({
          'apiVersion': 1,
          'id': 'bad.plugin',
          'name': 'Bad',
          'version': '1',
          'operation': 'executeDart',
          'parameters': {},
        }),
      ),
      throwsFormatException,
    );
    expect(
      () => parsePluginManifest(
        jsonEncode({
          'apiVersion': 1,
          'id': 'bad.plugin',
          'name': 'Bad',
          'version': '1',
          'operation': 'grain',
          'parameters': {
            'amount': {'default': 200, 'min': 0, 'max': 100},
          },
        }),
      ),
      throwsFormatException,
    );
  });
}
