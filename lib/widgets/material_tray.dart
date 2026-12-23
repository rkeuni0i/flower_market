import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/flower_info.dart';
import '../models/market.dart';
import '../theme.dart';

enum _Tab {
  flower('꽃'),
  foliage('소재'),
  wrap('포장지'),
  ribbon('리본'),
  size('크기');

  const _Tab(this.label);
  final String label;
}

/// 재료를 사진으로 보며 고르는 영역.
class MaterialTray extends StatefulWidget {
  const MaterialTray({
    super.key,
    required this.bouquet,
    required this.colors,
    required this.onMessage,
    this.shop,
  });

  final Bouquet bouquet;
  final SceneColors colors;
  final ValueChanged<String> onMessage;

  /// 이 꽃집이 파는 재료만 보여 준다. null이면 모든 재료다.
  final Shop? shop;

  @override
  State<MaterialTray> createState() => _MaterialTrayState();
}

class _MaterialTrayState extends State<MaterialTray> {
  var _tab = _Tab.flower;

  Bouquet get _bouquet => widget.bouquet;
  SceneColors get _colors => widget.colors;
  Shop? get _shop => widget.shop;

  String _price(int won) => formatWon(_shop?.priced(won) ?? won);

  /// 파는 것만 남기고, 다 떨어진 것은 뒤로 보낸다.
  List<T> _carried<T>(Iterable<T> items, String Function(T) key) {
    final shop = _shop;
    if (shop == null) return items.toList();
    final some = items.where((e) => shop.materials.containsKey(key(e)));
    return [
      ...some.where((e) => shop.has(key(e))),
      ...some.where((e) => !shop.has(key(e))),
    ];
  }

  void _add(Flower flower) {
    if (_bouquet.add(flower)) return;
    final size = _bouquet.size;
    widget.onMessage('${size.label} 크기에는 ${size.maxStems}송이까지 들어가요');
  }

  void _resize(BouquetSize size) {
    if (_bouquet.setSize(size)) return;
    widget.onMessage(
      '${size.label} 크기에는 ${size.maxStems}송이까지 들어가요. 꽃을 먼저 빼 주세요',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: Row(
            children: [for (final tab in _Tab.values) _tabButton(tab)],
          ),
        ),
        SizedBox(
          height:
              122 +
              MediaQuery.textScalerOf(context).scale(_shop == null ? 40 : 56),
          child: ListView(
            key: PageStorageKey(_tab),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final card in _cards())
                Padding(padding: const EdgeInsets.only(right: 8), child: card),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tabButton(_Tab tab) {
    final selected = tab == _tab;
    return Semantics(
      selected: selected,
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: selected ? _colors.ink : _colors.faint,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(44, 48),
          textStyle: TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 16,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        onPressed: () => setState(() => _tab = tab),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? _colors.ink : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(tab.label),
          ),
        ),
      ),
    );
  }

  Iterable<Widget> _cards() => switch (_tab) {
    _Tab.flower => _flowerCards(FlowerKind.flower),
    _Tab.foliage => _flowerCards(FlowerKind.foliage),
    _Tab.wrap => _carried(wrapStyles, wrapKey).map(
      (w) => _Card(
        width: 104,
        colors: _colors,
        name: w.name,
        price: _price(w.price),
        soldOut: !(_shop?.has(wrapKey(w)) ?? true),
        semantics: '${w.name} 포장지',
        selected: _bouquet.wrap.id == w.id,
        onTap: () => _bouquet.setWrap(w),
        picture: Padding(
          padding: const EdgeInsets.all(6),
          child: Image.asset(w.backAsset, excludeFromSemantics: true),
        ),
      ),
    ),
    _Tab.ribbon => _carried(ribbonStyles, ribbonKey).map(
      (r) => _Card(
        width: 104,
        colors: _colors,
        name: r.name,
        price: _price(r.price),
        soldOut: !(_shop?.has(ribbonKey(r)) ?? true),
        semantics: '${r.name} 리본',
        selected: _bouquet.ribbon.id == r.id,
        onTap: () => _bouquet.setRibbon(r),
        picture: Padding(
          padding: const EdgeInsets.all(10),
          child: Image.asset(r.asset, excludeFromSemantics: true),
        ),
      ),
    ),
    _Tab.size => BouquetSize.values.map(
      (s) => _Card(
        width: 104,
        colors: _colors,
        name: s.label,
        price: '최대 ${s.maxStems}송이',
        semantics: '${s.label} 크기',
        selected: _bouquet.size == s,
        onTap: () => _resize(s),
        picture: Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: 0.55 + 0.2 * s.index,
            child: Image.asset(
              _bouquet.wrap.backAsset,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    ),
  };

  Iterable<Widget> _flowerCards(FlowerKind kind) {
    final shop = _shop;
    final all = flowers.where((f) => f.kind == kind);
    final items = shop == null ? all.toList() : all.where(shop.carries).toList()
      ..sort((a, b) {
        if (shop == null) return 0;
        final gone =
            (shop.leftOf(a) == 0 ? 1 : 0) - (shop.leftOf(b) == 0 ? 1 : 0);
        return gone != 0 ? gone : flowers.indexOf(a) - flowers.indexOf(b);
      });
    return items.map((f) {
      final count = _bouquet.countOf(f);
      final left = shop == null ? null : shop.leftOf(f) - count;
      return _Card(
        width: 88,
        colors: _colors,
        name: f.name,
        price: formatWon(shop?.priceOf(f) ?? f.price),
        semantics: '${f.name} 추가',
        count: count,
        soldOut: left != null && left <= 0 && count == 0,
        onTap: left != null && left <= 0
            ? () => widget.onMessage('이 꽃집에 남은 꽃을 모두 담았어요: ${f.name}')
            : () => _add(f),
        onRemove: count == 0 ? null : () => _bouquet.removeLatest(f),
        left: kind == FlowerKind.flower ? left : null,
        badge: shop != null || f.inSeason(DateTime.now().month)
            ? null
            : '제철 아님',
        picture: FlowerPhoto(f),
      );
    });
  }
}

/// 줄기는 잘라 내고 꽃송이가 크게 보이도록 맞춘 사진.
class FlowerPhoto extends StatelessWidget {
  const FlowerPhoto(this.flower, {super.key});

  final Flower flower;

  @override
  Widget build(BuildContext context) {
    final art = flower.art;
    return LayoutBuilder(
      builder: (context, box) {
        final byWidth = box.maxWidth * 0.88 / art.headWidth;
        final byHeight = box.maxHeight * 0.74 / art.headHeight * art.aspect;
        final width = byWidth < byHeight ? byWidth : byHeight;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: box.maxWidth / 2 - art.headX * width,
              top: 9,
              width: width,
              height: width / art.aspect,
              child: Image.asset(
                flower.asset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.width,
    required this.colors,
    required this.name,
    required this.price,
    required this.semantics,
    required this.picture,
    required this.onTap,
    this.selected = false,
    this.count = 0,
    this.badge,
    this.left,
    this.soldOut = false,
    this.onRemove,
  });

  final double width;
  final SceneColors colors;
  final String name;
  final String price;
  final String semantics;
  final Widget picture;
  final VoidCallback onTap;
  final bool selected;
  final int count;
  final String? badge;

  /// 꽃집에 남은 송이 수.
  final int? left;

  /// 다 떨어진 재료는 흐리게 보이고 고를 수 없다.
  final bool soldOut;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    TextStyle style(double size, FontWeight weight, Color color) => TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.3,
      letterSpacing: -0.2,
    );
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 114,
            width: width,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    container: true,
                    label: soldOut ? '$semantics, 품절' : semantics,
                    enabled: !soldOut,
                    selected: selected,
                    button: true,
                    child: Material(
                      color: colors.cell,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                        side: selected
                            ? BorderSide(color: colors.ink, width: 2)
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        onTap: soldOut ? null : onTap,
                        child: SizedBox.expand(
                          child: soldOut ? SoldOut(child: picture) : picture,
                        ),
                      ),
                    ),
                  ),
                ),
                if (badge case final badge? when !soldOut)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.tray,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            badge,
                            textScaler: TextScaler.noScaling,
                            style: style(10, FontWeight.w600, colors.ink),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (count > 0)
                  Positioned(
                    right: 7,
                    top: 7,
                    child: IgnorePointer(
                      child: Container(
                        height: 22,
                        constraints: const BoxConstraints(minWidth: 22),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          color: colors.action,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          '$count',
                          textScaler: TextScaler.noScaling,
                          style: style(12, FontWeight.w700, colors.onAction),
                        ),
                      ),
                    ),
                  ),
                if (onRemove != null)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton(
                      tooltip: '$name 빼기',
                      onPressed: onRemove,
                      icon: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.tray,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.remove,
                            size: 18,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          // 이름은 위 버튼이 이미 읽어 준다.
          ExcludeSemantics(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style(13, FontWeight.w400, colors.ink),
            ),
          ),
          Text(
            price,
            maxLines: 1,
            style: style(13, FontWeight.w700, colors.ink),
          ),
          if (left case final left? when !soldOut)
            Text(
              '${left < 0 ? 0 : left}송이 남음',
              maxLines: 1,
              style: style(12, FontWeight.w400, colors.faint),
            ),
        ],
      ),
    );
  }
}

/// 흐리게 가리고 '품절'이라고 적는다.
class SoldOut extends StatelessWidget {
  const SoldOut({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Opacity(
        opacity: 0.5,
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          child: child,
        ),
      ),
      const Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ink,
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: ExcludeSemantics(
              child: Text(
                '품절',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: pop,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
