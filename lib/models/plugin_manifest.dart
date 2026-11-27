class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.operation,
    required this.parameters,
    this.author,
    this.enabled = true,
  });

  final String id;
  final String name;
  final String version;
  final String description;
  final String operation;
  final Map<String, PluginParameter> parameters;
  final String? author;
  final bool enabled;

  PluginManifest copyWith({bool? enabled}) => PluginManifest(
    id: id,
    name: name,
    version: version,
    description: description,
    operation: operation,
    parameters: parameters,
    author: author,
    enabled: enabled ?? this.enabled,
  );

  Map<String, dynamic> toJson() => {
    'apiVersion': 1,
    'id': id,
    'name': name,
    'version': version,
    'description': description,
    'operation': operation,
    'author': author,
    'enabled': enabled,
    'parameters': parameters.map((key, value) => MapEntry(key, value.toJson())),
  };

  factory PluginManifest.fromJson(Map<String, dynamic> json) {
    final rawParameters = Map<String, dynamic>.from(
      json['parameters'] as Map? ?? const {},
    );
    return PluginManifest(
      id: json['id'] as String,
      name: json['name'] as String,
      version: json['version'] as String? ?? '1.0.0',
      description: json['description'] as String? ?? '',
      operation: json['operation'] as String,
      author: json['author'] as String?,
      enabled: json['enabled'] as bool? ?? true,
      parameters: rawParameters.map(
        (key, value) => MapEntry(
          key,
          PluginParameter.fromJson(Map<String, dynamic>.from(value as Map)),
        ),
      ),
    );
  }
}

class PluginParameter {
  const PluginParameter({
    required this.label,
    required this.defaultValue,
    required this.min,
    required this.max,
    this.step = 1,
  });

  final String label;
  final double defaultValue;
  final double min;
  final double max;
  final double step;

  Map<String, dynamic> toJson() => {
    'label': label,
    'default': defaultValue,
    'min': min,
    'max': max,
    'step': step,
  };

  factory PluginParameter.fromJson(Map<String, dynamic> json) =>
      PluginParameter(
        label: json['label'] as String? ?? '',
        defaultValue: (json['default'] as num?)?.toDouble() ?? 0,
        min: (json['min'] as num?)?.toDouble() ?? 0,
        max: (json['max'] as num?)?.toDouble() ?? 100,
        step: (json['step'] as num?)?.toDouble() ?? 1,
      );
}
