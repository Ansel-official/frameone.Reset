class LutFile {
  const LutFile({
    required this.id,
    required this.name,
    required this.size,
    required this.data,
    required this.domainMin,
    required this.domainMax,
    this.is3d = true,
    this.path,
    this.builtIn = false,
  });

  final String id;
  final String name;
  final int size;
  final List<double> data;
  final List<double> domainMin;
  final List<double> domainMax;
  final bool is3d;
  final String? path;
  final bool builtIn;

  int get length => data.length ~/ 3;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'size': size,
    'path': path,
    'builtIn': builtIn,
  };

  factory LutFile.fromJson(Map<String, dynamic> json) => LutFile(
    id: json['id'] as String,
    name: json['name'] as String,
    size: (json['size'] as num).toInt(),
    data: const [],
    domainMin: const [0, 0, 0],
    domainMax: const [1, 1, 1],
    path: json['path'] as String?,
    builtIn: json['builtIn'] as bool? ?? false,
  );
}
