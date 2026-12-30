import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/bouquet.dart';
import '../models/flower_info.dart';
import '../models/gift.dart';
import '../models/market.dart';
import '../widgets/common.dart';
import '../widgets/kakao_share.dart';
import '../widgets/logo.dart';
import 'publish_screen.dart';

// 공유 창이 없는 브라우저에서 메일 앱이 열리지 않게 한다.
Future<void> _shareLink(String link) => SharePlus.instance.share(
  ShareParams(uri: Uri.parse(link), mailToFallbackEnabled: false),
);

/// 메시지를 적어 선물 링크를 만든다.
class GiftFormScreen extends StatefulWidget {
  const GiftFormScreen({
    super.key,
    required this.bouquet,
    this.share = _shareLink,
    this.talk = kakaoShare,
  });

  /// [Bouquet.toJson]의 결과.
  final Map<String, Object?> bouquet;
  final Future<void> Function(String link) share;

  /// 카카오톡을 바로 연다. 쓸 수 없으면 null이고 공유 창으로 보낸다.
  final Future<void> Function(String title, String link)? talk;

  @override
  State<GiftFormScreen> createState() => _GiftFormScreenState();
}

class _GiftFormScreenState extends State<GiftFormScreen> {
  final _to = TextEditingController();
  final _from = TextEditingController();
  final _message = TextEditingController();

  Gift get _gift => Gift(
    bouquet: widget.bouquet,
    to: _to.text.trim(),
    from: _from.text.trim(),
    message: _message.text.trim(),
  );

  @override
  void initState() {
    super.initState();
    if (widget.talk != null) prepareKakaoShare();
  }

  @override
  void dispose() {
    _to.dispose();
    _from.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    try {
      await widget.share(_gift.link);
    } on Object catch (e) {
      // 브라우저가 던지는 오류는 Exception이 아닐 수 있다.
      debugPrint('선물 링크 공유 실패: $e');
      await _copy('링크를 복사했어요. 카카오톡에 붙여 넣어 주세요');
    }
  }

  Future<void> _talk() async {
    final gift = _gift;
    try {
      await widget.talk!(
        gift.from.isEmpty ? '꽃다발이 도착했어요' : '${gift.from}님이 꽃다발을 보냈어요',
        gift.link,
      );
    } on Object catch (e) {
      debugPrint('카카오톡 공유 실패: $e');
      await _copy('카카오톡을 열지 못했어요. 복사한 링크를 붙여 넣어 주세요');
    }
  }

  Future<void> _copy([String done = '링크를 복사했어요']) async {
    try {
      await Clipboard.setData(ClipboardData(text: _gift.link));
      if (mounted) showMessage(context, done);
    } on Object catch (e) {
      debugPrint('링크 복사 실패: $e');
      if (mounted) showMessage(context, '링크를 복사하지 못했어요');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('선물 링크')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        SizedBox(
          height: 240,
          child: BouquetTile(bouquet: widget.bouquet, radius: 6),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _to,
          maxLength: 20,
          decoration: const InputDecoration(labelText: '받는 사람 (선택)'),
        ),
        TextField(
          controller: _message,
          maxLength: 200,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(labelText: '메시지 (선택)'),
        ),
        TextField(
          controller: _from,
          maxLength: 20,
          decoration: const InputDecoration(labelText: '보내는 사람 (선택)'),
        ),
        const Text(
          '받는 사람은 앱 없이 꽃다발과 메시지, 꽃말, 관리법을 볼 수 있어요. '
          '링크를 가진 사람은 누구나 열 수 있으니 주소나 연락처는 적지 마세요.',
          style: noteStyle,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => openPage<void>(context, GiftScreen(gift: _gift)),
              child: const Text('미리 보기'),
            ),
            OutlinedButton(onPressed: _copy, child: const Text('링크 복사')),
            if (widget.talk != null)
              OutlinedButton(
                onPressed: _share,
                child: const Text('다른 앱으로 보내기'),
              ),
          ],
        ),
      ],
    ),
    bottomNavigationBar: widget.talk == null
        ? BottomAction(label: '링크 보내기', onPressed: _share)
        : BottomAction(label: '카카오톡으로 보내기', onPressed: _talk),
  );
}

/// 선물 링크를 받은 사람이 보는 화면.
class GiftScreen extends StatelessWidget {
  const GiftScreen({super.key, required this.gift});

  /// 읽을 수 없는 링크라면 null이다.
  final Gift? gift;

  @override
  Widget build(BuildContext context) {
    final gift = this.gift;
    if (gift == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              '선물 링크를 열 수 없어요. 링크가 잘리지 않았는지 보낸 사람에게 확인해 주세요.',
              style: bodyStyle,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final bouquet = bouquetOf(gift.bouquet);
    final kinds = kindsIn(bouquet);
    final meanings = kinds.where((f) => f.info.meaning != null);
    return Scaffold(
      appBar: AppBar(title: const Logo(height: 18)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 16),
            child: Text(
              gift.to.isEmpty ? '꽃다발이 도착했어요' : '${gift.to}에게',
              textAlign: TextAlign.center,
              style: titleStyle,
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AspectRatio(
                aspectRatio: 0.88,
                child: BouquetTile(bouquet: gift.bouquet, radius: 6),
              ),
            ),
          ),
          if (gift.message.isNotEmpty || gift.from.isNotEmpty) ...[
            const SizedBox(height: 14),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (gift.message.isNotEmpty)
                    Text(
                      gift.message,
                      style: headingStyle.copyWith(height: 1.6),
                    ),
                  if (gift.from.isNotEmpty)
                    Text(
                      '${gift.from} 드림',
                      textAlign: TextAlign.end,
                      style: noteStyle,
                    ),
                ],
              ),
            ),
          ],
          if (meanings.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text('담긴 꽃말', style: headingStyle),
            const SizedBox(height: 6),
            for (final f in meanings)
              Text('${f.name}: ${f.info.meaning}', style: bodyStyle),
          ],
          const SizedBox(height: 24),
          const Text('꽃을 받으면 이렇게 돌봐 주세요', style: headingStyle),
          const SizedBox(height: 6),
          for (final (i, tip) in careTips.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${i + 1}. $tip', style: bodyStyle),
            ),
          if (kinds.any((f) => f.id == 'lily')) ...[
            const SizedBox(height: 8),
            const SampleNotice(lilyWarning, tag: '주의'),
          ],
        ],
      ),
      bottomNavigationBar: BottomAction(
        label: '나도 꽃다발 만들기',
        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
      ),
    );
  }
}
