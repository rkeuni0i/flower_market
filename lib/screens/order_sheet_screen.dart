import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/bouquet.dart';
import '../models/flower_info.dart';
import '../models/gift.dart';
import '../models/market.dart';
import '../widgets/common.dart';
import '../widgets/order_sheet.dart';

Future<void> _shareImage(Uint8List png) => SharePlus.instance.share(
  ShareParams(
    files: [XFile.fromData(png, mimeType: 'image/png')],
    fileNameOverrides: const ['bouquet_order.png'],
  ),
);

/// 꽃집에 보낼 주문서를 확인하고 이미지로 공유한다.
class OrderSheetScreen extends StatefulWidget {
  const OrderSheetScreen({
    super.key,
    required this.bouquet,
    this.shop,
    this.share = _shareImage,
  });

  final Bouquet bouquet;

  /// 이 꽃집 재료로 만들었으면 그 꽃집의 가격을 적는다.
  final Shop? shop;
  final Future<void> Function(Uint8List png) share;

  @override
  State<OrderSheetScreen> createState() => _OrderSheetScreenState();
}

class _OrderSheetScreenState extends State<OrderSheetScreen> {
  final _sheetKey = GlobalKey();
  final _date = TextEditingController();
  final _note = TextEditingController();
  var _rule = Substitution.sameTone;
  bool _busy = false;

  /// 지금 구하기 어려울 수 있는 꽃.
  late final _late = [
    for (final f in kindsIn(widget.bouquet))
      if (!f.inSeason(DateTime.now().month)) f.name,
  ];

  @override
  void dispose() {
    _date.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final sheet =
          _sheetKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await sheet.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await widget.share(data!.buffer.asUint8List());
    } on Object catch (e) {
      // 브라우저가 던지는 오류는 Exception이 아닐 수 있다.
      debugPrint('주문서 공유 실패: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('주문서를 공유하지 못했어요. 다시 시도해 주세요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('주문서')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: OrderSheet.width),
            child: Column(
              children: [
                TextField(
                  controller: _date,
                  maxLength: 30,
                  decoration: const InputDecoration(
                    labelText: '받는 날 (선택)',
                    hintText: '예: 12월 24일 오후 3시',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _note,
                  maxLength: 100,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '요청 사항 (선택)',
                    hintText: '예: 리본은 짧게 묶어 주세요',
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('꽃이 없을 때 어떻게 할까요?', style: strongStyle),
                      const SizedBox(height: 6),
                      Choices<Substitution>(
                        values: Substitution.values,
                        selected: _rule,
                        label: (r) => r.label,
                        onSelected: (r) => setState(() => _rule = r),
                      ),
                      if (_late.isNotEmpty)
                        Text(
                          '지금은 제철이 아니라 구하기 어려울 수 있어요: ${_late.join(', ')}',
                          style: noteStyle,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FittedBox(
                  child: RepaintBoundary(
                    key: _sheetKey,
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_date, _note]),
                      builder: (context, _) => OrderSheet(
                        bouquet: widget.bouquet,
                        shop: widget.shop,
                        date: _date.text.trim(),
                        note: _note.text.trim(),
                        substitution: _rule.label,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: FilledButton.icon(
              onPressed: _busy ? null : _share,
              icon: const Icon(Icons.share),
              label: Text(_busy ? '이미지 만드는 중' : '이미지로 공유'),
            ),
          ),
        ),
      ),
    );
  }
}
