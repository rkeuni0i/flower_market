import 'dart:convert';

import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/data/market_store.dart';
import 'package:flower_market/main.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flower_market/models/gift.dart';
import 'package:flower_market/models/market.dart';
import 'package:flower_market/models/samples.dart';
import 'package:flower_market/screens/composer_screen.dart';
import 'package:flower_market/screens/gift_screen.dart';
import 'package:flower_market/screens/order_sheet_screen.dart';
import 'package:flower_market/screens/owner_screen.dart';
import 'package:flower_market/screens/shops_screen.dart';
import 'package:flower_market/widgets/map_link.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1×1 PNG
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_pixel);
}

void main() {
  late DesignStore store;
  late MarketStore market;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await DesignStore.open();
    market = await MarketStore.open(clock: () => DateTime(2026, 12, 23, 10));
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(390, 844);
    view.devicePixelRatio = 1;
  });
  tearDown(() {
    final dispatcher = TestWidgetsFlutterBinding.instance.platformDispatcher;
    dispatcher.views.first.reset();
    dispatcher.clearAllTestValues();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      FlowerMarketApp(key: UniqueKey(), store: store, market: market),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> answerName(WidgetTester tester, String name) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      name,
    );
    await tester.pump();
    await tap(
      tester,
      find.descendant(of: find.byType(AlertDialog), matching: find.text('저장')),
    );
  }

  testWidgets('추천 초안을 열어 저장하고 둘러보기에 올린다', (tester) async {
    await pumpApp(tester);
    await tap(tester, find.text('추천받기'));
    expect(find.text('초안 3개'), findsOneWidget);
    await tap(tester, find.text('분홍 오후'));
    expect(find.textContaining('예산에서'), findsOneWidget);
    await tap(tester, find.text('완성'));
    await tap(tester, find.text('둘러보기에 올리기'));
    await answerName(tester, '친구 생일');
    expect(find.text('꽃다발 올리기'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(CheckboxListTile),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, find.widgetWithText(FilledButton, '올리기'));
    await answerName(tester, '가온');
    expect(find.text('둘러보기에 올렸어요'), findsOneWidget);
    expect(market.posts.first.title, '친구 생일');
    expect(market.posts.first.author, '가온');
  });

  testWidgets('둘러보기에서 걸러 보고, 댓글을 쓰고, 신고한다', (tester) async {
    await pumpApp(tester);
    await tap(tester, find.text('둘러보기'));
    await tap(tester, find.widgetWithText(ChoiceChip, '생일'));
    expect(find.text('셔벗 같은 분홍'), findsOneWidget);
    expect(find.text('새벽 두 시'), findsNothing);
    await tap(tester, find.byTooltip('셔벗 같은 분홍 좋아요'));
    expect(find.text('25'), findsOneWidget);
    await tap(tester, find.text('셔벗 같은 분홍'));
    await tester.scrollUntilVisible(
      find.byType(TextField),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField), '예뻐요');
    await tap(tester, find.byTooltip('댓글 보내기'));
    await answerName(tester, '가온');
    expect(market.posts.first.comments.last.text, '예뻐요');
    await tap(tester, find.byTooltip('글 메뉴'));
    await tap(tester, find.text('신고하기'));
    await tap(tester, find.text('광고나 도배예요'));
    expect(find.text('셔벗 같은 분홍'), findsNothing);
    expect(find.text('조건에 맞는 꽃다발이 아직 없어요.'), findsOneWidget);
  });

  testWidgets('꽃집에 맡기고, 사장님이 완성 사진을 보내고, 후기를 쓴다', (tester) async {
    await market.setNickname('가온');
    await pumpApp(tester);
    await tester.scrollUntilVisible(
      find.text('바람결'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.text('바람결'));
    await tap(tester, find.text('완성'));
    await tap(tester, find.text('꽃집에 맡기기'));
    await tap(tester, find.widgetWithText(ChoiceChip, '서울'));
    await tester.scrollUntilVisible(
      find.textContaining('버터플라워'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.textContaining('버터플라워'));
    final submit = find.byType(FilledButton);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tap(tester, find.bySemanticsLabel('12월 24일 (목)'));
    await tap(tester, find.text('오후 3시'));
    await tester.scrollUntilVisible(
      find.byType(CheckboxListTile),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, submit);
    expect(find.text('접수 대기'), findsOneWidget);
    final id = market.myOrders.single.id;

    final texts = <String>[];
    final photos = <Uint8List>[];
    await tester.pumpWidget(
      MaterialApp(
        home: OwnerOrderScreen(
          market: market,
          orderId: id,
          pick: () async => _pixel,
          shareText: (text) async => texts.add(text),
          sharePhoto: (photo) async => photos.add(photo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> press(String label) async {
      await tester.scrollUntilVisible(find.text(label), 200);
      await tap(tester, find.text(label));
    }

    await press('주문 받고 제작 시작');
    await press('사진 넣고 완성');
    expect(market.order(id)!.status, OrderStatus.ready);
    // 보내기 전에는 아무것도 나가지 않는다.
    expect(texts, isEmpty);
    await tap(tester, find.text('톡 보내기'));
    expect(texts.single, contains('가온님, 주문하신 꽃다발이 완성됐어요!'));
    expect(texts.single, contains('12월 24일 (목) 오후 3시'));
    await press('완성 톡 보내기');
    expect(texts, hasLength(2));
    await press('완성 사진 보내기');
    expect(photos.single, _pixel);
    await press('손님이 찾아갔어요');
    expect(market.order(id)!.status, OrderStatus.done);

    await pumpApp(tester);
    // 내 정보에서도 주문을 열 수 있다.
    await tap(tester, find.text('내 정보'));
    await tap(tester, find.text('수령 완료'));
    expect(find.text('완성 사진'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tap(tester, find.text('꽃집'));
    await tap(tester, find.text('내 주문 1건 보기'));
    await tap(tester, find.text('수령 완료'));
    expect(find.text('완성 사진'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('후기 쓰기'), 200);
    await tap(tester, find.text('후기 쓰기'));
    await tap(tester, find.byTooltip('별 4개'));
    await tap(tester, find.text('남기기'));
    expect(market.order(id)!.review!.stars, 4);
  });

  testWidgets('공유 창이 없으면 완성 안내를 복사해 준다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final order = market
        .ordersFor(market.shops.first)
        .firstWhere((o) => o.status == OrderStatus.received);
    await market.accept(order.id);
    await tester.pumpWidget(
      MaterialApp(
        home: OwnerOrderScreen(
          market: market,
          orderId: order.id,
          shareText: (_) => throw Exception('공유 창 없음'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('사진 없이 완성'), 200);
    await tap(tester, find.text('사진 없이 완성'));
    await tap(tester, find.text('톡 보내기'));
    expect(copied, contains('${order.customer}님'));
    expect(find.textContaining('안내 글을 복사했어요'), findsOneWidget);
    expect(find.text('완성 사진 보내기'), findsNothing);
  });

  testWidgets('내 정보의 숫자를 누르면 각각 맞는 화면이 열린다', (tester) async {
    Future<void> order() async {
      final shop = market.shops[1];
      final id = await market.placeOrder(
        shop: shop,
        bouquet: Bouquet()..add(flowers.firstWhere((f) => f.id == 'calla')),
        pickup: DateTime(2026, 12, 24, 15),
        substitution: Substitution.sameTone,
        customer: '가온',
      );
      expect(id, isNotNull);
    }

    Future<void> back() async {
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }

    await market.setNickname('가온');
    await market.toggleLike(
      market.posts.firstWhere((p) => p.title == '새벽 두 시').id,
    );
    await order();
    await pumpApp(tester);
    await tap(tester, find.text('내 정보'));

    await tap(tester, find.bySemanticsLabel('주문 1개 보기'));
    expect(find.text('버터플라워 주문'), findsOneWidget);
    await back();

    await order();
    await tester.pumpAndSettle();
    await tap(tester, find.bySemanticsLabel('주문 2개 보기'));
    expect(find.widgetWithText(AppBar, '내 주문'), findsOneWidget);
    await tap(tester, find.text('접수 대기').first);
    expect(find.text('버터플라워 주문'), findsOneWidget);
    await back();
    await back();

    await tap(tester, find.bySemanticsLabel('좋아요 1개 보기'));
    expect(find.widgetWithText(AppBar, '좋아요한 꽃다발'), findsOneWidget);
    await tap(tester, find.text('새벽 두 시'));
    expect(find.text('9송이로 만들었어요'), findsOneWidget);
    await back();
    await back();

    await tap(tester, find.bySemanticsLabel('올린 글 0개 보기'));
    expect(find.widgetWithText(AppBar, '내가 올린 꽃다발'), findsOneWidget);
    await back();

    await tap(tester, find.bySemanticsLabel('꽃다발 0개 보기'));
    expect(find.text('작업대'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    // 이름을 바꾸는 창은 이름 줄에서만 열린다.
    await tap(tester, find.text('내 정보'));
    await tap(tester, find.text('바꾸기'));
    expect(find.text('닉네임 정하기'), findsOneWidget);
  });

  testWidgets('좋아요한 꽃다발이 내 정보에 모이고 눌러서 연다', (tester) async {
    await market.toggleLike(
      market.posts.firstWhere((p) => p.title == '새벽 두 시').id,
    );
    await pumpApp(tester);
    await tap(tester, find.text('내 정보'));
    await tap(tester, find.text('새벽 두 시'));
    expect(find.text('9송이로 만들었어요'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('9송이로 만들었어요'), findsNothing);
    expect(find.text('내가 올린 꽃다발'), findsOneWidget);
  });

  testWidgets('사장님이 할인을 끝내고 꽃을 목록에서 내린다', (tester) async {
    final shop = market.shops.first;
    expect(shop.deals, contains('gerbera'));
    await tester.pumpWidget(MaterialApp(home: OwnerScreen(market: market)));
    await tester.pumpAndSettle();
    await tap(tester, find.text('재고'));
    await tap(tester, find.byTooltip('거베라 할인, 내리기'));
    await tap(tester, find.text('할인 끝내기'));
    expect(market.shop(shop.id).deals, isNot(contains('gerbera')));
    await tap(tester, find.byTooltip('거베라 할인, 내리기'));
    await tap(tester, find.text('목록에서 내리기'));
    expect(market.shop(shop.id).stems, isNot(contains('gerbera')));
  });

  testWidgets('사장님이 정한 가격으로 주문서가 바뀐다', (tester) async {
    final shop = market.shops.first;
    await tester.pumpWidget(MaterialApp(home: OwnerScreen(market: market)));
    await tester.pumpAndSettle();
    await tap(tester, find.text('가격'));
    await tap(tester, find.bySemanticsLabel(RegExp('^칼라 예시 .*바꾸기')));
    await tester.enterText(find.byType(TextField), '1만2345');
    await tap(tester, find.text('저장'));
    expect(find.bySemanticsLabel('칼라 12,345원, 눌러서 바꾸기'), findsOneWidget);
    expect(market.shop(shop.id).prices, {'f:calla': 12345});

    final calla = flowers.firstWhere((f) => f.id == 'calla');
    final bouquet = Bouquet()
      ..add(calla)
      ..add(calla);
    expect(market.shop(shop.id).hasOwnPrices(bouquet), isFalse);
    for (final key in [
      wrapKey(bouquet.wrap),
      ribbonKey(bouquet.ribbon),
      laborKey(bouquet.size),
    ]) {
      await market.setPrice(market.shop(shop.id), key, 5000);
    }
    final now = market.shop(shop.id);
    await tester.pumpWidget(
      MaterialApp(
        home: OrderSheetScreen(bouquet: bouquet, shop: now),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('24,690원'), findsOneWidget);
    expect(find.text('39,690원'), findsOneWidget);
    expect(find.text('온실 뒤편 가격, 총 2송이'), findsOneWidget);
    expect(find.textContaining('예시 가격'), findsNothing);
  });

  testWidgets('사장님이 재고와 휴무를 바꾼다', (tester) async {
    await pumpApp(tester);
    await tap(tester, find.text('내 정보'));
    await tap(tester, find.text('사장님 화면 열기'));
    await tap(tester, find.text('재고'));
    await tap(tester, find.bySemanticsLabel(RegExp('^거베라 .*직접 적기')));
    await tester.enterText(find.byType(TextField), '0');
    await tap(tester, find.text('저장'));
    expect(market.shop('shop-1').stems['gerbera'], 0);
    expect(market.shop('shop-1').deals, isEmpty);
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('주름 오간자 있음'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(tester, find.bySemanticsLabel('주름 오간자 있음'));
    expect(market.shop('shop-1').materials['w:organza'], isFalse);
    await tap(tester, find.text('수요'));
    expect(find.text('들여올 꽃'), findsOneWidget);
    await tap(tester, find.text('설정'));
    await tap(tester, find.widgetWithText(FilterChip, '일'));
    expect(market.shop('shop-1').closedWeekdays, {1, 7});
  });

  testWidgets('꽃집 재료로 만들면 품절은 고를 수 없고 남은 만큼만 담긴다', (tester) async {
    await market.setStems(
      market.shop('shop-1'),
      flowers.firstWhere((f) => f.id == 'gerbera'),
      2,
    );
    await market.setMaterial(market.shop('shop-1'), 'w:frost', false);
    await tester.pumpWidget(
      MaterialApp(
        home: ComposerScreen(store: store, market: market, shopId: 'shop-1'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('온실 뒤편 재료 보는 중'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tap(tester, find.bySemanticsLabel('거베라 추가'));
    }
    expect(find.text('2/12송이, 예시 가격'), findsOneWidget);
    expect(find.text('0송이 남음'), findsOneWidget);
    // 팔지 않는 꽃은 아예 보이지 않는다.
    expect(find.bySemanticsLabel(RegExp('^금잔화')), findsNothing);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.text('포장지'));
    expect(find.bySemanticsLabel(RegExp('^버터 한지')), findsNothing);
    final soldOut = find.bySemanticsLabel('프로스트 필름 포장지, 품절');
    await tester.scrollUntilVisible(
      soldOut,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(soldOut);
    await tester.pumpAndSettle();
    await tap(tester, find.text('완성'));
    expect(find.text('온실 뒤편에 맡기기'), findsOneWidget);
  });

  testWidgets('지도에서 지역을 고르고 내 주변 꽃집을 찾는다', (tester) async {
    LatLng? here;
    await tester.pumpWidget(
      MaterialApp(
        home: ShopsScreen(
          store: store,
          market: market,
          locate: () async => here,
          tiles: _NoTiles(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('온실 뒤편'), findsWidgets);
    await tap(tester, find.text('서울 홍대, 연남, 망원'));
    await tester.enterText(find.byType(TextField), '부산 전포');
    await tester.pumpAndSettle();
    await tap(tester, find.text('부산 서면, 전포'));
    expect(find.text('부산 전포동'), findsOneWidget);

    // 위치를 허락하지 않으면 안내만 한다.
    await tap(tester, find.byTooltip('내 주변 꽃집 찾기'));
    expect(find.textContaining('위치를 알 수 없어요'), findsOneWidget);
    here = const LatLng(37.5450, 127.0560);
    await tap(tester, find.byTooltip('내 주변 꽃집 찾기'));
    expect(find.text('내 주변'), findsOneWidget);
    expect(find.textContaining('서울 성수동, '), findsOneWidget);
    // 근처에 없으면 가장 가까운 곳으로 옮긴다.
    here = const LatLng(37.75, 128.87);
    await tap(tester, find.byTooltip('내 주변 꽃집 찾기'));
    expect(find.textContaining('떨어진 곳을 보여 드려요'), findsOneWidget);
    await tap(tester, find.byType(PageView));
    expect(find.text('이 꽃집 재료로 만들기'), findsOneWidget);
  });

  testWidgets('카카오맵이면 실제 꽃집도 보이고, 안 열리면 다른 지도로 바꾼다', (tester) async {
    final sent = <Map<String, Object?>>[];
    late MapLink link;
    await tester.pumpWidget(
      MaterialApp(
        home: ShopsScreen(
          store: store,
          market: market,
          tiles: _NoTiles(),
          locate: () async => null,
          kakao: (l) {
            link = l
              ..attach((m) => sent.add(jsonDecode(m) as Map<String, Object?>));
            return const SizedBox.expand();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(sent.map((m) => m['type']), containsAll(['view', 'search']));

    link.receive(
      jsonEncode({
        'type': 'places',
        'items': [
          {
            'id': '7',
            'name': '진짜꽃집',
            'address': '서울 마포구 1',
            'phone': '02-000-0000',
            'url': 'http://place.map.kakao.com/7',
            'lat': 37.5586,
            'lng': 126.9171,
          },
        ],
      }),
    );
    await tester.pumpAndSettle();
    // 주문할 수 있는 예시 꽃집이 앞에 오고, 표시를 누르면 카드로 간다.
    expect(find.text('온실 뒤편'), findsOneWidget);
    link.receive(jsonEncode({'type': 'tap', 'id': 'kakao-7'}));
    await tester.pumpAndSettle();
    await tap(tester, find.text('진짜꽃집'));
    expect(find.text('전화하기 (02-000-0000)'), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(sent.last, {'type': 'touch', 'on': true});

    link.receive(
      jsonEncode({'type': 'idle', 'lat': 37.5, 'lng': 127.0, 'hand': true}),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('이 지역에서 찾기'));
    expect(sent.last, {'type': 'search', 'lat': 37.5, 'lng': 127.0});

    link.receive(jsonEncode({'type': 'error'}));
    await tester.pumpAndSettle();
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('선물 링크로 열면 선물이 먼저 보이고, 닫으면 만들던 꽃다발로 이어진다', (tester) async {
    final bouquet = buildSample(samples.first);
    await store.saveDraft(null, bouquet);
    final gift = Gift(
      bouquet: bouquet.toJson(),
      to: '엄마',
      from: '딸',
      message: '생신 축하해요',
    );
    tester.platformDispatcher.defaultRouteNameTestValue = gift.link
        .split('#')
        .last;
    await pumpApp(tester);
    expect(find.text('엄마에게'), findsOneWidget);
    expect(find.text('생신 축하해요'), findsOneWidget);
    await tap(tester, find.text('나도 꽃다발 만들기'));
    expect(find.text('9/12송이, 예시 가격'), findsOneWidget);
  });

  testWidgets('망가진 선물 링크는 안내한다', (tester) async {
    tester.platformDispatcher.defaultRouteNameTestValue = '/gift/abc';
    await pumpApp(tester);
    expect(find.textContaining('선물 링크를 열 수 없어요'), findsOneWidget);
  });

  testWidgets('적은 메시지가 공유하는 링크에 담긴다', (tester) async {
    String? shared;
    await tester.pumpWidget(
      MaterialApp(
        home: GiftFormScreen(
          bouquet: buildSample(samples.first).toJson(),
          share: (link) async => shared = link,
        ),
      ),
    );
    await tester.enterText(find.widgetWithText(TextField, '받는 사람 (선택)'), '민지');
    await tap(tester, find.text('링크 보내기'));
    expect(Gift.decode(shared!.split(Gift.route).last)!.to, '민지');
  });

  testWidgets('카카오톡으로 바로 보내고, 열지 못하면 링크를 복사해 준다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final sent = <(String, String)>[];
    var broken = false;
    await tester.pumpWidget(
      MaterialApp(
        home: GiftFormScreen(
          bouquet: buildSample(samples.first).toJson(),
          share: (_) => throw Exception('공유 창 없음'),
          talk: (title, link) async =>
              broken ? throw Exception('카카오톡 없음') : sent.add((title, link)),
        ),
      ),
    );
    await tester.enterText(find.widgetWithText(TextField, '보내는 사람 (선택)'), '민지');
    await tap(tester, find.text('카카오톡으로 보내기'));
    final (title, link) = sent.single;
    expect(title, '민지님이 꽃다발을 보냈어요');
    expect(Gift.decode(link.split(Gift.route).last)!.from, '민지');
    expect(copied, isNull);

    broken = true;
    await tap(tester, find.text('카카오톡으로 보내기'));
    expect(copied, link);
    expect(find.textContaining('카카오톡을 열지 못했어요'), findsOneWidget);

    // 버튼을 가린 안내가 사라질 때까지 기다린다.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    copied = null;
    await tester.scrollUntilVisible(
      find.text('다른 앱으로 보내기'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.text('다른 앱으로 보내기'));
    expect(copied, link);
  });

  testWidgets('작은 화면과 큰 글자에서도 모든 메뉴가 넘치지 않는다', (tester) async {
    await market.setNickname('가온');
    await store.save(Design.create('생일', buildSample(samples.first)));
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(740, 360), 1.0),
      (const Size(360, 720), 2.0),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await pumpApp(tester);
      for (final icon in [
        Icons.grid_view_outlined,
        Icons.place_outlined,
        Icons.person_outline,
      ]) {
        await tester.tap(find.byIcon(icon).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size $scale $icon');
      }
      for (final page in <Widget>[
        OwnerScreen(market: market),
        OwnerOrderScreen(market: market, orderId: 'sample-o1'),
        GiftScreen(
          gift: Gift(bouquet: buildSample(samples.first).toJson(), to: '엄마'),
        ),
      ]) {
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: page));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size $scale $page');
      }
    }
  });
}
