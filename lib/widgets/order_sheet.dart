import 'package:material_ui/material_ui.dart';

import '../models/bouquet.dart';
import '../models/gift.dart';
import '../models/market.dart';
import 'bouquet_picture.dart';

/// 이미지로 만들어 꽃집에 보내는 주문서.
class OrderSheet extends StatelessWidget {
  const OrderSheet({
    super.key,
    required this.bouquet,
    this.shop,
    this.date = '',
    this.note = '',
    this.substitution = '',
  });

  /// 화면 크기와 관계없이 같은 이미지가 나오도록 너비를 고정한다.
  static const width = 360.0;

  final Bouquet bouquet;
  final Shop? shop;
  final String date;
  final String note;

  /// 꽃이 없을 때 꽃집이 따를 규칙.
  final String substitution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final own = shop?.hasOwnPrices(bouquet) ?? false;
    Widget row(String label, String value, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style ?? text.bodyMedium)),
          Text(value, style: style ?? text.bodyMedium),
        ],
      ),
    );
    Widget field(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 84, child: Text(label, style: text.bodyMedium)),
          Expanded(
            child: Text(
              value,
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: width,
        color: theme.colorScheme.surface,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '꽃다발 주문서',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Container(
              height: 380,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(12),
              color: bouquet.wrap.scene,
              child: BouquetPicture(bouquet: bouquet),
            ),
            const SizedBox(height: 16),
            if (date.isNotEmpty) field('받는 날', date),
            if (note.isNotEmpty) field('요청 사항', note),
            if (substitution.isNotEmpty) field('꽃이 없으면', substitution),
            if (date.isNotEmpty || note.isNotEmpty || substitution.isNotEmpty)
              const Divider(),
            for (final f in kindsIn(bouquet))
              row(
                '${f.name} ${bouquet.countOf(f)}송이',
                formatWon(bouquet.countOf(f) * (shop?.priceOf(f) ?? f.price)),
              ),
            row(
              '포장지, ${bouquet.wrap.name}',
              formatWon(shop?.wrapPrice(bouquet.wrap) ?? bouquet.wrap.price),
            ),
            row(
              '리본, ${bouquet.ribbon.name}',
              formatWon(
                shop?.ribbonPrice(bouquet.ribbon) ?? bouquet.ribbon.price,
              ),
            ),
            row(
              '제작비, ${bouquet.size.label} 크기',
              formatWon(
                shop?.laborPrice(bouquet.size) ?? bouquet.size.laborPrice,
              ),
            ),
            const Divider(),
            row(
              '${own ? shop!.name : '예시'} 가격, 총 ${bouquet.stems.length}송이',
              formatWon(shop?.quote(bouquet) ?? bouquet.totalPrice),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              !own
                  ? '이해를 돕는 예시 가격이에요. 실제 가격은 꽃집에 물어보세요.'
                  : '꽃이 바뀌거나 계절이 달라지면 가격도 달라질 수 있어요.',
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
