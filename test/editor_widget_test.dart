import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frameone/screens/editor_screen.dart';
import 'package:frameone/state/app_state.dart';
import 'package:frameone/theme.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settleEditor(WidgetTester tester) async {
  for (var index = 0; index < 12; index++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'frameone_editor_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => temporaryDirectory.path,
        );
    final image = img.Image(width: 48, height: 32);
    for (final pixel in image) {
      pixel
        ..r = 70
        ..g = 120
        ..b = 170;
    }
    state = AppState();
    await state.initialize();
    await state.addCapturedPhoto(img.encodePng(image), 'editor-test.png');
  });

  tearDown(() async {
    state.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    await temporaryDirectory.delete(recursive: true);
  });

  testWidgets(
    'mobile editor supports exposure, three-axis tools, plugins and export dialog',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: FrameOneTheme.dark(const Color(0xffd9f99d)),
            home: const EditorScreen(),
          ),
        ),
      );
      await settleEditor(tester);
      expect(find.text('editor-test.png'), findsOneWidget);
      expect(find.text('曝光'), findsOneWidget);

      await tester.drag(find.byType(Slider).first, const Offset(60, 0));
      await settleEditor(tester);
      expect(state.adjustments.exposure, greaterThan(0));

      await tester.tap(find.text('机位').last);
      await settleEditor(tester);
      expect(find.text('水平 / Yaw'), findsOneWidget);
      expect(find.text('俯仰 / Pitch'), findsOneWidget);
      expect(find.text('横滚 / Roll'), findsOneWidget);

      final toolStrip = find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      );
      await tester.drag(toolStrip, const Offset(-280, 0));
      await settleEditor(tester);
      await tester.tap(find.text('插件').last);
      await settleEditor(tester);
      await tester.tap(find.byType(Switch).first);
      await settleEditor(tester);
      expect(state.adjustments.pluginSettings, contains('grain'));

      await tester.tap(find.text('LUT').last);
      await settleEditor(tester);
      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await settleEditor(tester);
      await tester.tap(find.textContaining('暖阳').last);
      await settleEditor(tester);
      expect(state.adjustments.lutId, 'lut-warm');
      expect(state.currentPhoto!.adjustments.lutId, 'lut-warm');

      await tester.tap(find.text('导出'));
      await settleEditor(tester);
      expect(find.text('导出照片'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await settleEditor(tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop editor keeps controls and preview in a stable layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: FrameOneTheme.dark(const Color(0xffd9f99d)),
          home: const EditorScreen(),
        ),
      ),
    );
    await settleEditor(tester);
    expect(find.text('光线'), findsNWidgets(2));
    expect(find.text('颜色'), findsOneWidget);
    expect(find.text('裁剪'), findsOneWidget);
    expect(find.text('LUT'), findsOneWidget);
    expect(find.text('曝光'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
