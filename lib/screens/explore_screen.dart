import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/flower_info.dart';
import '../models/market.dart';
import '../models/recommend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'post_screen.dart';
import 'publish_screen.dart';

enum _Sort {
  recent('최신순'),
  popular('좋아요순'),
  ordered('주문 많은 순');

  const _Sort(this.label);
  final String label;
}

enum _Price {
  under4('4만 원 이하', 0, 40000),
  under6('4~6만 원', 40001, 60000),
  over6('6만 원 이상', 60001, 1 << 30);

  const _Price(this.label, this.from, this.to);
  final String label;
  final int from;
  final int to;
}

/// 다른 사람이 만든 꽃다발을 둘러보는 화면.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, required this.store, required this.market});

  final DesignStore store;
  final MarketStore market;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  Occasion? _occasion;
  Tone? _tone;
  _Price? _price;
  var _sort = _Sort.recent;

  bool get _filtered => _occasion != null || _tone != null || _price != null;

  /// 두 송이 이상 들어간 색이면 그 색 꽃다발로 본다.
  bool _matches(Post p) {
    if (_occasion != null && p.occasion != _occasion) return false;
    if (_tone == null && _price == null) return true;
    final b = bouquetOf(p.bouquet);
    if (_price case final range?) {
      if (b.totalPrice < range.from || b.totalPrice > range.to) return false;
    }
    return _tone == null ||
        b.stems.where((s) => s.flower.info.tone == _tone).length >= 2;
  }

  List<Post> get _posts {
    final posts = widget.market.posts.where(_matches).toList();
    switch (_sort) {
      case _Sort.recent:
        break;
      case _Sort.popular:
        posts.sort((a, b) => b.totalLikes.compareTo(a.totalLikes));
      case _Sort.ordered:
        posts.sort((a, b) => b.orders.compareTo(a.orders));
    }
    return posts;
  }

  Future<void> _publish() async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PublishScreen(store: widget.store, market: widget.market),
      ),
    );
    if (done != true || !mounted) return;
    setState(() {
      _occasion = null;
      _tone = null;
      _price = null;
      _sort = _Sort.recent;
    });
    showMessage(context, '꽃다발을 올렸어요');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: widget.market,
        builder: (context, _) {
          final posts = _posts;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Row(
                    children: [
                      const Expanded(child: Text('둘러보기', style: titleStyle)),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: _publish,
                        child: const Text('올리기'),
                      ),
                    ],
                  ),
                ),
              ),
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: SampleNotice(
                    '지금 보이는 글은 예시예요. 내가 올린 글도 아직 이 기기에서만 보여요.',
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Choices<Occasion?>(
                  scroll: true,
                  values: const [null, ...Occasion.values],
                  selected: _occasion,
                  label: (o) => o?.label ?? '모든 상황',
                  onSelected: (o) => setState(() => _occasion = o),
                ),
              ),
              SliverToBoxAdapter(child: _menus()),
              if (posts.isEmpty)
                SliverToBoxAdapter(child: _empty())
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: SliverLayoutBuilder(
                    builder: (_, box) => SliverToBoxAdapter(
                      child: _masonry(
                        posts,
                        (box.crossAxisExtent / 210).floor().clamp(2, 5),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  /// 높이가 서로 다른 카드를 엇갈려 쌓는다.
  Widget _masonry(List<Post> posts, int columns) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var c = 0; c < columns; c++) ...[
        if (c > 0) const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: [
              for (var i = c; i < posts.length; i += columns)
                _PostCard(
                  key: ValueKey(posts[i].id),
                  post: posts[i],
                  aspect: (i ~/ columns + c).isEven ? 0.68 : 0.86,
                  onTap: () => openPage<void>(
                    context,
                    PostScreen(
                      store: widget.store,
                      market: widget.market,
                      postId: posts[i].id,
                    ),
                  ),
                  onLike: () =>
                      guardSave(context, widget.market.toggleLike(posts[i].id)),
                ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _menus() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
    child: Wrap(
      children: [
        _Menu<Tone?>(
          values: const [null, ...Tone.values],
          selected: _tone,
          label: (t) => t?.label ?? '모든 색',
          onSelected: (t) => setState(() => _tone = t),
        ),
        _Menu<_Price?>(
          values: const [null, ..._Price.values],
          selected: _price,
          label: (p) => p?.label ?? '모든 가격',
          onSelected: (p) => setState(() => _price = p),
        ),
        _Menu<_Sort>(
          values: _Sort.values,
          selected: _sort,
          label: (s) => s.label,
          onSelected: (s) => setState(() => _sort = s),
        ),
      ],
    ),
  );

  Widget _empty() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
    child: Column(
      children: [
        Text(
          _filtered ? '조건에 맞는 꽃다발이 아직 없어요.' : '볼 수 있는 꽃다발이 없어요.',
          style: bodyStyle,
          textAlign: TextAlign.center,
        ),
        if (_filtered)
          TextButton(
            onPressed: () => setState(() {
              _occasion = null;
              _tone = null;
              _price = null;
            }),
            child: const Text('조건 지우기'),
          ),
      ],
    ),
  );
}

class _Menu<T> extends StatelessWidget {
  const _Menu({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      for (final v in values)
        MenuItemButton(
          leadingIcon: Icon(v == selected ? Icons.check : null, size: 18),
          onPressed: () => onSelected(v),
          child: Text(label(v)),
        ),
    ],
    builder: (context, menu, _) => TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 14),
      ),
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label(selected)),
          const Icon(Icons.keyboard_arrow_down, size: 18),
        ],
      ),
    ),
  );
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    super.key,
    required this.post,
    required this.aspect,
    required this.onTap,
    required this.onLike,
  });

  final Post post;
  final double aspect;
  final VoidCallback onTap;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            AspectRatio(
              aspectRatio: aspect,
              child: BouquetTile(bouquet: post.bouquet, radius: 6),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: IconButton(
                tooltip: post.liked
                    ? '${post.title} 좋아요 취소'
                    : '${post.title} 좋아요',
                isSelected: post.liked,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xE6FFFFFF),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(56, 40),
                ),
                onPressed: onLike,
                icon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      post.liked ? Icons.favorite : Icons.favorite_border,
                      size: 18,
                      color: post.liked ? heart : ink,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.totalLikes}',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: strongStyle,
              ),
              Text(
                '${post.author}, 예시 ${formatWon(bouquetOf(post.bouquet).totalPrice)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: noteStyle,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
