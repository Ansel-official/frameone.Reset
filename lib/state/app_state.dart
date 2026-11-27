import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:frameone/models/adjustments.dart';
import 'package:frameone/models/app_settings.dart';
import 'package:frameone/models/look_preset.dart';
import 'package:frameone/models/lut_file.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/models/plugin_manifest.dart';
import 'package:frameone/plugins/builtin_plugins.dart';
import 'package:frameone/services/image_engine.dart';
import 'package:frameone/services/lut_engine.dart';
import 'package:frameone/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppState extends ChangeNotifier {
  final _storage = StorageService.instance;
  final List<PhotoAsset> _photos = [];
  final List<LutFile> _luts = [];
  final List<LookPreset> _customLooks = [];
  final List<PluginManifest> _importedPlugins = [];
  final List<Adjustments> _undo = [];
  final List<Adjustments> _redo = [];

  AppSettings _settings = const AppSettings();
  String? _selectedPhotoId;
  Adjustments _adjustments = const Adjustments();
  Adjustments? _editSessionStart;
  bool _initialized = false;
  bool _busy = false;
  String? _notice;
  Timer? _noticeTimer;

  bool get initialized => _initialized;
  bool get busy => _busy;
  String? get notice => _notice;
  AppSettings get settings => _settings;
  List<PhotoAsset> get photos => List.unmodifiable(_photos);
  List<LutFile> get luts => List.unmodifiable(_luts);
  List<LookPreset> get looks => [...builtInLooks, ..._customLooks];
  List<PluginManifest> get plugins => [...builtInPlugins, ..._importedPlugins];
  PhotoAsset? get currentPhoto => _selectedPhotoId == null
      ? null
      : _photos.where((photo) => photo.id == _selectedPhotoId).firstOrNull;
  Adjustments get adjustments => _adjustments;
  Adjustments get processingAdjustments {
    final enabledOperations = plugins
        .where((plugin) => plugin.enabled)
        .map((plugin) => plugin.operation)
        .toSet();
    return _adjustments.copyWith(
      pluginSettings: Map.fromEntries(
        _adjustments.pluginSettings.entries.where(
          (entry) => enabledOperations.contains(entry.key),
        ),
      ),
    );
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Future<void> initialize() async {
    if (_initialized) return;
    _settings = await AppSettings.load();
    try {
      _photos.addAll(await _storage.loadPhotos());
    } catch (error) {
      _setNotice('本地资料库读取失败：$error');
    }
    try {
      _luts.addAll(await _storage.loadLuts());
    } catch (error) {
      _luts.addAll(createBuiltInLuts());
      _setNotice('LUT 资料库读取失败，已加载内置 LUT。');
    }
    final preferences = await SharedPreferences.getInstance();
    final rawLooks = preferences.getString('frameone.looks');
    if (rawLooks != null) {
      try {
        final decoded = jsonDecode(rawLooks) as List<dynamic>;
        _customLooks.addAll(
          decoded.map(
            (item) =>
                LookPreset.fromJson(Map<String, dynamic>.from(item as Map)),
          ),
        );
      } catch (_) {
        _setNotice('自定义预设读取失败，已保留内置预设。');
      }
    }
    final rawPlugins = preferences.getString('frameone.plugins');
    if (rawPlugins != null) {
      try {
        final decoded = jsonDecode(rawPlugins) as List<dynamic>;
        _importedPlugins.addAll(
          decoded.map(
            (item) =>
                PluginManifest.fromJson(Map<String, dynamic>.from(item as Map)),
          ),
        );
      } catch (_) {
        _setNotice('插件配置读取失败，已跳过损坏项。');
      }
    }
    _initialized = true;
    notifyListeners();
  }

  void _setBusy(bool value) {
    _busy = value;
    notifyListeners();
  }

  void showNotice(String message) => _setNotice(message);

  void _setNotice(String message) {
    _noticeTimer?.cancel();
    _notice = message;
    _noticeTimer = Timer(const Duration(seconds: 4), () {
      _notice = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void dismissNotice() {
    _noticeTimer?.cancel();
    _notice = null;
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings value) async {
    _settings = value;
    notifyListeners();
    await value.save();
  }

  Future<void> importPhotos() async {
    _setBusy(true);
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'jpg',
          'jpeg',
          'png',
          'webp',
          'bmp',
          'tif',
          'tiff',
        ],
      );
      if (result.isEmpty) return;
      var count = 0;
      for (final file in result) {
        try {
          final photo = await _storage.importPlatformFile(file);
          _photos.insert(0, photo);
          count++;
        } catch (error) {
          _setNotice('${file.name}：$error');
        }
      }
      await _persistPhotos();
      if (_selectedPhotoId == null && _photos.isNotEmpty) {
        selectPhoto(_photos.first.id);
      }
      if (count > 0) _setNotice('已导入 $count 张照片');
    } catch (error) {
      _setNotice('导入失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> addCapturedPhoto(Uint8List bytes, String name) async {
    _setBusy(true);
    try {
      final photo = await _storage.importBytes(bytes, name);
      _photos.insert(0, photo);
      await _persistPhotos();
      selectPhoto(photo.id);
      _setNotice('照片已保存到资料库');
    } catch (error) {
      _setNotice('保存照片失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _persistPhotos() async {
    try {
      await _storage.savePhotos(_photos);
    } catch (error) {
      _setNotice('资料库保存失败：$error');
    }
  }

  void selectPhoto(String? id) {
    if (_selectedPhotoId == id) return;
    _editSessionStart = null;
    _selectedPhotoId = id;
    _adjustments = currentPhoto?.adjustments ?? const Adjustments();
    _undo.clear();
    _redo.clear();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    final index = _photos.indexWhere((photo) => photo.id == id);
    if (index < 0) return;
    _photos[index] = _photos[index].copyWith(
      favorite: !_photos[index].favorite,
    );
    await _persistPhotos();
    notifyListeners();
  }

  Future<void> ratePhoto(String id, int rating) async {
    final index = _photos.indexWhere((photo) => photo.id == id);
    if (index < 0) return;
    _photos[index] = _photos[index].copyWith(rating: rating.clamp(0, 5));
    await _persistPhotos();
    notifyListeners();
  }

  Future<void> deletePhoto(String id) async {
    final index = _photos.indexWhere((photo) => photo.id == id);
    if (index < 0) return;
    final photo = _photos[index];
    await _storage.deletePhoto(photo);
    _photos.removeAt(index);
    if (_selectedPhotoId == id) {
      selectPhoto(_photos.isEmpty ? null : _photos.first.id);
    }
    await _persistPhotos();
    notifyListeners();
  }

  void beginAdjustmentEdit() {
    _editSessionStart = _adjustments;
  }

  void updateAdjustments(Adjustments value, {bool record = true}) {
    if (record) {
      _undo.add(_adjustments);
      if (_undo.length > 80) _undo.removeAt(0);
      _redo.clear();
    }
    _adjustments = value;
    if (record) _saveCurrentAdjustments();
    notifyListeners();
  }

  void endAdjustmentEdit() {
    final start = _editSessionStart;
    _editSessionStart = null;
    if (start != null && start != _adjustments) {
      _undo.add(start);
      if (_undo.length > 80) _undo.removeAt(0);
      _redo.clear();
      _saveCurrentAdjustments();
      notifyListeners();
    }
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_adjustments);
    _adjustments = _undo.removeLast();
    _saveCurrentAdjustments();
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_adjustments);
    _adjustments = _redo.removeLast();
    _saveCurrentAdjustments();
    notifyListeners();
  }

  void resetAdjustments() {
    if (_adjustments.isNeutral) return;
    _undo.add(_adjustments);
    _redo.clear();
    _adjustments = const Adjustments();
    _saveCurrentAdjustments();
    notifyListeners();
  }

  void applyLook(LookPreset look) {
    if (_adjustments != look.adjustments) {
      _undo.add(_adjustments);
      _redo.clear();
      _adjustments = look.adjustments;
      _saveCurrentAdjustments();
      notifyListeners();
    }
  }

  Future<void> saveLook(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    _customLooks.add(
      LookPreset(
        id: 'look-${DateTime.now().microsecondsSinceEpoch}',
        name: cleanName,
        category: '自定义',
        adjustments: _adjustments,
        custom: true,
      ),
    );
    await _persistLooks();
    _setNotice('预设“$cleanName”已保存');
  }

  Future<void> deleteLook(String id) async {
    _customLooks.removeWhere((look) => look.id == id);
    await _persistLooks();
    notifyListeners();
  }

  Future<void> _persistLooks() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'frameone.looks',
      jsonEncode(_customLooks.map((look) => look.toJson()).toList()),
    );
  }

  void _saveCurrentAdjustments() {
    final id = _selectedPhotoId;
    if (id == null) return;
    final index = _photos.indexWhere((photo) => photo.id == id);
    if (index < 0) return;
    _photos[index] = _photos[index].copyWith(adjustments: _adjustments);
    _persistPhotos();
  }

  void togglePluginParameter(
    PluginManifest plugin,
    String parameter,
    bool enabled,
  ) {
    final settings = Map<String, Map<String, double>>.from(
      _adjustments.pluginSettings,
    );
    final current = Map<String, double>.from(settings[plugin.operation] ?? {});
    if (enabled) {
      for (final entry in plugin.parameters.entries) {
        current.putIfAbsent(entry.key, () => entry.value.defaultValue);
      }
      settings[plugin.operation] = current;
    } else {
      settings.remove(plugin.operation);
    }
    updateAdjustments(_adjustments.copyWith(pluginSettings: settings));
  }

  void setPluginParameter(
    PluginManifest plugin,
    String parameter,
    double value,
  ) {
    final definition = plugin.parameters[parameter];
    if (definition == null) return;
    final clamped = value.clamp(definition.min, definition.max);
    final settings = Map<String, Map<String, double>>.from(
      _adjustments.pluginSettings,
    );
    final current = Map<String, double>.from(settings[plugin.operation] ?? {});
    current[parameter] = clamped;
    settings[plugin.operation] = current;
    updateAdjustments(
      _adjustments.copyWith(pluginSettings: settings),
      record: false,
    );
  }

  Future<void> importLut() async {
    _setBusy(true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['cube'],
      );
      if (file == null) return;
      final length = await file.length();
      if (length != null && length > 8 * 1024 * 1024) {
        throw const FormatException('LUT 文件超过 8 MB，请先精简文件。');
      }
      final source = utf8.decode(
        await file.readAsBytes(),
        allowMalformed: false,
      );
      final name = file.name.replaceFirst(
        RegExp(r'\.cube$', caseSensitive: false),
        '',
      );
      var importedLut = LutParser.parse(source, name: name);
      if (!kIsWeb) importedLut = await _storage.saveLut(importedLut);
      _luts.add(importedLut);
      await _storage.saveCustomLuts(_luts);
      notifyListeners();
      _setNotice('LUT“${importedLut.name}”已导入');
    } catch (error) {
      _setNotice('LUT 导入失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> deleteLut(String id) async {
    final lut = _luts.firstWhere((item) => item.id == id);
    await _storage.deleteLut(lut);
    _luts.removeWhere((item) => item.id == id);
    if (_adjustments.lutId == id) {
      updateAdjustments(_adjustments.copyWith(clearLut: true));
    }
    await _storage.saveCustomLuts(_luts);
    notifyListeners();
  }

  Future<void> exportAdjustmentsAsLut(String name) async {
    final cleanName = name.trim().isEmpty ? 'FrameOne Look' : name.trim();
    var lut = ImageEngine.adjustmentsToLut(
      processingAdjustments,
      cleanName,
      sourceLut: _luts
          .where((item) => item.id == _adjustments.lutId)
          .firstOrNull,
    );
    if (!kIsWeb) lut = await _storage.saveLut(lut);
    _luts.add(lut);
    await _storage.saveCustomLuts(_luts);
    notifyListeners();
    _setNotice('已生成 17³ LUT“$cleanName”');
  }

  Future<Uint8List?> exportCurrentPhoto({String? extension}) async {
    final photo = currentPhoto;
    if (photo == null) return null;
    _setBusy(true);
    try {
      final bytes = await _storage.readBytes(photo);
      final maxDimension = _settings.exportMaxDimension == 0
          ? 30000
          : _settings.exportMaxDimension;
      final request = RenderRequest(
        bytes: bytes,
        adjustments: processingAdjustments,
        lut: _luts.where((lut) => lut.id == _adjustments.lutId).firstOrNull,
        maxDimension: maxDimension,
      );
      final ext = extension ?? 'jpg';
      final output = ext == 'png'
          ? (await ImageEngine.render(request)).bytes
          : await ImageEngine.exportJpeg(
              request,
              quality: _settings.exportQuality,
            );
      final baseName = photo.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      final path = await FilePicker.saveFile(
        dialogTitle: '导出照片',
        fileName: '$baseName-FrameOne.$ext',
        bytes: output,
      );
      if (path != null) _setNotice('照片已导出');
      return output;
    } catch (error) {
      _setNotice('导出失败：$error');
      return null;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> importPlugin() async {
    _setBusy(true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['fplugin', 'json'],
      );
      if (file == null) return;
      final manifest = parsePluginManifest(
        utf8.decode(await file.readAsBytes()),
      );
      if (plugins.any((plugin) => plugin.id == manifest.id)) {
        throw const FormatException('已存在同 ID 的插件，请先移除旧版本。');
      }
      if (plugins.any((plugin) => plugin.operation == manifest.operation)) {
        throw const FormatException('该像素操作已有插件。V1.0 同一操作只能由一个插件提供参数。');
      }
      if (_importedPlugins.length >= 16) {
        throw const FormatException('最多导入 16 个第三方插件。');
      }
      _importedPlugins.add(manifest);
      await _persistPlugins();
      notifyListeners();
      _setNotice('插件“${manifest.name}”已安装');
    } catch (error) {
      _setNotice('插件安装失败：$error');
    } finally {
      _setBusy(false);
    }
  }

  Future<void> togglePlugin(String id, bool enabled) async {
    final index = _importedPlugins.indexWhere((plugin) => plugin.id == id);
    if (index < 0) return;
    _importedPlugins[index] = _importedPlugins[index].copyWith(
      enabled: enabled,
    );
    await _persistPlugins();
    notifyListeners();
  }

  Future<void> deletePlugin(String id) async {
    _importedPlugins.removeWhere((plugin) => plugin.id == id);
    await _persistPlugins();
    notifyListeners();
  }

  Future<void> _persistPlugins() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'frameone.plugins',
      jsonEncode(_importedPlugins.map((plugin) => plugin.toJson()).toList()),
    );
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }
}
