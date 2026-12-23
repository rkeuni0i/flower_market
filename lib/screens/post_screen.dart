import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/market.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'composer_screen.dart';
import 'publish_screen.dart';

const _reportReasons = [
  '다른 사람의 사진이나 글을 도용했어요',
  '욕설이나 혐오 표현이 있어요',
  '광고나 도배예요',
  '개인정보가 들어 있어요',
  '그 밖의 문제가 있어요',
];

enum _Menu { report, hide, block, delete }

/// 게시물 하나와 댓글.
class PostScreen extends StatefulWidget {
  const PostScreen({
    super.key,
    required this.store,
    required this.market,
    required this.postId,
  });

  final DesignStore store;
  final MarketStore market;
  final String postId;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _comment = TextEditingController();

  MarketStore get _market => widget.market;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(_Menu action, Post post) async {
    final Future<bool> job;
    final String message;
    switch (action) {
      case _Menu.report:
        final reason = await pickReason(
          context,
          title: '무엇이 문제인가요?',
          reasons: _reportReasons,
        );
        if (reason == null) return;
        job = _market.report(post.id, reason);
        message = '신고했어요. 이 글은 더 보이지 않아요';
      case _Menu.hide:
        job = _market.hide(post.id);
        message = '이 글을 숨겼어요';
      case _Menu.block:
        if (!await confirm(
          context,
          title: '${post.author}님을 차단할까요?',
          text: '이 사람의 글과 댓글이 모두 보이지 않아요. 내 정보에서 풀 수 있어요.',
          action: '차단',
        )) {
          return;
        }
        job = _market.block(post.authorId, post.author);
        message = '${post.author}님을 차단했어요';
      case _Menu.delete:
        if (!await confirm(
          context,
          title: '이 글을 지울까요?',
          text: '댓글과 좋아요도 함께 사라져요.',
          action: '지우기',
        )) {
          return;
        }
        job = _market.deletePost(post.id);
        message = '글을 지웠어요';
    }
    if (!mounted) return;
    if (await guardSave(context, job) && mounted) {
      showMessage(context, message);
      Navigator.pop(context);
    }
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    if (!await ensureNickname(context, _market) || !mounted) return;
    if (await guardSave(context, _market.comment(widget.postId, text))) {
      _comment.clear();
    }
  }

  Future<void> _commentMenu(Post post, Comment c) async {
    if (c.authorId == myId) {
      if (await confirm(
            context,
            title: '댓글을 지울까요?',
            text: c.text,
            action: '지우기',
          ) &&
          mounted) {
        await guardSave(context, _market.deleteComment(post.id, c.id));
      }
      return;
    }
    final reason = await pickReason(
      context,
      title: '댓글의 무엇이 문제인가요?',
      reasons: _reportReasons,
    );
    if (reason == null || !mounted) return;
    if (await guardSave(context, _market.report(c.id, reason)) && mounted) {
      showMessage(context, '신고했어요. 이 댓글은 더 보이지 않아요');
    }
  }

  void _use(Post post) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ComposerScreen(
        store: widget.store,
        market: _market,
        initial: post.bouquet,
        postId: post.mine ? null : post.id,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _market,
    builder: (context, _) {
      final post = _market.post(widget.postId);
      if (post == null) return const Scaffold();
      final bouquet = bouquetOf(post.bouquet);
      final comments = _market.commentsOf(post);
      final now = _market.clock();
      return Scaffold(
        appBar: AppBar(
          title: Text(post.author),
          actions: [
            PopupMenuButton<_Menu>(
              tooltip: '글 메뉴',
              onSelected: (a) => _run(a, post),
              itemBuilder: (_) => [
                if (post.mine)
                  const PopupMenuItem(value: _Menu.delete, child: Text('지우기'))
                else ...const [
                  PopupMenuItem(value: _Menu.report, child: Text('신고하기')),
                  PopupMenuItem(value: _Menu.hide, child: Text('이 글 숨기기')),
                  PopupMenuItem(value: _Menu.block, child: Text('이 사람 차단하기')),
                ],
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: AspectRatio(
                  aspectRatio: 0.95,
                  child: BouquetTile(bouquet: post.bouquet, radius: 6),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text(post.title, style: headingStyle)),
                TextButton.icon(
                  onPressed: () =>
                      guardSave(context, _market.toggleLike(post.id)),
                  icon: Icon(
                    post.liked ? Icons.favorite : Icons.favorite_border,
                    color: post.liked ? heart : null,
                    semanticLabel: post.liked ? '좋아요 취소' : '좋아요',
                  ),
                  label: Text('${post.totalLikes}'),
                ),
              ],
            ),
            Text(
              [
                post.occasion.label,
                formatAgo(post.at, now),
                if (post.orders > 0) '이 디자인으로 ${post.orders}번 주문',
              ].join(', '),
              style: noteStyle,
            ),
            if (post.text.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(post.text, style: bodyStyle),
            ],
            const SizedBox(height: 14),
            Panel(child: IngredientList(bouquet: bouquet)),
            const SizedBox(height: 22),
            Text('댓글 ${comments.length}', style: headingStyle),
            const SizedBox(height: 4),
            for (final c in comments)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c.author}, ${formatAgo(c.at, now)}',
                            style: noteStyle,
                          ),
                          Text(c.text, style: bodyStyle),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: c.authorId == myId ? '댓글 지우기' : '댓글 신고하기',
                      onPressed: () => _commentMenu(post, c),
                      icon: Icon(
                        c.authorId == myId ? Icons.close : Icons.outlined_flag,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            TextField(
              controller: _comment,
              maxLength: 100,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: '댓글 쓰기',
                suffixIcon: IconButton(
                  tooltip: '댓글 보내기',
                  onPressed: _send,
                  icon: const Icon(Icons.send),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomAction(
          label: '이 디자인으로 만들기 (${formatWon(bouquet.totalPrice)})',
          onPressed: () => _use(post),
        ),
      );
    },
  );
}
