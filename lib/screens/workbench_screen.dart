import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../models/bouquet.dart';
import '../models/samples.dart';
import '../theme.dart';
import '../widgets/bouquet_picture.dart';
import '../widgets/name_dialog.dart';
import 'composer_screen.dart';

enum _Action { rename, duplicate, delete }

/// 만든 꽃다발을 모아 보는 첫 화면.
class WorkbenchScreen extends StatefulWidget {
  const WorkbenchScreen({super.key, required this.store});

  final DesignStore store;

  @override
  State<WorkbenchScreen> createState() => _WorkbenchScreenState();
}

class _WorkbenchScreenState extends State<WorkbenchScreen> {
  DesignStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    // 만들다가 앱이 꺼졌다면 바로 이어서 보여 준다.
    if (_store.draft case final draft?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(draft.designId, draft.bouquet);
      });
    }
  }

  void _open(String? id, Map<String, Object?>? bouquet) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ComposerScreen(store: _store, designId: id, initial: bouquet),
      ),
    );
  }

  void _message(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), action: action, persist: false),
      );
  }

  Future<void> _run(_Action action, Design design) async {
    switch (action) {
      case _Action.rename:
        final name = await askDesignName(
          context,
          title: '이름 바꾸기',
          initial: design.name,
        );
        if (name == null) return;
        if (!await _store.save(design.renamed(name))) {
          _message('이름을 바꾸지 못했어요. 다시 시도해 주세요');
        }
      case _Action.duplicate:
        final copy = Design.create(
          '${design.name} 사본',
          Bouquet()..load(design.bouquet),
        );
        if (!await _store.save(copy)) _message('복제하지 못했어요. 다시 시도해 주세요');
      case _Action.delete:
        if (!await _store.delete(design.id)) {
          _message('삭제하지 못했어요. 다시 시도해 주세요');
          return;
        }
        _message(
          '‘${design.name}’ 삭제했어요',
          action: SnackBarAction(
            label: '되돌리기',
            onPressed: () => _store.save(design),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final designs = _store.designs;
            final cards = designs.isEmpty
                ? [for (final s in samples) _sampleCard(s, buildSample(s))]
                : [for (final d in designs) _designCard(d)];
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header(designs.isEmpty)),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) => SliverList.list(
                      children: _rows(cards, constraints.crossAxisExtent),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 가장 최근 꽃다발은 크게, 나머지는 나란히 놓는다.
  List<Widget> _rows(List<Widget> cards, double width) {
    const gap = 12.0;
    final columns = (width / 200).floor().clamp(2, 5);
    final wide = columns > 2;
    final rest = wide ? cards : cards.skip(1).toList();
    return [
      if (!wide) AspectRatio(aspectRatio: 0.88, child: cards.first),
      if (!wide) const SizedBox(height: gap),
      for (var i = 0; i < rest.length; i += columns)
        Padding(
          padding: const EdgeInsets.only(bottom: gap),
          child: Row(
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: gap),
                Expanded(
                  child: i + c < rest.length
                      ? AspectRatio(aspectRatio: 0.69, child: rest[i + c])
                      : const SizedBox(),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  Widget _header(bool empty) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 14, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '작업대',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              onPressed: () => _open(null, null),
              child: const Text('새 꽃다발'),
            ),
          ],
        ),
        if (empty)
          const Padding(
            padding: EdgeInsets.only(top: 6, right: 6),
            child: Text(
              '아직 저장한 꽃다발이 없어요. 예시를 열어 바꿔 보세요.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
          ),
      ],
    ),
  );

  Widget _sampleCard(Sample sample, Bouquet bouquet) => _BouquetCard(
    key: ValueKey(sample.name),
    name: sample.name,
    bouquet: bouquet,
    onOpen: () => _open(null, bouquet.toJson()),
  );

  Widget _designCard(Design design) => _BouquetCard(
    key: ValueKey(design.id),
    name: design.name,
    bouquet: Bouquet()..load(design.bouquet),
    onOpen: () => _open(design.id, design.bouquet),
    onAction: (action) => _run(action, design),
  );
}

class _BouquetCard extends StatelessWidget {
  const _BouquetCard({
    super.key,
    required this.name,
    required this.bouquet,
    required this.onOpen,
    this.onAction,
  });

  final String name;
  final Bouquet bouquet;
  final VoidCallback onOpen;
  final ValueChanged<_Action>? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = SceneColors.of(bouquet.wrap);
    return Material(
      color: colors.scene,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 16, 10, 0),
                    child: Center(child: BouquetPicture(bouquet: bouquet)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                      Text(
                        '${bouquet.stems.length}송이, ${formatWon(bouquet.totalPrice)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: colors.ink.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (onAction != null)
              Positioned(
                right: 2,
                top: 2,
                child: PopupMenuButton<_Action>(
                  tooltip: '$name 메뉴',
                  iconColor: colors.ink,
                  onSelected: onAction,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: _Action.rename, child: Text('이름 바꾸기')),
                    PopupMenuItem(value: _Action.duplicate, child: Text('복제')),
                    PopupMenuItem(value: _Action.delete, child: Text('삭제')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
