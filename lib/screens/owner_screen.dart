import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/market.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/material_tray.dart';
import 'order_screen.dart';
import 'shops_screen.dart';

/// 꽃집 사장님이 쓰는 화면.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key, required this.market});

  final MarketStore market;

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> {
  MarketStore get _market => widget.market;
  late String _shopId = _market.shops.first.id;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 5,
    child: ListenableBuilder(
      listenable: _market,
      builder: (context, _) {
        final shop = _market.shop(_shopId);
        return Scaffold(
          appBar: AppBar(
            title: Text('${shop.name} 사장님'),
            actions: [
              PopupMenuButton<String>(
                tooltip: '다른 꽃집으로 바꾸기',
                icon: const Icon(Icons.storefront_outlined),
                initialValue: _shopId,
                onSelected: (id) => setState(() => _shopId = id),
                itemBuilder: (_) => [
                  for (final s in _market.shops)
                    PopupMenuItem(value: s.id, child: Text(s.name)),
                ],
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: '주문'),
                Tab(text: '재고'),
                Tab(text: '가격'),
                Tab(text: '수요'),
                Tab(text: '설정'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _orders(shop),
              _stock(shop),
              _prices(shop),
              _demand(shop),
              _settings(shop),
            ],
          ),
        );
      },
    ),
  );

  Widget _list(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
    children: children,
  );

  Widget _orders(Shop shop) {
    final orders = _market.ordersFor(shop);
    List<Widget> group(String title, bool Function(OrderStatus) test) {
      final some = orders.where((o) => test(o.status)).toList();
      return [
        if (some.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
            child: Text('$title ${some.length}', style: headingStyle),
          ),
        for (final o in some)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OrderCard(
              order: o,
              title: '${o.customer}님, ${formatWon(o.price)}',
              onTap: () => openPage<void>(
                context,
                OwnerOrderScreen(market: _market, orderId: o.id),
              ),
            ),
          ),
      ];
    }

    return _list([
      const SampleNotice('예시 주문이에요. 내가 넣은 예시 주문도 여기에 들어와요.'),
      if (orders.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 24),
          child: Text(
            '아직 들어온 주문이 없어요.',
            style: bodyStyle,
            textAlign: TextAlign.center,
          ),
        ),
      ...group('새 주문', (s) => s == OrderStatus.received),
      ...group('제작 중', (s) => s == OrderStatus.making),
      ...group('수령 대기', (s) => s == OrderStatus.ready),
      ...group('끝난 주문', (s) => s.index >= OrderStatus.done.index),
    ]);
  }

  Widget _stock(Shop shop) {
    final now = _market.clock();
    return _list([
      Text(
        shop.stockIsOld(now)
            ? '마지막 확인 ${formatAgo(shop.stockAt, now)}. 고객에게 ‘확인 필요’로 보여요.'
            : '마지막 확인 ${formatAgo(shop.stockAt, now)}',
        style: bodyStyle,
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () =>
            guardSave(context, _market.updateShop(shop.copyWith(stockAt: now))),
        child: const Text('바뀐 것 없어요'),
      ),
      const _Section('꽃', '숫자를 누르면 직접 적을 수 있어요. 0송이면 손님에게 품절로 보여요.'),
      for (final f in flowers)
        if (shop.stems[f.id] case final left?) _stemRow(shop, f, left),
      _addButton('꽃 올리기', [
        for (final f in flowers)
          if (f.kind == FlowerKind.flower && !shop.carries(f))
            (name: f.name, add: () => _market.setStems(shop, f, 10)),
      ]),
      ..._materials(shop, '소재', [
        for (final f in flowers)
          if (f.kind == FlowerKind.foliage)
            (key: foliageKey(f), name: f.name, picture: FlowerPhoto(f)),
      ]),
      ..._materials(shop, '포장지', [
        for (final w in wrapStyles)
          (
            key: wrapKey(w),
            name: w.name,
            picture: Padding(
              padding: const EdgeInsets.all(8),
              child: Image.asset(w.backAsset),
            ),
          ),
      ]),
      ..._materials(shop, '리본', [
        for (final r in ribbonStyles)
          (
            key: ribbonKey(r),
            name: r.name,
            picture: Padding(
              padding: const EdgeInsets.all(10),
              child: Image.asset(r.asset),
            ),
          ),
      ]),
    ]);
  }

  Widget _stemRow(Shop shop, Flower f, int left) {
    final deal = shop.deals.contains(f.id);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDEDED))),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 60,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: mist,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Opacity(
              opacity: left == 0 ? 0.35 : 1,
              child: FlowerPhoto(f),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.name, style: strongStyle),
                Text(formatWon(shop.priceOf(f)), style: noteStyle),
                if (deal) const PopTag('오늘 ${Shop.dealPercent}%'),
              ],
            ),
          ),
          IconButton(
            tooltip: '${f.name} 한 송이 빼기',
            onPressed: left == 0
                ? null
                : () => guardSave(context, _market.setStems(shop, f, left - 1)),
            icon: const Icon(Icons.remove),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 48),
              padding: EdgeInsets.zero,
            ),
            onPressed: () => _typeCount(shop, f, left),
            child: Text(
              left == 0 ? '품절' : '$left',
              semanticsLabel: '${f.name} $left송이, 눌러서 직접 적기',
            ),
          ),
          IconButton(
            tooltip: '${f.name} 한 송이 더하기',
            onPressed: () =>
                guardSave(context, _market.setStems(shop, f, left + 1)),
            icon: const Icon(Icons.add),
          ),
          MenuAnchor(
            menuChildren: [
              if (left > 0 || deal)
                MenuItemButton(
                  onPressed: () => guardSave(
                    context,
                    _market.updateShop(
                      shop.copyWith(
                        deals: deal
                            ? ({...shop.deals}..remove(f.id))
                            : {...shop.deals, f.id},
                      ),
                    ),
                  ),
                  child: Text(deal ? '할인 끝내기' : '오늘 ${Shop.dealPercent}% 할인하기'),
                ),
              MenuItemButton(
                onPressed: () =>
                    guardSave(context, _market.setStems(shop, f, null)),
                child: const Text('목록에서 내리기'),
              ),
            ],
            builder: (_, menu, _) => IconButton(
              tooltip: '${f.name} 할인, 내리기',
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              icon: const Icon(Icons.more_vert, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _typeCount(Shop shop, Flower f, int left) async {
    final count = await showDialog<int>(
      context: context,
      builder: (_) => _NumberDialog(
        title: '${f.name} 몇 송이 남았나요?',
        value: left,
        unit: '송이',
        maxLength: 3,
      ),
    );
    if (count == null || !mounted) return;
    await guardSave(context, _market.setStems(shop, f, count));
  }

  Widget _addButton(
    String label,
    List<({String name, Future<bool> Function() add})> items,
  ) => items.isEmpty
      ? const SizedBox()
      : Align(
          alignment: Alignment.centerLeft,
          child: MenuAnchor(
            menuChildren: [
              for (final item in items)
                MenuItemButton(
                  onPressed: () => guardSave(context, item.add()),
                  child: Text(item.name),
                ),
            ],
            builder: (_, menu, _) => OutlinedButton.icon(
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              icon: const Icon(Icons.add, size: 18),
              label: Text(label),
            ),
          ),
        );

  List<Widget> _materials(
    Shop shop,
    String title,
    List<({String key, String name, Widget picture})> items,
  ) => [
    _Section(title, '누르면 품절로 바뀌고, 다시 누르면 돌아와요.'),
    Wrap(
      spacing: 10,
      runSpacing: 12,
      children: [
        for (final item in items)
          if (shop.materials[item.key] case final available?)
            SizedBox(
              width: 100,
              child: Column(
                children: [
                  Semantics(
                    button: true,
                    label: '${item.name} ${available ? '있음' : '품절'}',
                    excludeSemantics: true,
                    onTap: () => guardSave(
                      context,
                      _market.setMaterial(shop, item.key, !available),
                    ),
                    child: Material(
                      color: mist,
                      borderRadius: BorderRadius.circular(6),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => guardSave(
                          context,
                          _market.setMaterial(shop, item.key, !available),
                        ),
                        child: SizedBox.square(
                          dimension: 100,
                          child: available
                              ? item.picture
                              : SoldOut(child: item.picture),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: noteStyle,
                  ),
                  TextButton(
                    onPressed: () => guardSave(
                      context,
                      _market.setMaterial(shop, item.key, null),
                    ),
                    child: Text('내리기', semanticsLabel: '${item.name} 내리기'),
                  ),
                ],
              ),
            ),
      ],
    ),
    _addButton('$title 올리기', [
      for (final item in items)
        if (!shop.materials.containsKey(item.key))
          (
            name: item.name,
            add: () => _market.setMaterial(shop, item.key, true),
          ),
    ]),
  ];

  Widget _prices(Shop shop) {
    Widget padded(double gap, String asset) =>
        Padding(padding: EdgeInsets.all(gap), child: Image.asset(asset));
    List<_Priced> stems(FlowerKind kind) => [
      for (final f in flowers)
        if (f.kind == kind && shop.carries(f))
          (
            key: flowerKey(f),
            name: f.name,
            price: shop.listPriceOf(f),
            picture: FlowerPhoto(f),
          ),
    ];
    // 파는 것만 보여 준다. 제작비는 어느 꽃집에나 있다.
    final groups = <(String, List<_Priced>)>[
      ('꽃 한 송이', stems(FlowerKind.flower)),
      ('소재 한 대', stems(FlowerKind.foliage)),
      (
        '포장지',
        [
          for (final w in wrapStyles)
            if (shop.materials.containsKey(wrapKey(w)))
              (
                key: wrapKey(w),
                name: w.name,
                price: shop.wrapPrice(w),
                picture: padded(4, w.backAsset),
              ),
        ],
      ),
      (
        '리본',
        [
          for (final r in ribbonStyles)
            if (shop.materials.containsKey(ribbonKey(r)))
              (
                key: ribbonKey(r),
                name: r.name,
                price: shop.ribbonPrice(r),
                picture: padded(6, r.asset),
              ),
        ],
      ),
      (
        '제작비',
        [
          for (final size in BouquetSize.values)
            (
              key: laborKey(size),
              name: '${size.label} (${size.maxStems}송이까지)',
              price: shop.laborPrice(size),
              picture: null,
            ),
        ],
      ),
    ];
    bool sample(_Priced i) => !shop.prices.containsKey(i.key);
    final left = groups.expand((g) => g.$2).where(sample).length;
    return _list([
      Text(
        left == 0 ? '모든 가격을 정했어요' : '아직 예시 가격인 것 $left개',
        style: headingStyle,
      ),
      const SizedBox(height: 4),
      const Text(
        '가격을 눌러 우리 가게 가격으로 바꿔 주세요. 손님에게 바로 보이고, 이미 받은 주문은 그대로예요.',
        style: noteStyle,
      ),
      for (final (title, items) in groups)
        if (items.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 28, bottom: 4),
            child: Text(title, style: headingStyle),
          ),
          for (final i in items)
            _PriceRow(
              item: i,
              sample: sample(i),
              onTap: () => _typePrice(shop, i),
            ),
        ],
    ]);
  }

  Future<void> _typePrice(Shop shop, _Priced item) async {
    final price = await showDialog<int>(
      context: context,
      builder: (_) => _NumberDialog(
        title: '${item.name} 가격',
        value: item.price,
        unit: '원',
        maxLength: 6,
      ),
    );
    if (price == null || !mounted) return;
    await guardSave(context, _market.setPrice(shop, item.key, price));
  }

  Widget _demand(Shop shop) {
    final trend = _market.trendingFlowers.take(8).toList();
    final plan = _market.supplyPlan(shop);
    return _list([
      const Text('요즘 많이 찾는 꽃', style: headingStyle),
      const SizedBox(height: 4),
      const Text(
        '올라온 디자인, 좋아요, 주문을 더한 점수예요. 지금은 예시 데이터로 계산해요.',
        style: noteStyle,
      ),
      const SizedBox(height: 12),
      for (final (flower, score) in trend)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            label: '${flower.name} $score점',
            excludeSemantics: true,
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(92),
                  child: Text(
                    flower.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: noteStyle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: score / trend.first.$2,
                      child: Container(
                        height: 14,
                        decoration: const BoxDecoration(
                          color: ink,
                          borderRadius: BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('$score', style: noteStyle),
              ],
            ),
          ),
        ),
      const SizedBox(height: 20),
      const Text('들여올 꽃', style: headingStyle),
      const SizedBox(height: 4),
      const Text(
        '받은 주문만큼 한 번 더 들어온다고 보고, 남은 꽃으로 모자랄 양을 알려 드려요.',
        style: noteStyle,
      ),
      const SizedBox(height: 10),
      if (plan.isEmpty) const Text('앞으로 만들 주문이 없어요.', style: bodyStyle),
      if (plan.isNotEmpty)
        Panel(
          child: Column(
            children: [
              for (final p in plan)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${p.flower.name}, 주문에 ${p.needed}송이',
                          style: bodyStyle,
                        ),
                      ),
                      Text(
                        p.buy == 0 ? '충분해요' : '${p.buy}송이 들이기',
                        style: p.buy == 0 ? noteStyle : strongStyle,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ]);
  }

  Widget _settings(Shop shop) => _list([
    const Text('하루에 받을 주문', style: headingStyle),
    const SizedBox(height: 4),
    Row(
      children: [
        IconButton.outlined(
          tooltip: '한도 줄이기',
          onPressed: shop.dailyLimit <= 1
              ? null
              : () => guardSave(
                  context,
                  _market.updateShop(
                    shop.copyWith(dailyLimit: shop.dailyLimit - 1),
                  ),
                ),
          icon: const Icon(Icons.remove),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text('${shop.dailyLimit}건', style: headingStyle),
        ),
        IconButton.outlined(
          tooltip: '한도 늘리기',
          onPressed: shop.dailyLimit >= 30
              ? null
              : () => guardSave(
                  context,
                  _market.updateShop(
                    shop.copyWith(dailyLimit: shop.dailyLimit + 1),
                  ),
                ),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    const SizedBox(height: 24),
    const Text('쉬는 요일', style: headingStyle),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var d = 1; d <= 7; d++)
          FilterChip(
            label: Text(weekdayName(d)),
            selected: shop.closedWeekdays.contains(d),
            onSelected: (on) => guardSave(
              context,
              _market.updateShop(
                shop.copyWith(
                  closedWeekdays: on
                      ? {...shop.closedWeekdays, d}
                      : ({...shop.closedWeekdays}..remove(d)),
                ),
              ),
            ),
          ),
      ],
    ),
    const SizedBox(height: 8),
    const Text('이미 받은 주문은 그대로 남아요.', style: noteStyle),
  ]);
}

/// 기기에 저장할 수 있게 줄인 사진을 고른다. 고르지 않으면 null이다.
Future<Uint8List?> pickPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 900,
    maxHeight: 900,
    imageQuality: 70,
  );
  return file?.readAsBytes();
}

/// 손님에게 보낼 완성 안내.
String readyMessage(Shop shop, Order order) =>
    '[${shop.name}] ${order.customer}님, 주문하신 꽃다발이 완성됐어요!\n'
    '찾으실 때: ${formatPickup(order.pickup)}\n'
    '조심히 오세요.';

// 공유 창이 없는 브라우저에서 메일 앱이 열리지 않게 한다.
Future<void> _shareText(String text) => SharePlus.instance.share(
  ShareParams(text: text, mailToFallbackEnabled: false),
);

Future<void> _sharePhoto(Uint8List jpeg) => SharePlus.instance.share(
  ShareParams(
    files: [XFile.fromData(jpeg, mimeType: 'image/jpeg')],
    fileNameOverrides: const ['bouquet.jpg'],
  ),
);

/// 제작 지시서와 주문 처리.
class OwnerOrderScreen extends StatelessWidget {
  const OwnerOrderScreen({
    super.key,
    required this.market,
    required this.orderId,
    this.pick = pickPhoto,
    this.shareText = _shareText,
    this.sharePhoto = _sharePhoto,
  });

  final MarketStore market;
  final String orderId;
  final Future<Uint8List?> Function() pick;
  final Future<void> Function(String text) shareText;
  final Future<void> Function(Uint8List jpeg) sharePhoto;

  Future<void> _reject(BuildContext context) async {
    final reason = await pickReason(
      context,
      title: '받을 수 없는 까닭을 알려 주세요',
      reasons: const [
        '꽃을 구할 수 없어요',
        '그날은 주문이 많아요',
        '이 조합은 만들기 어려워요',
        '가게 사정으로 쉬어요',
      ],
    );
    if (reason == null || !context.mounted) return;
    await guardSave(context, market.reject(orderId, reason));
  }

  Future<void> _finishWithPhoto(BuildContext context) async {
    Uint8List? photo;
    try {
      photo = await pick();
    } on Object catch (e) {
      debugPrint('사진 고르기 실패: $e');
      if (context.mounted) showMessage(context, '사진을 열지 못했어요');
      return;
    }
    if (photo == null || !context.mounted) return;
    await _finish(context, base64Encode(photo));
  }

  /// 완성으로 바꾸고 바로 손님에게 알릴지 묻는다.
  ///
  /// 브라우저는 누른 직후에만 공유 창을 열어 주므로 버튼을 한 번 더 누르게 한다.
  Future<void> _finish(BuildContext context, String? photo) async {
    if (!await guardSave(context, market.finish(orderId, photo)) ||
        !context.mounted) {
      return;
    }
    final order = market.order(orderId)!;
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('손님에게 완성을 알릴까요?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Panel(
                child: Text(
                  readyMessage(market.shop(order.shopId), order),
                  style: bodyStyle,
                ),
              ),
              const SizedBox(height: 10),
              const Text(_howToSend, style: noteStyle),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('나중에'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('톡 보내기'),
          ),
        ],
      ),
    );
    if (send == true && context.mounted) await _tell(context);
  }

  static const _howToSend = '공유 창에서 카카오톡을 누르고 손님을 골라 주세요.';

  Future<void> _tell(BuildContext context) async {
    final order = market.order(orderId)!;
    final text = readyMessage(market.shop(order.shopId), order);
    try {
      await shareText(text);
    } on Object catch (e) {
      // 브라우저가 던지는 오류는 Exception이 아닐 수 있다.
      debugPrint('완성 안내 공유 실패: $e');
      try {
        await Clipboard.setData(ClipboardData(text: text));
        if (context.mounted) {
          showMessage(context, '안내 글을 복사했어요. 카카오톡에 붙여 넣어 주세요');
        }
      } on Object catch (e) {
        debugPrint('완성 안내 복사 실패: $e');
        if (context.mounted) showMessage(context, '공유하지 못했어요');
      }
    }
  }

  Future<void> _tellPhoto(BuildContext context, String photo) async {
    try {
      await sharePhoto(base64Decode(photo));
    } on Object catch (e) {
      debugPrint('완성 사진 공유 실패: $e');
      if (context.mounted) showMessage(context, '사진을 공유하지 못했어요');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: market,
    builder: (context, _) {
      final order = market.order(orderId);
      if (order == null) return const Scaffold();
      final bouquet = bouquetOf(order.bouquet);
      return Scaffold(
        appBar: AppBar(title: const Text('제작 지시서')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            OrderProgress(status: order.status),
            if (order.reason.isNotEmpty) Text(order.reason, style: bodyStyle),
            const SizedBox(height: 14),
            DesignAndPhoto(order: order, height: 280),
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${order.customer}님, ${formatPickup(order.pickup)}',
                    style: strongStyle,
                  ),
                  Text(
                    '${formatWon(order.price)}, 총 ${bouquet.stems.length}송이',
                    style: strongStyle,
                  ),
                  const SizedBox(height: 10),
                  IngredientList(bouquet: bouquet, swaps: swapNames(order)),
                  Text(
                    '꽃이 없을 때: ${order.substitution.label}',
                    style: noteStyle,
                  ),
                  if (order.card.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text('카드 문구', style: noteStyle),
                    Text(order.card, style: bodyStyle),
                  ],
                  if (order.request.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text('요청 사항', style: noteStyle),
                    Text(order.request, style: bodyStyle),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            ...switch (order.status) {
              OrderStatus.received => [
                FilledButton(
                  onPressed: () => guardSave(context, market.accept(orderId)),
                  child: const Text('주문 받고 제작 시작'),
                ),
                TextButton(
                  onPressed: () => _reject(context),
                  child: const Text('받을 수 없어요'),
                ),
              ],
              OrderStatus.making => [
                FilledButton(
                  onPressed: () => _finishWithPhoto(context),
                  child: const Text('사진 넣고 완성'),
                ),
                TextButton(
                  onPressed: () => _finish(context, null),
                  child: const Text('사진 없이 완성'),
                ),
              ],
              OrderStatus.ready => [
                OutlinedButton(
                  onPressed: () => _tell(context),
                  child: const Text('완성 톡 보내기'),
                ),
                if (order.photo case final photo?) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => _tellPhoto(context, photo),
                    child: const Text('완성 사진 보내기'),
                  ),
                ],
                const SizedBox(height: 6),
                const Text(
                  _howToSend,
                  style: noteStyle,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => guardSave(context, market.handOver(orderId)),
                  child: const Text('손님이 찾아갔어요'),
                ),
              ],
              _ => const [],
            },
          ],
        ),
      );
    },
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.note);

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 28, 0, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: headingStyle),
        Text(note, style: noteStyle),
      ],
    ),
  );
}

/// 가격을 정할 수 있는 것 하나.
typedef _Priced = ({String key, String name, int price, Widget? picture});

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.item,
    required this.sample,
    required this.onTap,
  });

  final _Priced item;

  /// 꽃집이 아직 정하지 않아 예시 가격을 보여 준다.
  final bool sample;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label:
        '${item.name} ${sample ? '예시 ' : ''}${formatWon(item.price)}, 눌러서 바꾸기',
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEDEDED))),
        ),
        child: Row(
          children: [
            if (item.picture case final picture?) ...[
              Container(
                width: 48,
                height: 52,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: mist,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: picture,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(child: Text(item.name, style: strongStyle)),
            if (sample) ...[
              const Text('예시', style: noteStyle),
              const SizedBox(width: 8),
            ],
            Text(
              formatWon(item.price),
              style: sample
                  ? strongStyle.copyWith(color: noteStyle.color)
                  : strongStyle,
            ),
            const SizedBox(width: 8),
            const Icon(Icons.edit_outlined, size: 18),
          ],
        ),
      ),
    ),
  );
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.value,
    required this.unit,
    required this.maxLength,
  });

  final String title;
  final int value;
  final String unit;
  final int maxLength;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _text = TextEditingController(text: '${widget.value}')
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: '${widget.value}'.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final count = int.tryParse(_text.text.trim());
    if (count != null && count >= 0) Navigator.pop(context, count);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: widget.maxLength,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(suffixText: widget.unit),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('취소'),
      ),
      TextButton(onPressed: _submit, child: const Text('저장')),
    ],
  );
}
