import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/market.dart';
import '../widgets/common.dart';
import 'composer_screen.dart';
import 'order_form_screen.dart';

Map<String, String> swapNames(Order order) {
  String name(String id) =>
      flowers.where((f) => f.id == id).firstOrNull?.name ?? id;
  return {for (final e in order.swaps.entries) name(e.key): name(e.value)};
}

/// 고객이 보는 주문 한 건.
class OrderScreen extends StatelessWidget {
  const OrderScreen({
    super.key,
    required this.store,
    required this.market,
    required this.orderId,
  });

  final DesignStore store;
  final MarketStore market;
  final String orderId;

  Future<void> _cancel(BuildContext context) async {
    if (!await confirm(
          context,
          title: '주문을 취소할까요?',
          text: '아직 제작을 시작하지 않아서 바로 취소할 수 있어요.',
          action: '주문 취소',
        ) ||
        !context.mounted) {
      return;
    }
    await guardSave(context, market.cancel(orderId));
  }

  Future<void> _retry(BuildContext context, Order order) async {
    final pick = await openPage<ShopPick>(
      context,
      ShopPickScreen(market: market, bouquet: bouquetOf(order.bouquet)),
    );
    if (pick == null || !context.mounted) return;
    final id = pick.orderId;
    if (id == null) {
      await openPage<void>(
        context,
        ComposerScreen(
          store: store,
          market: market,
          initial: order.bouquet,
          shopId: pick.editShopId,
        ),
      );
      return;
    }
    await openPage<void>(
      context,
      OrderScreen(store: store, market: market, orderId: id),
    );
  }

  Future<void> _review(BuildContext context) async {
    final review = await showDialog<Review>(
      context: context,
      builder: (_) => const _ReviewDialog(),
    );
    if (review == null || !context.mounted) return;
    await guardSave(context, market.review(orderId, review));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: market,
    builder: (context, _) {
      final order = market.order(orderId);
      if (order == null) return const Scaffold();
      final shop = market.shop(order.shopId);
      return Scaffold(
        appBar: AppBar(title: Text('${shop.name} 주문')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            OrderProgress(status: order.status),
            if (order.reason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('꽃집이 알려 준 까닭: ${order.reason}', style: bodyStyle),
            ],
            const SizedBox(height: 16),
            DesignAndPhoto(order: order, height: 260),
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatPickup(order.pickup), style: strongStyle),
                  Text(formatWon(order.price), style: strongStyle),
                  const SizedBox(height: 8),
                  IngredientList(
                    bouquet: bouquetOf(order.bouquet),
                    swaps: swapNames(order),
                  ),
                  Text(
                    '꽃이 없을 때: ${order.substitution.label}',
                    style: noteStyle,
                  ),
                  if (order.card.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('카드: ${order.card}', style: bodyStyle),
                  ],
                  if (order.request.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('요청: ${order.request}', style: bodyStyle),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            ...switch (order.status) {
              OrderStatus.received => [
                const Text(
                  '예시라서 실제 꽃집이 답하지 않아요. 꽃집 탭의 사장님 화면에서 직접 접수해 볼 수 있어요.',
                  style: noteStyle,
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => _cancel(context),
                  child: const Text('주문 취소'),
                ),
              ],
              OrderStatus.rejected || OrderStatus.cancelled => [
                FilledButton(
                  onPressed: () => _retry(context, order),
                  child: const Text('다른 꽃집 찾기'),
                ),
              ],
              OrderStatus.done when order.review == null => [
                FilledButton(
                  onPressed: () => _review(context),
                  child: const Text('후기 쓰기'),
                ),
              ],
              OrderStatus.done => [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('내 후기', style: strongStyle),
                      Stars(order.review!.stars),
                      if (order.review!.text.isNotEmpty)
                        Text(order.review!.text, style: bodyStyle),
                    ],
                  ),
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

/// 접수부터 수령까지 어디쯤인지 보여 준다.
class OrderProgress extends StatelessWidget {
  const OrderProgress({super.key, required this.status});

  final OrderStatus status;

  static const _steps = ['접수', '제작', '완성', '수령'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(status.label, style: headingStyle),
        if (status.active) ...[
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (i, step) in _steps.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: i <= status.index
                                ? scheme.primary
                                : scheme.outlineVariant,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(step, maxLines: 1, style: noteStyle),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// 디자인과 완성 사진을 나란히 놓는다. 사진이 없으면 디자인만 보여 준다.
class DesignAndPhoto extends StatelessWidget {
  const DesignAndPhoto({super.key, required this.order, this.height = 150});

  final Order order;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, Widget child) => Expanded(
      child: Column(
        children: [
          SizedBox(height: height, width: double.infinity, child: child),
          const SizedBox(height: 4),
          Text(label, style: noteStyle),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        item('디자인', BouquetTile(bouquet: order.bouquet)),
        if (order.photo case final photo?) ...[
          const SizedBox(width: 10),
          item('완성 사진', _Photo(photo)),
        ],
      ],
    );
  }
}

class _Photo extends StatefulWidget {
  const _Photo(this.data);

  final String data;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  // 다시 그릴 때마다 풀면 사진이 깜빡인다.
  late Uint8List _bytes = base64Decode(widget.data);

  @override
  void didUpdateWidget(_Photo old) {
    super.didUpdateWidget(old);
    if (old.data != widget.data) _bytes = base64Decode(widget.data);
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: Image.memory(
      _bytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      semanticLabel: '꽃집이 보낸 완성 사진',
      errorBuilder: (_, _, _) =>
          const Center(child: Text('사진을 열 수 없어요', style: noteStyle)),
    ),
  );
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog();

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _text = TextEditingController();
  int _stars = 5;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('화면에서 본 꽃다발과 비슷했나요?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            child: Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '별 $i개',
                    isSelected: i <= _stars,
                    onPressed: () => setState(() => _stars = i),
                    icon: Icon(i <= _stars ? Icons.star : Icons.star_border),
                  ),
              ],
            ),
          ),
          TextField(
            controller: _text,
            maxLength: 150,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: '후기 (선택)'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('취소'),
      ),
      TextButton(
        onPressed: () =>
            Navigator.pop(context, (stars: _stars, text: _text.text.trim())),
        child: const Text('남기기'),
      ),
    ],
  );
}
