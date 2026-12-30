import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/account.dart';
import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/gift.dart';
import '../models/market.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/name_dialog.dart';
import 'order_screen.dart';
import 'owner_screen.dart';
import 'post_screen.dart';
import 'shops_screen.dart' show OrderCard;

const _noLikes = '둘러보기에서 하트를 누르면 여기에 모여요.';
const _noPosts = '둘러보기에 올린 꽃다발이 여기에 모여요.';

/// 닉네임, 내가 올린 글, 차단 목록, 데이터 지우기.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.store,
    required this.market,
    this.account,
    required this.onDesigns,
  });

  final DesignStore store;
  final MarketStore market;

  /// 서버를 쓸 수 없으면 null이다.
  final Account? account;

  bool get _signedIn => account?.signedIn ?? false;

  /// 저장한 꽃다발이 있는 작업대로 간다.
  final VoidCallback onDesigns;

  void _openOrders(BuildContext context) => openPage<void>(
    context,
    // 하나뿐이면 목록을 거치지 않는다.
    switch (market.myOrders) {
      [final only] => OrderScreen(
        store: store,
        market: market,
        orderId: only.id,
      ),
      _ => _ListPage(
        title: '내 주문',
        empty: '꽃다발을 완성하고 꽃집에 맡기면 여기에 모여요.',
        market: market,
        items: () => _orderCards(market.myOrders),
      ),
    },
  );

  void _openPosts(
    BuildContext context,
    String title,
    String empty,
    bool Function(Post) test,
  ) => openPage<void>(
    context,
    _ListPage(
      title: title,
      empty: empty,
      market: market,
      items: () {
        final posts = market.posts.where(test).toList();
        return [
          for (var i = 0; i < posts.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _PostItem(store, market, posts[i], 210)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < posts.length
                        ? _PostItem(store, market, posts[i + 1], 210)
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
        ];
      },
    ),
  );

  List<Widget> _orderCards(Iterable<Order> orders) => [
    for (final o in orders)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Builder(
          builder: (context) => OrderCard(
            order: o,
            title: market.shop(o.shopId).name,
            onTap: () => openPage<void>(
              context,
              OrderScreen(store: store, market: market, orderId: o.id),
            ),
          ),
        ),
      ),
  ];

  Future<void> _rename(BuildContext context) async {
    final name = await askDesignName(
      context,
      title: '닉네임 정하기',
      initial: market.nickname,
    );
    if (name == null || !context.mounted) return;
    if (_signedIn && !await guardSave(context, account!.setNickname(name)) ||
        !context.mounted) {
      return;
    }
    await guardSave(context, market.setNickname(name));
  }

  Future<void> _reset(BuildContext context) async {
    if (!await confirm(
          context,
          title: '내 활동을 모두 지울까요?',
          text: '닉네임, 올린 글, 댓글, 좋아요, 주문, 차단 목록이 사라지고 되돌릴 수 없어요. 작업대의 꽃다발은 남아요.',
          action: '모두 지우기',
        ) ||
        !context.mounted) {
      return;
    }
    if (await guardSave(context, market.reset()) && context.mounted) {
      showMessage(context, '내 활동을 모두 지웠어요');
    }
  }

  Future<void> _signOut(BuildContext context) async {
    if (!await confirm(
          context,
          title: '로그아웃할까요?',
          text: '서버에 보관한 꽃다발은 이 기기에서 보이지 않다가, 다시 로그인하면 돌아와요.',
          action: '로그아웃',
        ) ||
        !context.mounted) {
      return;
    }
    final done = await account!.signOut();
    if (context.mounted) {
      showMessage(context, done ? '로그아웃했어요' : '로그아웃하지 못했어요. 다시 시도해 주세요');
    }
  }

  Future<void> _leave(BuildContext context) async {
    if (!await confirm(
          context,
          title: 'oddbud에서 탈퇴할까요?',
          text: '회원 정보와 서버에 보관한 꽃다발을 지우고, 되돌릴 수 없어요. 이 기기에 있는 꽃다발은 남아요.',
          action: '탈퇴하기',
        ) ||
        !context.mounted) {
      return;
    }
    final done = await account!.leave();
    if (context.mounted) {
      showMessage(context, done ? '탈퇴했어요' : '탈퇴하지 못했어요. 다시 시도해 주세요');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([market, store, account]),
        builder: (context, _) {
          final posts = market.posts.where((p) => p.mine).toList();
          final liked = market.posts.where((p) => p.liked).toList();
          final named = market.nickname.isNotEmpty;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              const Text('내 정보', style: titleStyle),
              const SizedBox(height: 14),
              Material(
                color: ink,
                borderRadius: BorderRadius.circular(6),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => _rename(context),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                named ? market.nickname : '닉네임을 정해 주세요',
                                style: headingStyle.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              named ? '바꾸기' : '정하기',
                              style: strongStyle.copyWith(color: pop),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Row(
                        children: [
                          _Count('꽃다발', store.designs.length, onDesigns),
                          _Count(
                            '올린 글',
                            posts.length,
                            () => _openPosts(
                              context,
                              '내가 올린 꽃다발',
                              _noPosts,
                              (p) => p.mine,
                            ),
                          ),
                          _Count(
                            '좋아요',
                            liked.length,
                            () => _openPosts(
                              context,
                              '좋아요한 꽃다발',
                              _noLikes,
                              (p) => p.liked,
                            ),
                          ),
                          _Count(
                            '주문',
                            market.myOrders.length,
                            () => _openOrders(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (account case final account?) ...[
                const SizedBox(height: 10),
                _AccountPanel(account),
              ],
              if (market.myOrders.isNotEmpty) const _Heading('내 주문'),
              ..._orderCards(market.myOrders.take(3)),
              const _Heading('좋아요한 꽃다발'),
              if (liked.isEmpty)
                const Text(_noLikes, style: noteStyle)
              else
                _PostStrip(store: store, market: market, posts: liked),
              const _Heading('내가 올린 꽃다발'),
              if (posts.isEmpty)
                const Text(_noPosts, style: noteStyle)
              else
                _PostStrip(store: store, market: market, posts: posts),
              if (market.blocked.isNotEmpty) ...[
                const _Heading('차단한 사람'),
                for (final e in market.blocked.entries)
                  Row(
                    children: [
                      Expanded(child: Text(e.value, style: bodyStyle)),
                      TextButton(
                        onPressed: () =>
                            guardSave(context, market.unblock(e.key)),
                        child: const Text('차단 풀기'),
                      ),
                    ],
                  ),
              ],
              const _Heading('꽃집을 운영하시나요?'),
              Panel(
                onTap: () =>
                    openPage<void>(context, OwnerScreen(market: market)),
                child: const Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('사장님 화면 열기', style: strongStyle),
                          SizedBox(height: 2),
                          Text('주문을 받고, 남은 꽃과 포장지를 적어요.', style: noteStyle),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right),
                  ],
                ),
              ),
              const _Heading('내 데이터'),
              Text(
                '${_signedIn ? '꽃다발과 닉네임은 서버와 이 기기에 보관하고, 글과 주문은 아직 이 기기에만 저장돼요.' : '꽃다발, 글, 주문은 모두 이 기기에만 저장돼요.'} 앱이나 브라우저 데이터를 지우면 이 기기에만 있는 것은 사라져요. 내 위치는 저장하지 않고, 지도를 볼 때 보고 있는 지역만 지도 회사(카카오 또는 OpenStreetMap)에 전해져요.',
                style: noteStyle,
              ),
              const SizedBox(height: 10),
              _Line('개인정보처리방침', () async {
                final opened = await launchUrl(
                  privacyPage,
                  mode: LaunchMode.externalApplication,
                ).onError((_, _) => false);
                if (!opened && context.mounted) {
                  showMessage(context, '페이지를 열지 못했어요');
                }
              }),
              _Line(
                '오픈소스 라이선스',
                () => showLicensePage(
                  context: context,
                  applicationName: 'oddbud',
                ),
              ),
              _Line('내 활동 모두 지우기', () => _reset(context)),
              if (_signedIn) ...[
                _Line('로그아웃', () => _signOut(context)),
                _Line('회원 탈퇴', () => _leave(context)),
              ],
            ],
          );
        },
      ),
    ),
  );
}

/// 로그인 단추, 또는 꽃다발이 서버에 보관됐는지.
class _AccountPanel extends StatelessWidget {
  const _AccountPanel(this.account);

  final Account account;

  @override
  Widget build(BuildContext context) => Panel(
    child: account.signedIn
        ? Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('카카오로 로그인했어요', style: strongStyle),
                    const SizedBox(height: 2),
                    Text(switch (account.state) {
                      SyncState.working => '꽃다발을 서버와 맞추고 있어요',
                      SyncState.done => '꽃다발을 서버에 보관했어요',
                      SyncState.failed => '서버에 연결하지 못했어요. 꽃다발은 이 기기에 있어요',
                    }, style: noteStyle),
                  ],
                ),
              ),
              if (account.state == SyncState.failed)
                TextButton(onPressed: account.sync, child: const Text('다시 하기')),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('로그인하고 꽃다발 보관하기', style: strongStyle),
              const SizedBox(height: 2),
              const Text(
                '다른 기기에서도 이어서 만들 수 있어요. 카카오 회원번호, 닉네임, 저장한 꽃다발만 서버에 보관해요.',
                style: noteStyle,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                // 카카오가 정한 로그인 단추의 색.
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFEE500),
                  foregroundColor: const Color(0xD9000000),
                ),
                onPressed: () async {
                  if (!await account.signIn() && context.mounted) {
                    showMessage(context, '로그인 화면을 열지 못했어요. 다시 시도해 주세요');
                  }
                },
                icon: const Icon(Icons.chat_bubble, size: 18),
                label: const Text('카카오 로그인'),
              ),
            ],
          ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 34, 0, 12),
    child: SectionTitle(text),
  );
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.count, this.onTap);

  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      label: '$label $count개 보기',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$count', style: headingStyle.copyWith(color: Colors.white)),
              Text(
                label,
                style: noteStyle.copyWith(color: const Color(0xFFBDBDBD)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 내 정보의 숫자를 누르면 여는 목록.
class _ListPage extends StatelessWidget {
  const _ListPage({
    required this.title,
    required this.empty,
    required this.market,
    required this.items,
  });

  final String title;
  final String empty;
  final MarketStore market;
  final List<Widget> Function() items;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListenableBuilder(
      listenable: market,
      builder: (context, _) {
        final children = items();
        return ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: children.isEmpty
              ? [Text(empty, style: noteStyle)]
              : children,
        );
      },
    ),
  );
}

class _PostStrip extends StatelessWidget {
  const _PostStrip({
    required this.store,
    required this.market,
    required this.posts,
  });

  final DesignStore store;
  final MarketStore market;
  final List<Post> posts;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in posts)
          Container(
            width: 132,
            margin: const EdgeInsets.only(right: 10),
            child: _PostItem(store, market, p, 164),
          ),
      ],
    ),
  );
}

class _PostItem extends StatelessWidget {
  const _PostItem(this.store, this.market, this.post, this.height);

  final DesignStore store;
  final MarketStore market;
  final Post post;
  final double height;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => openPage<void>(
      context,
      PostScreen(store: store, market: market, postId: post.id),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: BouquetTile(bouquet: post.bouquet),
        ),
        const SizedBox(height: 8),
        Text(
          post.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: strongStyle,
        ),
        Text(
          '좋아요 ${post.totalLikes}, 댓글 ${market.commentsOf(post).length}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: noteStyle,
        ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.text, this.onTap);

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 54),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDEDED))),
      ),
      child: Row(
        children: [
          Expanded(child: Text(text, style: bodyStyle)),
          const Icon(Icons.chevron_right, size: 20),
        ],
      ),
    ),
  );
}
