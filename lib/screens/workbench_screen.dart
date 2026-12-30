import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/catalog.dart';
import '../models/flower_info.dart';
import '../models/samples.dart';
import '../theme.dart';
import '../widgets/bouquet_picture.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/material_tray.dart';
import '../widgets/name_dialog.dart';
import 'composer_screen.dart';
import 'publish_screen.dart';
import 'recommend_screen.dart';

enum _Action { rename, duplicate, publish, delete }

/// 만든 꽃다발을 모아 보는 첫 화면.
class WorkbenchScreen extends StatefulWidget {
  const WorkbenchScreen({
    super.key,
    required this.store,
    required this.market,
    this.openDraftAfter,
    this.headingKey,
  });

  final DesignStore store;
  final MarketStore market;
  final Future<void>? openDraftAfter;

  /// 다른 메뉴에서 작업대 제목으로 바로 올 때 쓴다.
  final Key? headingKey;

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
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await widget.openDraftAfter;
        if (mounted) {
          _open(draft.designId, draft.bouquet, shopId: draft.shopId);
        }
      });
    }
  }

  void _open(String? id, Map<String, Object?>? bouquet, {String? shopId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ComposerScreen(
          store: _store,
          market: widget.market,
          designId: id,
          initial: bouquet,
          shopId: shopId,
        ),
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
      case _Action.publish:
        final done = await openPage<bool>(
          context,
          PublishScreen(
            store: _store,
            market: widget.market,
            designId: design.id,
          ),
        );
        if (done == true) _message('둘러보기에 올렸어요');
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
      floatingActionButton: _QuickButton(
        onTap: () => openPage<void>(
          context,
          RecommendScreen(store: _store, market: widget.market),
        ),
      ),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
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
                    20,
                    0,
                    20,
                    8 + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) => SliverList.list(
                      children: _rows(cards, constraints.crossAxisExtent),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _season()),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 사진 아래에 이름과 가격을 둔 카드를 나란히 놓는다.
  List<Widget> _rows(List<Widget> cards, double width) {
    const gap = 10.0;
    final columns = (width / 200).floor().clamp(2, 5);
    return [
      for (var i = 0; i < cards.length; i += columns)
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: gap),
                Expanded(
                  child: i + c < cards.length ? cards[i + c] : const SizedBox(),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  Widget _header(bool empty) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Hero(onStart: () => _open(null, null)),
      Padding(
        key: widget.headingKey,
        padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
        child: SectionTitle(
          '작업대',
          eyebrow: empty ? '예시를 열어 마음대로 바꿔 보세요' : '이어서 만들어 볼까요?',
        ),
      ),
    ],
  );

  /// 지금 구하기 쉬운 꽃을 옆으로 밀어 보고, 고르면 그 꽃으로 시작한다.
  Widget _season() {
    final month = DateTime.now().month;
    final items = [
      ...flowers.where(
        (f) =>
            f.kind == FlowerKind.flower &&
            f.info.season != null &&
            f.inSeason(month),
      ),
    ];
    // 제철이 막 시작된 꽃부터 보여 준다. 같은 달이면 목록 순서를 지킨다.
    int age(Flower f) => (month - f.info.season!.$1) % 12;
    final order = {for (final (i, f) in items.indexed) f: i};
    items.sort((a, b) {
      final diff = age(a) - age(b);
      return diff != 0 ? diff : order[a]! - order[b]!;
    });
    if (items.isEmpty) return const SizedBox(height: 90);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: SectionTitle(
              '$month월에 예쁜 꽃',
              eyebrow: '한 송이부터 시작해 보세요. 가격은 예시예요',
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final f in items)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _FlowerCard(
                      flower: f,
                      onTap: () => _open(null, (Bouquet()..add(f)).toJson()),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 0.8,
          child: Material(
            color: colors.scene,
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    label: '$name 열기',
                    button: true,
                    child: InkWell(
                      onTap: onOpen,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                        child: Center(child: BouquetPicture(bouquet: bouquet)),
                      ),
                    ),
                  ),
                ),
                if (onAction != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: PopupMenuButton<_Action>(
                      tooltip: '$name 메뉴',
                      iconColor: colors.ink,
                      onSelected: onAction,
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: _Action.rename,
                          child: Text('이름 바꾸기'),
                        ),
                        PopupMenuItem(
                          value: _Action.duplicate,
                          child: Text('복제'),
                        ),
                        PopupMenuItem(
                          value: _Action.publish,
                          child: Text('둘러보기에 올리기'),
                        ),
                        PopupMenuItem(value: _Action.delete, child: Text('삭제')),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.35),
                  ),
                ),
                Text(
                  formatWon(bouquet.totalPrice),
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text('${bouquet.stems.length}송이, 예시 가격', style: noteStyle),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 화면을 가득 채운 첫 장면.
class _Hero extends StatelessWidget {
  const _Hero({required this.onStart});

  final VoidCallback onStart;

  static final _bouquet = buildSample(samples.last);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final tall = size.height > size.width;
    final height = tall ? (size.height * 0.68).clamp(440.0, 640.0) : 420.0;
    return Container(
      color: _bouquet.wrap.scene,
      width: double.infinity,
      constraints: BoxConstraints(minHeight: height),
      child: Stack(
        children: [
          // 넓은 화면에서는 글자 옆에, 세로 화면에서는 뒤에 크게 놓는다.
          Positioned(
            top: tall ? 40 : 10,
            bottom: tall ? 70 : 10,
            left: tall ? 10 : size.width * 0.4,
            right: tall ? -70 : 0,
            child: ExcludeSemantics(
              child: Center(child: BouquetPicture(bouquet: _bouquet)),
            ),
          ),
          if (tall)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.5, 0.85],
                    colors: [Color(0x00151515), Color(0xE6151515)],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 20,
            top: MediaQuery.paddingOf(context).top + 24,
            child: const Logo(height: 22, color: Colors.white),
          ),
          Container(
            constraints: BoxConstraints(minHeight: height),
            alignment: Alignment.bottomLeft,
            padding: const EdgeInsets.fromLTRB(20, 120, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '보면서 만드는 꽃다발',
                  style: TextStyle(fontSize: 14, color: Colors.white),
                ),
                const SizedBox(height: 6),
                const Text(
                  '한 송이씩\n내 마음대로',
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.28,
                    letterSpacing: -1,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: pop,
                    foregroundColor: ink,
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: onStart,
                  child: const Text('새 꽃다발'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FlowerCard extends StatelessWidget {
  const _FlowerCard({required this.flower, required this.onTap});

  final Flower flower;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 188,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: mist,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Stack(
              children: [
                Positioned.fill(child: FlowerPhoto(flower)),
                const Positioned(left: 8, bottom: 8, child: PopTag('제철')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            flower.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, height: 1.35),
          ),
          Text(
            formatWon(flower.price),
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 화면에 떠 있는 추천 버튼.
class _QuickButton extends StatelessWidget {
  const _QuickButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: ink,
    shape: const StadiumBorder(),
    elevation: 4,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18, 0, 12, 0),
              child: Text(
                '고르기 어렵다면',
                style: TextStyle(fontSize: 13, color: Colors.white),
              ),
            ),
            DecoratedBox(
              decoration: ShapeDecoration(color: pop, shape: StadiumBorder()),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                child: Text(
                  '추천받기',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
