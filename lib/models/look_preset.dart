import 'package:frameone/models/adjustments.dart';

class LookPreset {
  const LookPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.adjustments,
    this.custom = false,
  });

  final String id;
  final String name;
  final String category;
  final Adjustments adjustments;
  final bool custom;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'custom': custom,
    'adjustments': adjustments.toJson(),
  };

  factory LookPreset.fromJson(Map<String, dynamic> json) => LookPreset(
    id: json['id'] as String,
    name: json['name'] as String,
    category: json['category'] as String? ?? '自定义',
    custom: json['custom'] as bool? ?? true,
    adjustments: Adjustments.fromJson(
      Map<String, dynamic>.from(json['adjustments'] as Map),
    ),
  );
}

const builtInLooks = <LookPreset>[
  LookPreset(
    id: 'clean',
    name: '干净',
    category: '基础',
    adjustments: Adjustments(contrast: 8, vibrance: 8, sharpness: 12),
  ),
  LookPreset(
    id: 'soft-portrait',
    name: '柔肤',
    category: '人像',
    adjustments: Adjustments(
      exposure: 0.2,
      contrast: -12,
      highlights: -18,
      shadows: 14,
      saturation: -8,
      clarity: -16,
    ),
  ),
  LookPreset(
    id: 'daylight',
    name: '日光',
    category: '风光',
    adjustments: Adjustments(
      contrast: 16,
      highlights: -22,
      shadows: 12,
      whites: 10,
      blacks: -8,
      vibrance: 18,
      clarity: 14,
    ),
  ),
  LookPreset(
    id: 'portra',
    name: '暖片',
    category: '胶片',
    adjustments: Adjustments(
      exposure: 0.15,
      contrast: -14,
      temperature: 16,
      tint: 5,
      saturation: -12,
      shadows: 20,
      fade: 14,
      grain: 18,
      vignette: 12,
    ),
  ),
  LookPreset(
    id: 'cinema',
    name: '青影',
    category: '电影',
    adjustments: Adjustments(
      contrast: 20,
      highlights: -28,
      shadows: -6,
      temperature: -10,
      tint: 8,
      saturation: -16,
      vignette: 22,
    ),
  ),
  LookPreset(
    id: 'mono',
    name: '银盐',
    category: '黑白',
    adjustments: Adjustments(
      contrast: 24,
      highlights: -12,
      shadows: 8,
      saturation: -100,
      clarity: 20,
      grain: 22,
      vignette: 16,
    ),
  ),
  LookPreset(
    id: 'night',
    name: '夜行',
    category: '夜景',
    adjustments: Adjustments(
      exposure: 0.35,
      contrast: 12,
      shadows: 22,
      blacks: 12,
      temperature: -8,
      vibrance: 10,
    ),
  ),
];
