import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/market.dart';
import '../widgets/common.dart';
import 'composer_screen.dart';
import 'order_form_screen.dart';
import 'order_screen.dart';
import 'publish_screen.dart';

/// 꽃집 하나의 소개, 할인하는 꽃, 후기.
class ShopScreen extends StatelessWidget {
  const ShopScreen({
    super.key,
    required this.store,
    required this.market,
    required this.shopId,
  });

  final DesignStore store;
  final MarketStore market;
  final String shopId;

  Future<void> _order(BuildContext context, Shop shop, Design design) async {
    final id = await openPage<String>(
      context,
      OrderFormScreen(
        market: market,
        shopId: shop.id,
        bouquet: bouquetOf(design.bouquet),
      ),
    );
    if (id == null || !context.mounted) return;
    await openPage<void>(
      context,
      OrderScreen(store: store, market: market, orderId: id),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([market, store]),
    builder: (context, _) {
      final shop = market.shop(shopId);
      final reviews = market.reviewsOf(shop);
      final designs = store.designs
          .where((d) => (d.bouquet['stems']! as List).isNotEmpty)
          .toList();
      final carried =
          flowers.where((f) => shop.stems.containsKey(f.id)).toList()
            ..sort((a, b) => shop.leftOf(b) - shop.leftOf(a));
      final stars = market.starsOf(shop);
      return PhotoPage(
        bouquet: shop.signature,
        title: shop.name,
        bottom: BottomAction(
          label: '이 꽃집 재료로 만들기',
          onPressed: () => openPage<void>(
            context,
            ComposerScreen(store: store, market: market, shopId: shop.id),
          ),
        ),
        children: [
          Text(
            [
              shop.area,
              if (stars != null) '별점 ${stars.toStringAsFixed(1)}',
            ].join(', '),
            style: noteStyle,
          ),
          const SizedBox(height: 2),
          Text(shop.name, style: titleStyle),
          const SizedBox(height: 10),
          Text(shop.intro, style: bodyStyle),
          const SizedBox(height: 4),
          Text(
            [
              if (shop.closedWeekdays.isNotEmpty)
                '${([...shop.closedWeekdays]..sort()).map(weekdayName).join(', ')}요일 휴무',
              '하루 ${shop.dailyLimit}건까지',
            ].join(', '),
            style: noteStyle,
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => openPage<void>(
              context,
              ComposerScreen(
                store: store,
                market: market,
                initial: shop.signature,
                shopId: shop.id,
              ),
            ),
            child: const Text('사진 속 꽃다발을 바탕으로 만들기'),
          ),
          const SizedBox(height: 36),
          SectionTitle(
            '지금 있는 꽃',
            eyebrow: '${formatAgo(shop.stockAt, market.clock())} 확인한 재고예요',
          ),
          const SizedBox(height: 14),
          FlowerStrip(
            items: [
              for (final f in carried)
                (
                  flower: f,
                  note: shop.leftOf(f) == 0
                      ? '품절'
                      : '${formatWon(shop.priceOf(f))}\n${shop.leftOf(f)}송이 남음',
                  tag: shop.deals.contains(f.id)
                      ? '오늘 ${Shop.dealPercent}%'
                      : null,
                  soldOut: shop.leftOf(f) == 0,
                ),
            ],
          ),
          const SizedBox(height: 36),
          const SectionTitle('내 꽃다발 맡기기'),
          const SizedBox(height: 14),
          if (designs.isEmpty)
            const Text('작업대에 저장한 꽃다발이 생기면 여기서 바로 맡길 수 있어요.', style: noteStyle)
          else
            SizedBox(
              height: 142 + MediaQuery.textScalerOf(context).scale(22),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: designs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) => SizedBox(
                  width: 112,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _order(context, shop, designs[i]),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SizedBox(
                            width: double.infinity,
                            child: BouquetTile(
                              bouquet: designs[i].bouquet,
                              radius: 6,
                            ),
                          ),
                        ),
                        Text(
                          designs[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: noteStyle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 36),
          SectionTitle('후기 ${reviews.length}'),
          const SizedBox(height: 14),
          if (reviews.isEmpty) const Text('아직 후기가 없어요.', style: noteStyle),
          for (final o in reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(o.customer, style: strongStyle)),
                        Stars(o.review!.stars),
                      ],
                    ),
                    if (o.review!.text.isNotEmpty)
                      Text(o.review!.text, style: bodyStyle),
                    const SizedBox(height: 10),
                    DesignAndPhoto(order: o),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
