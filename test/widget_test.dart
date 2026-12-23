import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/data/market_store.dart';
import 'package:flower_market/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    FlowerMarketApp(
      store: await DesignStore.open(),
      market: await MarketStore.open(),
    ),
  );
  await tester.ensureVisible(find.text('새 꽃다발'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('새 꽃다발'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(360, 720);
    view.devicePixelRatio = 1;
  });
  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.reset();
  });

  testWidgets('꽃을 추가하고 골라서 뺄 수 있다', (tester) async {
    await pumpApp(tester);
    expect(find.text('0/12송이, 예상 가격'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('거베라 추가'));
    await tester.pumpAndSettle();
    expect(find.text('1/12송이, 예상 가격'), findsOneWidget);
    expect(find.text('22,000원'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('거베라'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('이 꽃 빼기'));
    await tester.pumpAndSettle();
    expect(find.text('0/12송이, 예상 가격'), findsOneWidget);
  });

  testWidgets('꽃을 끌면 위치가 바뀐다', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('거베라 추가'));
    await tester.pumpAndSettle();
    final rose = find.bySemanticsLabel('거베라');
    final before = tester.getCenter(rose);
    await tester.drag(rose, const Offset(50, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(rose).dx, greaterThan(before.dx + 20));
  });

  testWidgets('최대 송이 수를 넘기면 안내한다', (tester) async {
    await pumpApp(tester);
    for (var i = 0; i < 13; i++) {
      await tester.tap(find.bySemanticsLabel('거베라 추가'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('보통 크기에는 12송이까지 들어가요'), findsOneWidget);
  });

  testWidgets('포장지와 리본을 바꾸면 가격과 상태 표시줄 색이 따라온다', (tester) async {
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await pumpApp(tester);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
    await tap(find.bySemanticsLabel('거베라 추가'));
    await tap(find.text('포장지'));
    await tap(find.bySemanticsLabel('무광 블랙 포장지'));
    expect(find.text('18,000원'), findsOneWidget);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    await tap(find.text('리본'));
    await tap(find.bySemanticsLabel('화이트 시폰 리본'));
    expect(find.text('19,000원'), findsOneWidget);
  });

  testWidgets('작은 화면, 가로 화면, 큰 글자에서도 넘치지 않는다', (tester) async {
    final view = tester.view;
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(740, 360), 1.0),
      (const Size(360, 720), 2.0),
    ]) {
      view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester);
      await tester.tap(find.bySemanticsLabel('거베라 추가'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size $scale');
    }
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}
