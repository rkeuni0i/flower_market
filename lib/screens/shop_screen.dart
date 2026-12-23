import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/market.dart';
import '../widgets/common.dart';
import '../widgets/material_tray.dart';
import 'composer_screen.dart';
import 'order_form_screen.dart';
import 'order_screen.dart';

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
      final deals = flowers.where((f) => shop.deals.contains(f.id));
      return Scaffold(
        appBar: AppBar(title: Text(shop.name)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            SizedBox(
              height: 300,
              child: BouquetTile(bouquet: shop.signature, radius: 6),
            ),
            const SizedBox(height: 14),
            Text(shop.intro, style: bodyStyle),
            const SizedBox(height: 4),
            Text(
              [
                shop.area,
                if (shop.closedWeekdays.isNotEmpty)
                  '${([...shop.closedWeekdays]..sort()).map(weekdayName).join(', ')}요일 휴무',
                '하루 ${shop.dailyLimit}건까지',
              ].join(', '),
              style: noteStyle,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => openPage<void>(
                context,
                ComposerScreen(store: store, market: market, shopId: shop.id),
              ),
              child: const Text('이 꽃집 재료로 만들기'),
            ),
            const SizedBox(height: 8),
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
              child: const Text('대표 꽃다발을 바탕으로 만들기'),
            ),
            const SizedBox(height: 26),
            const Text('지금 있는 꽃', style: headingStyle),
            Text(
              '${formatAgo(shop.stockAt, market.clock())} 확인한 재고예요',
              style: noteStyle,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 92 + MediaQuery.textScalerOf(context).scale(38),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: carried.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => _StemTile(
                  flower: carried[i],
                  left: shop.leftOf(carried[i]),
                ),
              ),
            ),
            if (deals.isNotEmpty) ...[
              const SizedBox(height: 22),
              const Text(
                '오늘 ${Shop.dealPercent}% 싸게 드리는 꽃',
                style: headingStyle,
              ),
              const SizedBox(height: 6),
              for (final f in deals)
                Text(
                  '${f.name} 한 송이 ${formatWon(shop.priceOf(f))}',
                  style: bodyStyle,
                ),
            ],
            const SizedBox(height: 22),
            const Text('내 꽃다발 맡기기', style: headingStyle),
            const SizedBox(height: 8),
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
            const SizedBox(height: 22),
            Text('후기 ${reviews.length}', style: headingStyle),
            const SizedBox(height: 8),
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
        ),
      );
    },
  );
}

class _StemTile extends StatelessWidget {
  const _StemTile({required this.flower, required this.left});

  final Flower flower;
  final int left;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    child: Column(
      children: [
        Container(
          width: 84,
          height: 84,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: left == 0
              ? SoldOut(child: FlowerPhoto(flower))
              : FlowerPhoto(flower),
        ),
        const SizedBox(height: 6),
        Text(
          flower.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: noteStyle,
        ),
        Text(left == 0 ? '품절' : '$left송이', style: noteStyle),
      ],
    ),
  );
}
