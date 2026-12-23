// ignore_for_file: invalid_use_of_visible_for_testing_member
// 빌드 없이 화면을 이미지로 뽑는다: flutter test tool/screens.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/main.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flower_market/models/samples.dart';
import 'package:flower_market/screens/composer_screen.dart';
import 'package:flower_market/screens/order_sheet_screen.dart';
import 'package:flower_market/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _root = ValueKey('shot');

Future<void> _fonts() async {
  final loader = FontLoader('Pretendard');
  for (final w in ['Regular', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/Pretendard-$w.otf'));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _shoot(
  WidgetTester tester,
  String name,
  Widget app, {
  Future<void> Function()? before,
}) async {
  tester.view.physicalSize = const Size(412 * 2, 892 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(key: _root, child: app));
  Future<void> settle() async {
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
  }

  await settle();
  if (before != null) {
    await before();
    await settle();
  }
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(_root))
        .toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('design/screens/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildTheme(),
  home: home,
);

void main() {
  late DesignStore store;
  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues({});
    store = await DesignStore.open();
  });

  testWidgets('작업대', (t) => _shoot(t, 'home', FlowerMarketApp(store: store)));

  for (final (i, wrap) in wrapStyles.indexed) {
    testWidgets('만들기 ${wrap.id}', (t) async {
      final bouquet = buildSample(samples[(i + 1) % samples.length])
        ..setWrap(wrap)
        ..setRibbon(ribbonStyles.firstWhere((r) => r.id == wrap.ribbonId));
      await _shoot(
        t,
        'composer_${wrap.id}',
        _app(ComposerScreen(store: store, initial: bouquet.toJson())),
        before: () async {
          final tab = ['꽃', '포장지', '리본', '소재', '크기', '꽃'][i];
          await t.tap(find.text(tab));
        },
      );
    });
  }

  testWidgets('가득 채운 꽃다발', (t) async {
    final bouquet = Bouquet()
      ..setSize(BouquetSize.large)
      ..setWrap(wrapStyles[3]);
    flowers.forEach(bouquet.add);
    await _shoot(
      t,
      'composer_full',
      _app(ComposerScreen(store: store, initial: bouquet.toJson())),
    );
  });

  testWidgets(
    '빈 꽃다발',
    (t) => _shoot(t, 'composer_empty', _app(ComposerScreen(store: store))),
  );

  testWidgets(
    '주문서',
    (t) => _shoot(
      t,
      'order',
      _app(OrderSheetScreen(bouquet: buildSample(samples[2]))),
    ),
  );

  testWidgets('저장한 작업대', (t) async {
    for (final (i, s) in samples.indexed) {
      final b = buildSample(s)..setWrap(wrapStyles[3 + i]);
      await store.save(Design.create(['엄마 생신', '프러포즈', '개업 축하'][i], b));
    }
    await _shoot(t, 'home_saved', FlowerMarketApp(store: store));
  });
}
