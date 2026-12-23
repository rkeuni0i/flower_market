import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/data/market_store.dart';
import 'package:flower_market/main.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flower_market/screens/order_sheet_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(360, 720);
    view.devicePixelRatio = 1;
  });
  tearDown(
    () => TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
        .reset(),
  );

  Future<DesignStore> pumpApp(WidgetTester tester) async {
    final store = await DesignStore.open();
    await tester.pumpWidget(
      FlowerMarketApp(
        key: UniqueKey(),
        store: store,
        market: await MarketStore.open(),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Future<DesignStore> startNew(WidgetTester tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('새 꽃다발'));
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // 작은 화면에서는 떠 있는 메뉴 아래로 내려간 카드가 있다.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> saveAs(WidgetTester tester, String name) async {
    await tap(tester, find.widgetWithText(TextButton, '저장'));
    await tester.enterText(find.byType(TextField), name);
    await tester.pump();
    await tap(
      tester,
      find.descendant(of: find.byType(AlertDialog), matching: find.text('저장')),
    );
  }

  testWidgets('저장하고, 작업대에서 다시 연다', (tester) async {
    final store = await startNew(tester);
    await tap(tester, find.bySemanticsLabel('거베라 추가'));
    await saveAs(tester, '엄마 생신');
    expect(find.text('엄마 생신'), findsOneWidget);

    // 이미 이름이 있으면 묻지 않고 덮어쓴다.
    await tap(tester, find.bySemanticsLabel('칼라 추가'));
    await tap(tester, find.widgetWithText(TextButton, '저장'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(store.designs, hasLength(1));

    await tap(tester, find.text('닫기'));
    expect(find.text('작업대', skipOffstage: false), findsOneWidget);
    await tap(tester, find.text('엄마 생신'));
    expect(find.text('2/12송이, 예상 가격'), findsOneWidget);
  });

  testWidgets('저장 안내가 떠 있어도 바로 주문서를 만들 수 있다', (tester) async {
    await startNew(tester);
    await tap(tester, find.bySemanticsLabel('거베라 추가'));
    await saveAs(tester, '생일');
    expect(find.text('‘생일’ 저장했어요'), findsOneWidget);
    await tap(tester, find.text('완성'));
    await tap(tester, find.text('주문서 만들기'));
    expect(find.text('이미지로 공유'), findsOneWidget);
  });

  testWidgets('저장하지 않은 내용은 확인을 받고 버린다', (tester) async {
    final store = await startNew(tester);
    await tap(tester, find.bySemanticsLabel('거베라 추가'));
    await tap(tester, find.text('닫기'));
    await tap(tester, find.text('계속 만들기'));
    expect(find.text('1/12송이, 예상 가격'), findsOneWidget);

    // 시스템 뒤로 가기도 똑같이 묻는다.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, find.text('저장 안 함'));
    expect(find.text('작업대', skipOffstage: false), findsOneWidget);
    expect(store.draft, isNull);
  });

  testWidgets('예시를 보기만 했다면 묻지 않고 닫는다', (tester) async {
    await pumpApp(tester);
    await tap(tester, find.text('바람결'));
    expect(find.text('9/12송이, 예상 가격'), findsOneWidget);
    await tap(tester, find.text('닫기'));
    expect(find.text('작업대', skipOffstage: false), findsOneWidget);
  });

  testWidgets('이름 바꾸기, 복제, 삭제와 되돌리기', (tester) async {
    final store = await startNew(tester);
    await tap(tester, find.bySemanticsLabel('거베라 추가'));
    await saveAs(tester, '원본');
    await tap(tester, find.text('닫기'));
    // 저장 안내가 사라진 뒤에 확인한다.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tap(tester, find.byTooltip('원본 메뉴'));
    await tap(tester, find.text('복제'));
    expect(find.text('원본 사본'), findsOneWidget);

    await tap(tester, find.byTooltip('원본 사본 메뉴'));
    await tap(tester, find.text('이름 바꾸기'));
    await tester.enterText(find.byType(TextField), '새 이름');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('새 이름'), findsOneWidget);

    await tap(tester, find.byTooltip('원본 메뉴'));
    await tap(tester, find.text('삭제'));
    expect(store.designs.map((d) => d.name), ['새 이름']);
    await tap(tester, find.text('되돌리기'));
    expect(store.designs, hasLength(2));
  });

  testWidgets('앱을 떠났다가 다시 켜도 만들던 꽃다발이 남는다', (tester) async {
    await startNew(tester);
    await tap(tester, find.bySemanticsLabel('거베라 추가'));
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await pumpApp(tester);
    expect(find.text('1/12송이, 예상 가격'), findsOneWidget);
  });

  testWidgets('편집하다가 갑자기 꺼져도 만들던 꽃다발이 남는다', (tester) async {
    await startNew(tester);
    await tap(tester, find.bySemanticsLabel('거베라 추가'));
    await tester.pump(const Duration(seconds: 1));
    await pumpApp(tester);
    expect(find.text('1/12송이, 예상 가격'), findsOneWidget);
  });

  testWidgets('주문서를 1080px 너비 PNG로 공유한다', (tester) async {
    final bouquet = Bouquet();
    for (final f in flowers) {
      bouquet.add(f);
    }
    Uint8List? shared;
    await tester.pumpWidget(
      MaterialApp(
        home: OrderSheetScreen(
          bouquet: bouquet,
          share: (png) async => shared = png,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '12월 24일');
    await tester.pumpAndSettle();
    expect(find.text('받는 날'), findsOneWidget);
    expect(find.text('요청 사항'), findsNothing);

    await tester.runAsync(() async {
      await tester.tap(find.text('이미지로 공유'));
      for (var i = 0; i < 100 && shared == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      final codec = await ui.instantiateImageCodec(shared!);
      final image = (await codec.getNextFrame()).image;
      expect(image.width, 1080);
      expect(image.height, greaterThan(1080));
    });
    await tester.pumpAndSettle();
    expect(find.text('이미지로 공유'), findsOneWidget);
  });

  testWidgets('공유에 실패하면 알려 준다', (tester) async {
    final bouquet = Bouquet()..add(flowers.first);
    await tester.pumpWidget(
      MaterialApp(
        home: OrderSheetScreen(
          bouquet: bouquet,
          share: (_) async => throw Exception('x'),
        ),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('이미지로 공유'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('공유하지 못했어요'), findsOneWidget);
  });
}
