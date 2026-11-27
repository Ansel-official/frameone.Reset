import 'dart:math' as math;

import 'package:image/image.dart' as img;

abstract interface class FrameOnePlugin {
  String get id;
  String get name;
  String get version;

  /// Return a new image or mutate [input] and return it.
  img.Image process(img.Image input, Map<String, double> parameters);
}

class PluginContext {
  const PluginContext(this.input, this.parameters);
  final img.Image input;
  final Map<String, double> parameters;

  double number(String key, double fallback) => parameters[key] ?? fallback;
}

class PluginRegistry {
  final Map<String, FrameOnePlugin> _plugins = {};

  Iterable<FrameOnePlugin> get plugins => _plugins.values;

  void register(FrameOnePlugin plugin) {
    _plugins[plugin.id] = plugin;
  }

  FrameOnePlugin? operator [](String id) => _plugins[id];

  img.Image apply(String id, img.Image input, Map<String, double> parameters) {
    final plugin = _plugins[id];
    if (plugin == null) throw StateError('Plugin "$id" is not registered.');
    return plugin.process(input, parameters);
  }
}

class GrainPlugin implements FrameOnePlugin {
  @override
  String get id => 'grain';
  @override
  String get name => '胶片颗粒';
  @override
  String get version => '1.0.0';

  @override
  img.Image process(img.Image input, Map<String, double> parameters) {
    return PluginOperations.apply(input, 'grain', parameters);
  }
}

class VignettePlugin implements FrameOnePlugin {
  @override
  String get id => 'vignette';
  @override
  String get name => '暗角';
  @override
  String get version => '1.0.0';

  @override
  img.Image process(img.Image input, Map<String, double> parameters) {
    return PluginOperations.apply(input, 'vignette', parameters);
  }
}

class BorderPlugin implements FrameOnePlugin {
  @override
  String get id => 'border';
  @override
  String get name => '照片边框';
  @override
  String get version => '1.0.0';

  @override
  img.Image process(img.Image input, Map<String, double> parameters) {
    return PluginOperations.apply(input, 'border', parameters);
  }
}

class PluginOperations {
  static img.Image apply(
    img.Image input,
    String operation,
    Map<String, double> parameters,
  ) {
    switch (operation) {
      case 'grain':
        return _grain(input, parameters['amount'] ?? 20);
      case 'vignette':
        return _vignette(input, parameters['amount'] ?? 20);
      case 'border':
        return _border(input, parameters['amount'] ?? 6);
      case 'monochrome':
        return _monochrome(input);
      default:
        throw ArgumentError('Unsupported plugin operation: $operation');
    }
  }

  static img.Image _grain(img.Image input, double rawAmount) {
    final amount = rawAmount.clamp(0, 100) / 100 * 0.11;
    final output = img.Image.from(input);
    for (var y = 0; y < output.height; y++) {
      for (var x = 0; x < output.width; x++) {
        final pixel = output.getPixel(x, y);
        final seed = (x * 374761393 + y * 668265263) & 0x7fffffff;
        final noise =
            ((seed ^ (seed >> 13)) * 1274126177 & 0x7fffffff) / 0x7fffffff -
            0.5;
        pixel
          ..r = _channel(pixel.r / 255 + noise * amount)
          ..g = _channel(pixel.g / 255 + noise * amount)
          ..b = _channel(pixel.b / 255 + noise * amount);
      }
    }
    return output;
  }

  static img.Image _vignette(img.Image input, double rawAmount) {
    final amount = rawAmount.clamp(-100, 100) / 100;
    final output = img.Image.from(input);
    final cx = (output.width - 1) / 2;
    final cy = (output.height - 1) / 2;
    final maxDistance = math.sqrt(cx * cx + cy * cy);
    for (var y = 0; y < output.height; y++) {
      for (var x = 0; x < output.width; x++) {
        final distance =
            math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) / maxDistance;
        final factor = 1 - amount * smoothstep(0.25, 1, distance) * 0.75;
        final pixel = output.getPixel(x, y);
        pixel
          ..r = _channel(pixel.r / 255 * factor)
          ..g = _channel(pixel.g / 255 * factor)
          ..b = _channel(pixel.b / 255 * factor);
      }
    }
    return output;
  }

  static img.Image _border(img.Image input, double rawAmount) {
    final border = rawAmount.round().clamp(0, 80);
    if (border == 0) return input;
    final output = img.Image(
      width: input.width + border * 2,
      height: input.height + border * 2,
      numChannels: input.numChannels,
    );
    img.compositeImage(output, input, dstX: border, dstY: border);
    return output;
  }

  static img.Image _monochrome(img.Image input) {
    final output = img.Image.from(input);
    for (final pixel in output) {
      final luma = pixel.r * 0.2126 + pixel.g * 0.7152 + pixel.b * 0.0722;
      pixel
        ..r = luma
        ..g = luma
        ..b = luma;
    }
    return output;
  }
}

int _channel(double value) => (value.clamp(0, 1) * 255).round();

double smoothstep(double edge0, double edge1, double value) {
  final t = ((value - edge0) / (edge1 - edge0)).clamp(0, 1);
  return (t * t * (3 - 2 * t)).toDouble();
}
