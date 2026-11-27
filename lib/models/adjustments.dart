import 'dart:convert';

import 'package:flutter/foundation.dart';

@immutable
class CropRatio {
  const CropRatio(this.label, this.value);
  final String label;
  final double? value;

  static const original = CropRatio('原始', null);
  static const free = CropRatio('自由', 0);
  static const square = CropRatio('1:1', 1);
  static const portrait = CropRatio('4:5', 4 / 5);
  static const photo = CropRatio('3:2', 3 / 2);
  static const wide = CropRatio('16:9', 16 / 9);
  static const story = CropRatio('9:16', 9 / 16);
  static const values = [original, square, portrait, photo, wide, story];
}

@immutable
class Adjustments {
  const Adjustments({
    this.exposure = 0,
    this.contrast = 0,
    this.highlights = 0,
    this.shadows = 0,
    this.whites = 0,
    this.blacks = 0,
    this.temperature = 0,
    this.tint = 0,
    this.saturation = 0,
    this.vibrance = 0,
    this.clarity = 0,
    this.sharpness = 0,
    this.vignette = 0,
    this.grain = 0,
    this.fade = 0,
    this.rotation = 0,
    this.cropRatio = CropRatio.original,
    this.yaw = 0,
    this.pitch = 0,
    this.roll = 0,
    this.zoom = 1,
    this.lutId,
    this.lutStrength = 100,
    this.pluginSettings = const {},
  });

  final double exposure;
  final double contrast;
  final double highlights;
  final double shadows;
  final double whites;
  final double blacks;
  final double temperature;
  final double tint;
  final double saturation;
  final double vibrance;
  final double clarity;
  final double sharpness;
  final double vignette;
  final double grain;
  final double fade;
  final int rotation;
  final CropRatio cropRatio;
  final double yaw;
  final double pitch;
  final double roll;
  final double zoom;
  final String? lutId;
  final double lutStrength;
  final Map<String, Map<String, double>> pluginSettings;

  bool get isNeutral =>
      exposure == 0 &&
      contrast == 0 &&
      highlights == 0 &&
      shadows == 0 &&
      whites == 0 &&
      blacks == 0 &&
      temperature == 0 &&
      tint == 0 &&
      saturation == 0 &&
      vibrance == 0 &&
      clarity == 0 &&
      sharpness == 0 &&
      vignette == 0 &&
      grain == 0 &&
      fade == 0 &&
      rotation == 0 &&
      cropRatio == CropRatio.original &&
      yaw == 0 &&
      pitch == 0 &&
      roll == 0 &&
      zoom == 1 &&
      lutId == null &&
      pluginSettings.isEmpty;

  Adjustments copyWith({
    double? exposure,
    double? contrast,
    double? highlights,
    double? shadows,
    double? whites,
    double? blacks,
    double? temperature,
    double? tint,
    double? saturation,
    double? vibrance,
    double? clarity,
    double? sharpness,
    double? vignette,
    double? grain,
    double? fade,
    int? rotation,
    CropRatio? cropRatio,
    double? yaw,
    double? pitch,
    double? roll,
    double? zoom,
    String? lutId,
    bool clearLut = false,
    double? lutStrength,
    Map<String, Map<String, double>>? pluginSettings,
  }) {
    return Adjustments(
      exposure: exposure ?? this.exposure,
      contrast: contrast ?? this.contrast,
      highlights: highlights ?? this.highlights,
      shadows: shadows ?? this.shadows,
      whites: whites ?? this.whites,
      blacks: blacks ?? this.blacks,
      temperature: temperature ?? this.temperature,
      tint: tint ?? this.tint,
      saturation: saturation ?? this.saturation,
      vibrance: vibrance ?? this.vibrance,
      clarity: clarity ?? this.clarity,
      sharpness: sharpness ?? this.sharpness,
      vignette: vignette ?? this.vignette,
      grain: grain ?? this.grain,
      fade: fade ?? this.fade,
      rotation: rotation ?? this.rotation,
      cropRatio: cropRatio ?? this.cropRatio,
      yaw: yaw ?? this.yaw,
      pitch: pitch ?? this.pitch,
      roll: roll ?? this.roll,
      zoom: zoom ?? this.zoom,
      lutId: clearLut ? null : (lutId ?? this.lutId),
      lutStrength: lutStrength ?? this.lutStrength,
      pluginSettings: pluginSettings ?? this.pluginSettings,
    );
  }

  Map<String, dynamic> toJson() => {
    'exposure': exposure,
    'contrast': contrast,
    'highlights': highlights,
    'shadows': shadows,
    'whites': whites,
    'blacks': blacks,
    'temperature': temperature,
    'tint': tint,
    'saturation': saturation,
    'vibrance': vibrance,
    'clarity': clarity,
    'sharpness': sharpness,
    'vignette': vignette,
    'grain': grain,
    'fade': fade,
    'rotation': rotation,
    'cropLabel': cropRatio.label,
    'cropValue': cropRatio.value,
    'yaw': yaw,
    'pitch': pitch,
    'roll': roll,
    'zoom': zoom,
    'lutId': lutId,
    'lutStrength': lutStrength,
    'pluginSettings': pluginSettings.map(
      (key, value) => MapEntry(key, Map<String, double>.from(value)),
    ),
  };

  factory Adjustments.fromJson(Map<String, dynamic> json) {
    final label = json['cropLabel'] as String?;
    final value = (json['cropValue'] as num?)?.toDouble();
    final ratio = CropRatio.values.firstWhere(
      (item) => item.label == label,
      orElse: () => CropRatio(label ?? '原始', value),
    );
    return Adjustments(
      exposure: (json['exposure'] as num?)?.toDouble() ?? 0,
      contrast: (json['contrast'] as num?)?.toDouble() ?? 0,
      highlights: (json['highlights'] as num?)?.toDouble() ?? 0,
      shadows: (json['shadows'] as num?)?.toDouble() ?? 0,
      whites: (json['whites'] as num?)?.toDouble() ?? 0,
      blacks: (json['blacks'] as num?)?.toDouble() ?? 0,
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0,
      tint: (json['tint'] as num?)?.toDouble() ?? 0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 0,
      vibrance: (json['vibrance'] as num?)?.toDouble() ?? 0,
      clarity: (json['clarity'] as num?)?.toDouble() ?? 0,
      sharpness: (json['sharpness'] as num?)?.toDouble() ?? 0,
      vignette: (json['vignette'] as num?)?.toDouble() ?? 0,
      grain: (json['grain'] as num?)?.toDouble() ?? 0,
      fade: (json['fade'] as num?)?.toDouble() ?? 0,
      rotation: (json['rotation'] as num?)?.toInt() ?? 0,
      cropRatio: ratio,
      yaw: (json['yaw'] as num?)?.toDouble() ?? 0,
      pitch: (json['pitch'] as num?)?.toDouble() ?? 0,
      roll: (json['roll'] as num?)?.toDouble() ?? 0,
      zoom: (json['zoom'] as num?)?.toDouble() ?? 1,
      lutId: json['lutId'] as String?,
      lutStrength: (json['lutStrength'] as num?)?.toDouble() ?? 100,
      pluginSettings:
          (json['pluginSettings'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(
              key,
              (value as Map<String, dynamic>).map(
                (name, number) => MapEntry(name, (number as num).toDouble()),
              ),
            ),
          ) ??
          const {},
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Adjustments &&
      runtimeType == other.runtimeType &&
      jsonEncode(toJson()) == jsonEncode(other.toJson());

  @override
  int get hashCode => Object.hashAll(toJson().values);
}
