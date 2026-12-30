// ignore_for_file: invalid_use_of_visible_for_testing_member
// 빌드 없이 화면을 이미지로 뽑는다: flutter test tool/screens.dart
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flower_market/data/account.dart';
import 'package:flower_market/data/design_store.dart';
import 'package:flower_market/data/market_store.dart';
import 'package:flower_market/data/server.dart';
import 'package:flower_market/main.dart';
import 'package:flower_market/models/bouquet.dart';
import 'package:flower_market/models/catalog.dart';
import 'package:flower_market/models/gift.dart';
import 'package:flower_market/models/samples.dart';
import 'package:flower_market/screens/composer_screen.dart';
import 'package:flower_market/screens/explore_screen.dart';
import 'package:flower_market/screens/gift_screen.dart';
import 'package:flower_market/screens/order_form_screen.dart';
import 'package:flower_market/screens/order_sheet_screen.dart';
import 'package:flower_market/screens/owner_screen.dart';
import 'package:flower_market/screens/post_screen.dart';
import 'package:flower_market/screens/profile_screen.dart';
import 'package:flower_market/screens/publish_screen.dart';
import 'package:flower_market/screens/recommend_screen.dart';
import 'package:flower_market/screens/shop_screen.dart';
import 'package:flower_market/screens/shops_screen.dart';
import 'package:flower_market/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _root = ValueKey('shot');

/// 로그인 여부만 흉내 낸다.
class _StillServer implements Server {
  _StillServer(this.userId);
  @override
  final String? userId;
  @override
  Stream<String?> get users => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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
  debugDisableShadows = false;
  if (name == 'shops') await tester.runAsync(_loadTiles);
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
  debugDisableShadows = true;
}

/// 지도 그림은 화면을 띄우기 전에 읽어 둔다. 화면을 띄운 뒤에 읽기 시작하면
/// 테스트의 멈춘 시간 안에서 끝나지 않는다.
Future<void> _loadTiles() async {
  final folder = Directory(['build', 'tiles'].join(Platform.pathSeparator));
  if (!folder.existsSync()) return;
  await Future.wait([
    for (final f in folder.listSync().whereType<File>())
      () {
        final done = Completer<void>();
        FileImage(f)
            .resolve(ImageConfiguration.empty)
            .addListener(
              ImageStreamListener(
                (_, _) => done.isCompleted ? null : done.complete(),
                onError: (_, _) => done.isCompleted ? null : done.complete(),
              ),
            );
        return done.future;
      }(),
  ]);
}

/// 미리 받아 둔 지도 그림. 없으면 빈칸으로 둔다.
class _SavedTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates c, TileLayer options) {
    final file = File(
      [
        'build',
        'tiles',
        '${c.z}_${c.x}_${c.y}.png',
      ].join(Platform.pathSeparator),
    );
    return file.existsSync()
        ? FileImage(file)
        : const AssetImage('assets/flowers/rose.webp');
  }
}

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildTheme(),
  home: home,
);

void main() {
  late DesignStore store;
  late MarketStore market;
  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues({});
    store = await DesignStore.open();
    market = await MarketStore.open();
  });

  testWidgets(
    '작업대',
    (t) => _shoot(t, 'home', FlowerMarketApp(store: store, market: market)),
  );

  testWidgets(
    'home_season',
    (t) => _shoot(
      t,
      'home_season',
      FlowerMarketApp(store: store, market: market),
      before: () => t.drag(find.text('작업대'), const Offset(0, -900)),
    ),
  );

  for (final (i, wrap) in wrapStyles.indexed) {
    testWidgets('만들기 ${wrap.id}', (t) async {
      final bouquet = buildSample(samples[(i + 1) % samples.length])
        ..setWrap(wrap)
        ..setRibbon(ribbonStyles.firstWhere((r) => r.id == wrap.ribbonId));
      await _shoot(
        t,
        'composer_${wrap.id}',
        _app(
          ComposerScreen(
            store: store,
            market: market,
            initial: bouquet.toJson(),
          ),
        ),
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
      _app(
        ComposerScreen(store: store, market: market, initial: bouquet.toJson()),
      ),
    );
  });

  testWidgets(
    '빈 꽃다발',
    (t) => _shoot(
      t,
      'composer_empty',
      _app(ComposerScreen(store: store, market: market)),
    ),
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
    await _shoot(
      t,
      'home_saved',
      FlowerMarketApp(store: store, market: market),
    );
  });

  for (final name in ['owner_ready_ask', 'owner_ready']) {
    testWidgets(name, (t) async {
      await market.accept('sample-o1');
      await _shoot(
        t,
        name,
        _app(OwnerOrderScreen(market: market, orderId: 'sample-o1')),
        before: () async {
          final finish = find.text('사진 없이 완성');
          await t.scrollUntilVisible(finish, 200);
          await t.tap(finish);
          await t.pumpAndSettle();
          if (name == 'owner_ready') {
            await t.tap(find.text('나중에'));
            await t.pumpAndSettle();
            await t.drag(find.byType(ListView), const Offset(0, -900));
          }
        },
      );
    });
  }

  for (final (name, user) in [('login', null), ('logged_in', 'a')]) {
    testWidgets(name, (t) async {
      final account = await Account.open(_StillServer(user), store, market);
      addTearDown(account.dispose);
      await _shoot(
        t,
        name,
        _app(
          ProfileScreen(
            store: store,
            market: market,
            account: account,
            onDesigns: () {},
          ),
        ),
      );
    });
  }

  Widget screen(String name) => switch (name) {
    'explore' => ExploreScreen(store: store, market: market),
    'post' => PostScreen(store: store, market: market, postId: 'sample-2'),
    'publish' => PublishScreen(store: store, market: market),
    'recommend' => RecommendScreen(store: store, market: market),
    'shops' => ShopsScreen(store: store, market: market, tiles: _SavedTiles()),
    'shop' => ShopScreen(store: store, market: market, shopId: 'shop-2'),
    'shop_pick' => ShopPickScreen(
      market: market,
      bouquet: buildSample(samples[0]),
    ),
    'order_form' => OrderFormScreen(
      market: market,
      shopId: 'shop-1',
      bouquet: buildSample(samples[1]),
    ),
    'owner' ||
    'owner_stock' ||
    'owner_price' ||
    'owner_demand' => OwnerScreen(market: market),
    'owner_order' => OwnerOrderScreen(market: market, orderId: 'sample-o1'),
    'gift_form' => GiftFormScreen(
      bouquet: buildSample(samples[0]).toJson(),
      talk: (_, _) async {},
    ),
    'gift' => GiftScreen(
      gift: Gift(
        bouquet: buildSample(samples[0]).toJson(),
        to: '엄마',
        from: '딸',
        message: '생신 축하해요. 늘 고마워요!',
      ),
    ),
    _ => ProfileScreen(store: store, market: market, onDesigns: () {}),
  };
  for (final name in [
    'explore', 'post', 'publish', 'recommend', 'shops', 'shop', //
    'shop_pick',
    'order_form',
    'owner',
    'owner_stock',
    'owner_price',
    'owner_demand',
    'owner_order', 'gift_form', 'gift', 'profile',
  ]) {
    testWidgets(name, (t) async {
      await store.save(Design.create('엄마 생신', buildSample(samples[0])));
      await store.save(Design.create('프러포즈', buildSample(samples[2])));
      final tab = {
        'owner_stock': '재고',
        'owner_price': '가격',
        'owner_demand': '수요',
      }[name];
      await _shoot(
        t,
        name,
        _app(screen(name)),
        before: tab == null ? null : () => t.tap(find.text(tab)),
      );
    });
  }

  for (final tab in ['꽃', '포장지']) {
    testWidgets('꽃집 재료 $tab', (t) async {
      await market.setMaterial(market.shop('shop-1'), 'w:frost', false);
      await _shoot(
        t,
        tab == '꽃' ? 'composer_shop' : 'composer_shop_wrap',
        _app(
          ComposerScreen(
            store: store,
            market: market,
            initial: buildSample(samples[0]).toJson(),
            shopId: 'shop-1',
          ),
        ),
        before: () => t.tap(find.text(tab)),
      );
    });
  }

  testWidgets('완성 메뉴', (t) async {
    await _shoot(
      t,
      'finish',
      _app(
        ComposerScreen(
          store: store,
          market: market,
          initial: (buildSample(samples[0])..setBudget(50000)).toJson(),
        ),
      ),
      before: () => t.tap(find.text('완성')),
    );
  });
}
