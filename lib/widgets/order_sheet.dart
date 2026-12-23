import 'package:material_ui/material_ui.dart';

import '../models/bouquet.dart';
import 'bouquet_picture.dart';

/// 이미지로 만들어 꽃집에 보내는 주문서.
class OrderSheet extends StatelessWidget {
  const OrderSheet({
    super.key,
    required this.bouquet,
    this.date = '',
    this.note = '',
    this.substitution = '',
  });

  /// 화면 크기와 관계없이 같은 이미지가 나오도록 너비를 고정한다.
  static const width = 360.0;

  final Bouquet bouquet;
  final String date;
  final String note;

  /// 꽃이 없을 때 꽃집이 따를 규칙.
  final String substitution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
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
            for (final line in bouquet.flowerLines)
              row('${line.name} ${line.count}송이', formatWon(line.price)),
            row('포장지, ${bouquet.wrap.name}', formatWon(bouquet.wrap.price)),
            row('리본, ${bouquet.ribbon.name}', formatWon(bouquet.ribbon.price)),
            row(
              '제작비, ${bouquet.size.label} 크기',
              formatWon(bouquet.size.laborPrice),
            ),
            const Divider(),
            row(
              '예상 가격, 총 ${bouquet.stems.length}송이',
              formatWon(bouquet.totalPrice),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text('실제 가격은 꽃집과 계절에 따라 달라요.', style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}
