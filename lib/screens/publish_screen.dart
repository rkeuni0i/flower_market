import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/market.dart';
import '../models/recommend.dart';
import '../widgets/common.dart';
import '../widgets/name_dialog.dart';

/// 저장한 꽃다발을 커뮤니티에 올린다. 올렸으면 true를 돌려준다.
class PublishScreen extends StatefulWidget {
  const PublishScreen({
    super.key,
    required this.store,
    required this.market,
    this.designId,
  });

  final DesignStore store;
  final MarketStore market;

  /// 미리 골라 둘 꽃다발.
  final String? designId;

  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  late final _designs = widget.store.designs
      .where((d) => (d.bouquet['stems']! as List).isNotEmpty)
      .toList();
  late Design? _design =
      _designs.where((d) => d.id == widget.designId).firstOrNull ??
      _designs.firstOrNull;
  late final _title = TextEditingController(text: _design?.name);
  final _text = TextEditingController();
  var _occasion = Occasion.daily;
  late bool _agreed = widget.market.agreed;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final market = widget.market;
    if (!await ensureNickname(context, market) || !mounted) return;
    setState(() => _busy = true);
    var saved = market.agreed || await guardSave(context, market.agree());
    if (saved && mounted) {
      saved = await guardSave(
        context,
        market.publish(
          title: _title.text.trim(),
          text: _text.text.trim(),
          occasion: _occasion,
          bouquet: bouquetOf(_design!.bouquet),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final ready =
        _design != null && _agreed && !_busy && _title.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('꽃다발 올리기')),
      body: _design == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  '먼저 꽃다발을 만들어 저장해 주세요.',
                  style: bodyStyle,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                SizedBox(
                  height: 132,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [for (final d in _designs) _pick(d)],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  maxLength: 20,
                  decoration: const InputDecoration(labelText: '제목'),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: _text,
                  maxLength: 200,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: '이야기 (선택)',
                    hintText: '누구를 위해 만들었나요?',
                  ),
                ),
                const SizedBox(height: 8),
                const Text('어떤 날의 꽃인가요?', style: strongStyle),
                const SizedBox(height: 8),
                Choices<Occasion>(
                  values: Occasion.values,
                  selected: _occasion,
                  label: (o) => o.label,
                  onSelected: (o) => setState(() => _occasion = o),
                ),
                if (!widget.market.agreed) ...[
                  const SizedBox(height: 12),
                  const Panel(
                    child: Text(
                      '함께 지켜 주세요\n'
                      '• 다른 사람의 이름, 연락처, 주소를 적지 않아요.\n'
                      '• 욕설, 혐오, 광고를 올리지 않아요.\n'
                      '• 신고된 글은 가려지거나 지워질 수 있어요.',
                      style: bodyStyle,
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _agreed,
                    onChanged: (v) => setState(() => _agreed = v!),
                    title: const Text('커뮤니티 약속에 동의해요', style: bodyStyle),
                  ),
                ],
              ],
            ),
      bottomNavigationBar: _design == null
          ? null
          : BottomAction(label: '올리기', onPressed: ready ? _submit : null),
    );
  }

  Widget _pick(Design d) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      label: d.name,
      button: true,
      selected: d == _design,
      child: GestureDetector(
        onTap: () => setState(() {
          // 제목을 직접 고치지 않았다면 고른 꽃다발 이름을 따라간다.
          if (_title.text == _design?.name) _title.text = d.name;
          _design = d;
        }),
        child: Container(
          width: 104,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              width: 2,
              color: d == _design
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
            ),
          ),
          child: BouquetTile(bouquet: d.bouquet, radius: 6),
        ),
      ),
    ),
  );
}

/// 화면 아래에 고정된 큰 버튼.
class BottomAction extends StatelessWidget {
  const BottomAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.top,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? top;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?top,
            FilledButton(onPressed: onPressed, child: Text(label)),
          ],
        ),
      ),
    ),
  );
}

/// 닉네임이 없으면 묻는다. 정하지 않으면 false다.
Future<bool> ensureNickname(BuildContext context, MarketStore market) async {
  if (market.nickname.isNotEmpty) return true;
  final name = await askDesignName(context, title: '닉네임 정하기', initial: '');
  if (name == null || !context.mounted) return false;
  return guardSave(context, market.setNickname(name));
}
