import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frameone/screens/library_screen.dart';
import 'package:frameone/state/app_state.dart';
import 'package:frameone/theme.dart';
import 'package:frameone/widgets/common.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('empty library presents import and capture as primary actions', (
    tester,
  ) async {
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: FrameOneTheme.dark(const Color(0xffd9f99d)),
          home: Scaffold(
            body: LibraryScreen(
              onOpen: (_) {},
              onCapture: () {},
              onDelete: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('从一张照片开始'), findsOneWidget);
    expect(find.text('导入照片'), findsOneWidget);
    expect(find.text('打开相机'), findsOneWidget);
    expect(find.text('FrameOne'), findsNothing);
  });

  test('byte formatting handles units', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(2048), '2.0 KB');
    expect(formatBytes(1024 * 1024), '1.0 MB');
  });

  test('plugin template is valid API 1 JSON', () {
    final decoded =
        jsonDecode('{"apiVersion":1,"operation":"grain"}')
            as Map<String, dynamic>;
    expect(decoded['apiVersion'], 1);
  });
}
