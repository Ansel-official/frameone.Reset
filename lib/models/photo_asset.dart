import 'package:flutter/foundation.dart';
import 'package:frameone/models/adjustments.dart';

@immutable
class PhotoAsset {
  const PhotoAsset({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.width,
    required this.height,
    required this.bytesLength,
    this.path,
    this.thumbnailPath,
    this.bytes,
    this.favorite = false,
    this.rating = 0,
    this.adjustments = const Adjustments(),
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final int width;
  final int height;
  final int bytesLength;
  final String? path;
  final String? thumbnailPath;
  final Uint8List? bytes;
  final bool favorite;
  final int rating;
  final Adjustments adjustments;

  String get resolution => '$width × $height';

  PhotoAsset copyWith({
    String? name,
    bool? favorite,
    int? rating,
    Adjustments? adjustments,
  }) => PhotoAsset(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    width: width,
    height: height,
    bytesLength: bytesLength,
    path: path,
    thumbnailPath: thumbnailPath,
    bytes: bytes,
    favorite: favorite ?? this.favorite,
    rating: rating ?? this.rating,
    adjustments: adjustments ?? this.adjustments,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'width': width,
    'height': height,
    'bytesLength': bytesLength,
    'path': path,
    'thumbnailPath': thumbnailPath,
    'favorite': favorite,
    'rating': rating,
    'adjustments': adjustments.toJson(),
  };

  factory PhotoAsset.fromJson(Map<String, dynamic> json) => PhotoAsset(
    id: json['id'] as String,
    name: json['name'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    width: (json['width'] as num).toInt(),
    height: (json['height'] as num).toInt(),
    bytesLength: (json['bytesLength'] as num).toInt(),
    path: json['path'] as String?,
    thumbnailPath: json['thumbnailPath'] as String?,
    favorite: json['favorite'] as bool? ?? false,
    rating: (json['rating'] as num?)?.toInt() ?? 0,
    adjustments: Adjustments.fromJson(
      Map<String, dynamic>.from(json['adjustments'] as Map? ?? const {}),
    ),
  );
}
