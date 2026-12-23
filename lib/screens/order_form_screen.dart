import 'package:material_ui/material_ui.dart';

import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/flower_info.dart';
import '../models/gift.dart';
import '../models/market.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'publish_screen.dart';

String _fitText(Fit fit) {
  if (fit.missing.isNotEmpty) {
    return '지금 없는 꽃: ${fit.missing.join(', ')}';
  }
  if (fit.swaps.isEmpty) return '디자인 그대로 만들 수 있어요';
  return fit.swaps.entries
      .map((e) => '${e.key.name} → ${e.value.name}')
      .join(', ');
}

/// 주문했으면 주문 번호를, 꽃집 재료에 맞춰 고치기로 했으면 그 꽃집을 담는다.
typedef ShopPick = ({String? orderId, String? editShopId});

/// 이 꽃다발을 만들 수 있는 꽃집을 고른다.
class ShopPickScreen extends StatefulWidget {
  const ShopPickScreen({
    super.key,
    required this.market,
    required this.bouquet,
    this.postId,
  });

  final MarketStore market;
  final Bouquet bouquet;
  final String? postId;

  @override
  State<ShopPickScreen> createState() => _ShopPickScreenState();
}

class _ShopPickScreenState extends State<ShopPickScreen> {
  var _rule = Substitution.sameTone;

  /// 꽃집 주소의 첫 단어. null이면 전국이다.
  String? _city;

  static String _cityOf(Shop s) => s.area.split(' ').first;

  Future<void> _open(Shop shop) async {
    final id = await openPage<String>(
      context,
      OrderFormScreen(
        market: widget.market,
        shopId: shop.id,
        bouquet: widget.bouquet,
        substitution: _rule,
        postId: widget.postId,
      ),
    );
    if (id != null && mounted) {
      Navigator.pop<ShopPick>(context, (orderId: id, editShopId: null));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('꽃집 고르기')),
    body: ListenableBuilder(
      listenable: widget.market,
      builder: (context, _) {
        final now = widget.market.clock();
        final options = [
          for (final s in widget.market.shops)
            if (_city == null || _cityOf(s) == _city)
              (shop: s, fit: s.fit(widget.bouquet, _rule)),
        ]..sort((a, b) => _rank(a.fit) - _rank(b.fit));
        final exact = options.where((o) => o.fit.exact).length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const SampleNotice('예시 꽃집이에요. 실제로 주문되거나 결제되지 않아요.'),
            const SizedBox(height: 18),
            const Text('꽃이 없을 때 어떻게 할까요?', style: strongStyle),
            const SizedBox(height: 8),
            Choices<Substitution>(
              values: Substitution.values,
              selected: _rule,
              label: (r) => r.label,
              onSelected: (r) => setState(() => _rule = r),
            ),
            Text(_rule.hint, style: noteStyle),
            const SizedBox(height: 20),
            Text(
              exact == 0 ? '디자인 그대로 만들 수 있는 꽃집이 없어요' : '그대로 만들 수 있는 꽃집 $exact곳',
              style: headingStyle,
            ),
            const SizedBox(height: 10),
            Choices<String?>(
              scroll: true,
              inset: 0,
              values: [
                null,
                ...{...widget.market.shops.map(_cityOf)},
              ],
              selected: _city,
              label: (c) => c ?? '전국',
              onSelected: (c) => setState(() => _city = c),
            ),
            const SizedBox(height: 10),
            for (final (:shop, :fit) in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  onTap: () => fit.possible
                      ? _open(shop)
                      : Navigator.pop<ShopPick>(context, (
                          orderId: null,
                          editShopId: shop.id,
                        )),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        height: 88,
                        child: BouquetTile(bouquet: shop.signature),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(shop.name, style: strongStyle),
                                ),
                                const SizedBox(width: 8),
                                if (fit.possible)
                                  Text(
                                    formatWon(
                                      shop.quote(widget.bouquet, fit: fit),
                                    ),
                                    style: strongStyle,
                                  ),
                              ],
                            ),
                            Text(shop.area, style: noteStyle),
                            const SizedBox(height: 6),
                            Text(_fitText(fit), style: noteStyle),
                            Text(
                              shop.stockIsOld(now)
                                  ? '재고를 ${formatAgo(shop.stockAt, now)}에 적어서 다시 확인이 필요해요'
                                  : '재고 ${formatAgo(shop.stockAt, now)} 확인',
                              style: noteStyle,
                            ),
                            if (!fit.possible)
                              const Text('이 꽃집 재료에 맞춰 고치기', style: strongStyle),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );

  static int _rank(Fit fit) => fit.exact
      ? 0
      : fit.possible
      ? 1
      : 2;
}

/// 받을 날과 요청을 적고 주문한다. 주문하면 주문 번호를 돌려준다.
class OrderFormScreen extends StatefulWidget {
  const OrderFormScreen({
    super.key,
    required this.market,
    required this.shopId,
    required this.bouquet,
    this.substitution = Substitution.sameTone,
    this.postId,
  });

  final MarketStore market;
  final String shopId;
  final Bouquet bouquet;
  final Substitution substitution;
  final String? postId;

  @override
  State<OrderFormScreen> createState() => _OrderFormScreenState();
}

class _OrderFormScreenState extends State<OrderFormScreen> {
  static const _hours = [11, 13, 15, 17, 19];

  final _card = TextEditingController();
  final _request = TextEditingController();
  late var _rule = widget.substitution;
  DateTime? _day;
  int? _hour;
  bool _agreed = false;
  bool _busy = false;

  MarketStore get _market => widget.market;

  /// 준비할 시간이 필요해 내일부터 2주 안에서 고른다.
  late final _days = [
    for (var i = 1; i <= 14; i++)
      DateTime(
        _market.clock().year,
        _market.clock().month,
        _market.clock().day + i,
      ),
  ];

  @override
  void dispose() {
    _card.dispose();
    _request.dispose();
    super.dispose();
  }

  Future<void> _submit(Shop shop) async {
    if (!await ensureNickname(context, _market) || !mounted) return;
    setState(() => _busy = true);
    final day = _day!;
    final id = await _market.placeOrder(
      shop: shop,
      bouquet: widget.bouquet,
      pickup: DateTime(day.year, day.month, day.day, _hour!),
      substitution: _rule,
      customer: _market.nickname,
      card: _card.text.trim(),
      request: _request.text.trim(),
      postId: widget.postId,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (id == null) {
      showMessage(context, '주문하지 못했어요. 받을 날과 재고를 다시 확인해 주세요');
    } else {
      Navigator.pop(context, id);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _market,
    builder: (context, _) {
      final shop = _market.shop(widget.shopId);
      final fit = shop.fit(widget.bouquet, _rule);
      final late = _day == null
          ? const <String>[]
          : [
              for (final f in kindsIn(widget.bouquet))
                if (!f.inSeason(_day!.month)) f.name,
            ];
      final ready =
          fit.possible && _day != null && _hour != null && _agreed && !_busy;
      return Scaffold(
        appBar: AppBar(title: Text('${shop.name}에 맡기기')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 92,
                    height: 112,
                    child: BouquetTile(
                      bouquet: widget.bouquet.toJson(),
                      radius: 6,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: IngredientList(
                      bouquet: widget.bouquet,
                      swaps: {
                        for (final e in fit.swaps.entries)
                          e.key.name: e.value.name,
                      },
                    ),
                  ),
                ],
              ),
            ),
            const _Label('꽃이 없을 때'),
            Choices<Substitution>(
              values: Substitution.values,
              selected: _rule,
              label: (r) => r.label,
              onSelected: (r) => setState(() => _rule = r),
            ),
            Text(_fitText(fit), style: noteStyle),
            const _Label('받을 날'),
            _DayStrip(
              days: _days,
              selected: _day,
              closed: (d) => _market.closedReason(shop, d),
              onSelected: (d) => setState(() => _day = d),
            ),
            if (late.isNotEmpty)
              Text(
                '이때는 제철이 아니라 구하기 어려울 수 있어요: ${late.join(', ')}',
                style: noteStyle,
              ),
            const _Label('찾아갈 시간'),
            Choices<int>(
              values: _hours,
              selected: _hour,
              label: (h) => h < 12 ? '오전 $h시' : '오후 ${h - 12}시',
              onSelected: (h) => setState(() => _hour = h),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _card,
              maxLength: 80,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '카드 문구 (선택)',
                hintText: '꽃다발에 꽂을 카드에 적어 드려요',
              ),
            ),
            TextField(
              controller: _request,
              maxLength: 100,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '요청 사항 (선택)',
                hintText: '예: 리본은 짧게 묶어 주세요',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v!),
              title: const Text(
                '제작을 시작하면 취소할 수 없고, 생화라서 화면과 모양이 조금 다를 수 있다는 것을 확인했어요.',
                style: noteStyle,
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomAction(
          label:
              '예시 주문 넣기 (${formatWon(shop.quote(widget.bouquet, fit: fit))})',
          onPressed: ready ? () => _submit(shop) : null,
        ),
      );
    },
  );
}

/// 옆으로 밀어 고르는 날짜.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.selected,
    required this.closed,
    required this.onSelected,
  });

  final List<DateTime> days;
  final DateTime? selected;
  final String? Function(DateTime) closed;
  final ValueChanged<DateTime> onSelected;

  Widget _day(DateTime d) {
    final reason = closed(d);
    final on = d == selected;
    final color = on
        ? pop
        : reason != null
        ? const Color(0xFF757575)
        : ink;
    final tap = reason == null ? () => onSelected(d) : null;
    return Semantics(
      button: true,
      selected: on,
      enabled: reason == null,
      label: [formatDay(d), ?reason].join(' '),
      excludeSemantics: true,
      onTap: tap,
      child: Material(
        color: on ? ink : mist,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 58),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              children: [
                Text(
                  reason ?? weekdayName(d.weekday),
                  style: noteStyle.copyWith(color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  // 달이 바뀌는 날에는 달도 적는다.
                  d == days.first || d.day == 1
                      ? '${d.month}/${d.day}'
                      : '${d.day}',
                  style: headingStyle.copyWith(
                    color: color,
                    decoration: reason == null
                        ? null
                        : TextDecoration.lineThrough,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      children: [
        for (final d in days)
          Padding(padding: const EdgeInsets.only(right: 8), child: _day(d)),
      ],
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(text, style: strongStyle),
  );
}
