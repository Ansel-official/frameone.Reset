import 'dart:convert';

import 'package:frameone/models/plugin_manifest.dart';

const allowedPluginOperations = {'grain', 'vignette', 'border', 'monochrome'};

final builtInPlugins = <PluginManifest>[
  const PluginManifest(
    id: 'studio.grain',
    name: '胶片颗粒',
    version: '1.0.0',
    author: 'FrameOne Studio',
    description: '可调颗粒强度，不依赖网络与 AI。',
    operation: 'grain',
    parameters: {
      'amount': PluginParameter(
        label: '强度',
        defaultValue: 20,
        min: 0,
        max: 100,
      ),
    },
  ),
  const PluginManifest(
    id: 'studio.vignette',
    name: '光学暗角',
    version: '1.0.0',
    author: 'FrameOne Studio',
    description: '模拟镜头边缘失光，支持负值提亮。',
    operation: 'vignette',
    parameters: {
      'amount': PluginParameter(
        label: '强度',
        defaultValue: 20,
        min: -100,
        max: 100,
      ),
    },
  ),
  const PluginManifest(
    id: 'studio.border',
    name: '纯色边框',
    version: '1.0.0',
    author: 'FrameOne Studio',
    description: '为成片添加克制的黑色照片边框。',
    operation: 'border',
    parameters: {
      'amount': PluginParameter(label: '宽度', defaultValue: 6, min: 0, max: 80),
    },
  ),
  const PluginManifest(
    id: 'studio.monochrome',
    name: '黑白转换',
    version: '1.0.0',
    author: 'FrameOne Studio',
    description: '基于感知亮度权重转换为黑白。',
    operation: 'monochrome',
    parameters: {},
  ),
];

PluginManifest parsePluginManifest(String source) {
  if (source.length > 256 * 1024) {
    throw const FormatException('插件清单超过 256 KB。');
  }
  final json = Map<String, dynamic>.from(jsonDecode(source) as Map);
  if (json['apiVersion'] != 1) {
    throw const FormatException('仅支持 FrameOne Plugin API 1.0。');
  }
  final manifest = PluginManifest.fromJson(json);
  if (!RegExp(r'^[a-zA-Z0-9._-]{2,80}$').hasMatch(manifest.id)) {
    throw const FormatException('插件 ID 格式无效。');
  }
  if (!allowedPluginOperations.contains(manifest.operation)) {
    throw const FormatException('插件操作不在 V1.0 安全白名单内。');
  }
  if (manifest.name.trim().isEmpty || manifest.version.trim().isEmpty) {
    throw const FormatException('插件名称和版本不能为空。');
  }
  if (manifest.parameters.length > 16) {
    throw const FormatException('单个插件最多支持 16 个参数。');
  }
  for (final parameter in manifest.parameters.values) {
    if (!parameter.min.isFinite ||
        !parameter.max.isFinite ||
        !parameter.defaultValue.isFinite ||
        parameter.max <= parameter.min ||
        parameter.defaultValue < parameter.min ||
        parameter.defaultValue > parameter.max ||
        parameter.step <= 0) {
      throw const FormatException('插件参数范围无效。');
    }
  }
  return manifest;
}
