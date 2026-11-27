import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:frameone/models/lut_file.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/services/lut_engine.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  StorageService._();
  static final instance = StorageService._();

  static const _uuid = Uuid();
  static const _allowedExtensions = [
    'jpg',
    'jpeg',
    'png',
    'webp',
    'bmp',
    'tif',
    'tiff',
  ];
  Directory? _documents;

  Future<Directory> get _root async {
    if (kIsWeb) throw UnsupportedError('Web uses in-memory storage.');
    return _documents ??= await getApplicationDocumentsDirectory();
  }

  Future<List<PhotoAsset>> loadPhotos() async {
    if (kIsWeb) return [];
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString('frameone.photos');
    if (raw == null) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final photos = decoded
        .map(
          (item) => PhotoAsset.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .where((photo) => photo.path != null && File(photo.path!).existsSync())
        .toList();
    if (photos.length != decoded.length) await savePhotos(photos);
    return photos;
  }

  Future<void> savePhotos(List<PhotoAsset> photos) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'frameone.photos',
      jsonEncode(photos.map((photo) => photo.toJson()).toList()),
    );
  }

  Future<PhotoAsset> importPlatformFile(PlatformFile file) async {
    final extension = file.extension?.toLowerCase();
    if (extension == null || !_allowedExtensions.contains(extension)) {
      throw const FormatException('请选择 JPEG、PNG、WebP、BMP 或 TIFF 图片。');
    }
    final length = await file.length();
    if (length != null && length > 80 * 1024 * 1024) {
      throw const FormatException('单张图片不能超过 80 MB。');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const FormatException('无法读取所选文件。');
    }
    return importBytes(bytes, file.name);
  }

  Future<PhotoAsset> importBytes(Uint8List bytes, String name) async {
    if (bytes.length > 80 * 1024 * 1024) {
      throw const FormatException('单张图片不能超过 80 MB。');
    }
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('图片数据损坏或格式暂不支持。');
    }
    if (decoded.width < 1 ||
        decoded.height < 1 ||
        decoded.width > 30000 ||
        decoded.height > 30000 ||
        decoded.width * decoded.height > 80000000) {
      throw const FormatException('图片尺寸超出安全范围（最多 8000 万像素）。');
    }
    final id = _uuid.v4();
    final extension = name.split('.').last.toLowerCase();
    String? path;
    String? thumbnailPath;
    if (!kIsWeb) {
      final root = await _root;
      final photos = Directory('${root.path}/FrameOne/photos');
      final thumbnails = Directory('${root.path}/FrameOne/thumbnails');
      await photos.create(recursive: true);
      await thumbnails.create(recursive: true);
      path = '${photos.path}/$id.$extension';
      thumbnailPath = '${thumbnails.path}/$id.jpg';
      await File(path).writeAsBytes(bytes, flush: true);
      final thumbnail = img.copyResize(decoded, width: 640);
      await File(
        thumbnailPath,
      ).writeAsBytes(img.encodeJpg(thumbnail, quality: 86));
    }
    return PhotoAsset(
      id: id,
      name: name,
      createdAt: DateTime.now(),
      width: decoded.width,
      height: decoded.height,
      bytesLength: bytes.length,
      path: path,
      thumbnailPath: thumbnailPath,
      bytes: kIsWeb ? bytes : null,
    );
  }

  Future<Uint8List> readBytes(PhotoAsset photo) async {
    if (photo.bytes != null) return photo.bytes!;
    if (photo.path == null) throw const FormatException('照片文件不存在。');
    return File(photo.path!).readAsBytes();
  }

  Future<void> deletePhoto(PhotoAsset photo) async {
    if (kIsWeb) return;
    if (photo.path != null) {
      final file = File(photo.path!);
      if (await file.exists()) await file.delete();
    }
    if (photo.thumbnailPath != null) {
      final file = File(photo.thumbnailPath!);
      if (await file.exists()) await file.delete();
    }
  }

  Future<List<LutFile>> loadLuts() async {
    final builtIns = createBuiltInLuts();
    if (kIsWeb) return builtIns;
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString('frameone.luts');
    if (raw == null) return builtIns;
    final decoded = jsonDecode(raw) as List<dynamic>;
    final custom = <LutFile>[];
    for (final item in decoded) {
      final metadata = LutFile.fromJson(Map<String, dynamic>.from(item as Map));
      final path = metadata.path;
      if (path == null || !await File(path).exists()) continue;
      try {
        custom.add(
          LutParser.parse(
            await File(path).readAsString(),
            name: metadata.name,
            id: metadata.id,
            path: path,
          ),
        );
      } catch (_) {
        continue;
      }
    }
    return [...builtIns, ...custom];
  }

  Future<void> saveCustomLuts(List<LutFile> luts) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'frameone.luts',
      jsonEncode(
        luts.where((lut) => !lut.builtIn).map((lut) => lut.toJson()).toList(),
      ),
    );
  }

  Future<LutFile> saveLut(LutFile lut) async {
    final root = await _root;
    final directory = Directory('${root.path}/FrameOne/luts');
    await directory.create(recursive: true);
    final path = '${directory.path}/${lut.id}.cube';
    await File(path).writeAsString(LutParser.serialize(lut), flush: true);
    return LutFile(
      id: lut.id,
      name: lut.name,
      size: lut.size,
      data: lut.data,
      domainMin: lut.domainMin,
      domainMax: lut.domainMax,
      is3d: lut.is3d,
      path: path,
    );
  }

  Future<void> deleteLut(LutFile lut) async {
    if (lut.builtIn || lut.path == null) return;
    final file = File(lut.path!);
    if (await file.exists()) await file.delete();
  }
}
