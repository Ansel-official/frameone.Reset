import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.accent = 0xffd9f99d,
    this.exportQuality = 95,
    this.exportMaxDimension = 0,
    this.showGrid = false,
    this.showHistogram = true,
    this.librarySize = 220,
    this.confirmDelete = true,
  });

  final ThemeMode themeMode;
  final int accent;
  final int exportQuality;
  final int exportMaxDimension;
  final bool showGrid;
  final bool showHistogram;
  final double librarySize;
  final bool confirmDelete;

  AppSettings copyWith({
    ThemeMode? themeMode,
    int? accent,
    int? exportQuality,
    int? exportMaxDimension,
    bool? showGrid,
    bool? showHistogram,
    double? librarySize,
    bool? confirmDelete,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    accent: accent ?? this.accent,
    exportQuality: exportQuality ?? this.exportQuality,
    exportMaxDimension: exportMaxDimension ?? this.exportMaxDimension,
    showGrid: showGrid ?? this.showGrid,
    showHistogram: showHistogram ?? this.showHistogram,
    librarySize: librarySize ?? this.librarySize,
    confirmDelete: confirmDelete ?? this.confirmDelete,
  );

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'accent': accent,
    'exportQuality': exportQuality,
    'exportMaxDimension': exportMaxDimension,
    'showGrid': showGrid,
    'showHistogram': showHistogram,
    'librarySize': librarySize,
    'confirmDelete': confirmDelete,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: ThemeMode.values.firstWhere(
      (value) => value.name == json['themeMode'],
      orElse: () => ThemeMode.system,
    ),
    accent: (json['accent'] as num?)?.toInt() ?? 0xffd9f99d,
    exportQuality: (json['exportQuality'] as num?)?.toInt() ?? 95,
    exportMaxDimension: (json['exportMaxDimension'] as num?)?.toInt() ?? 0,
    showGrid: json['showGrid'] as bool? ?? false,
    showHistogram: json['showHistogram'] as bool? ?? true,
    librarySize: (json['librarySize'] as num?)?.toDouble() ?? 220,
    confirmDelete: json['confirmDelete'] as bool? ?? true,
  );

  static Future<AppSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString('frameone.settings');
    if (raw == null) return const AppSettings();
    return AppSettings.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> save() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('frameone.settings', jsonEncode(toJson()));
  }
}
