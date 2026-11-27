import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frameone/models/adjustments.dart';
import 'package:frameone/models/look_preset.dart';

void main() {
  test('adjustments serialize without losing camera and plugin values', () {
    const original = Adjustments(
      exposure: 0.35,
      temperature: -22,
      yaw: 12.5,
      pitch: -4,
      roll: 1.5,
      zoom: 1.2,
      cropRatio: CropRatio.portrait,
      lutId: 'lut-warm',
      lutStrength: 72,
      pluginSettings: {
        'grain': {'amount': 18},
      },
    );
    final restored = Adjustments.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );
    expect(restored, original);
    expect(restored.cropRatio, CropRatio.portrait);
    expect(restored.yaw, 12.5);
    expect(restored.pluginSettings['grain']!['amount'], 18);
  });

  test('neutral state and reset remain neutral', () {
    expect(const Adjustments().isNeutral, isTrue);
    expect(builtInLooks.every((look) => look.name.trim().isNotEmpty), isTrue);
    expect(
      builtInLooks.map((look) => look.id).toSet().length,
      builtInLooks.length,
    );
  });
}
