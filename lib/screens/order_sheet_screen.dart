import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/bouquet.dart';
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
    this.share = _shareImage,
  });

  final Bouquet bouquet;
  final Future<void> Function(Uint8List png) share;

  @override
  State<OrderSheetScreen> createState() => _OrderSheetScreenState();
}

class _OrderSheetScreenState extends State<OrderSheetScreen> {
  final _sheetKey = GlobalKey();
  final _date = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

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
                const SizedBox(height: 12),
                FittedBox(
                  child: RepaintBoundary(
                    key: _sheetKey,
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_date, _note]),
                      builder: (context, _) => OrderSheet(
                        bouquet: widget.bouquet,
                        date: _date.text.trim(),
                        note: _note.text.trim(),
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
