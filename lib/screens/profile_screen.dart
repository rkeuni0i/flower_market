import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/gift.dart';
import '../models/market.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/name_dialog.dart';
import 'owner_screen.dart';
import 'post_screen.dart';

/// 닉네임, 내가 올린 글, 차단 목록, 데이터 지우기.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.store, required this.market});

  final DesignStore store;
  final MarketStore market;

  Future<void> _rename(BuildContext context) async {
    final name = await askDesignName(
      context,
      title: '닉네임 정하기',
      initial: market.nickname,
    );
    if (name == null || !context.mounted) return;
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

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([market, store]),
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
                child: InkWell(
                  onTap: () => _rename(context),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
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
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            _Count('꽃다발', store.designs.length),
                            _Count('올린 글', posts.length),
                            _Count('좋아요', liked.length),
                            _Count('주문', market.myOrders.length),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const _Heading('좋아요한 꽃다발'),
              if (liked.isEmpty)
                const Text('둘러보기에서 하트를 누르면 여기에 모여요.', style: noteStyle)
              else
                _PostStrip(store: store, market: market, posts: liked),
              const _Heading('내가 올린 꽃다발'),
              if (posts.isEmpty)
                const Text('둘러보기에 올린 꽃다발이 여기에 모여요.', style: noteStyle)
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
              const Text(
                '꽃다발, 글, 주문은 모두 이 기기에만 저장돼요. 앱이나 브라우저 데이터를 지우면 함께 사라져요. 내 위치는 저장하지 않고, 지도를 볼 때 보고 있는 지역만 지도 회사(카카오 또는 OpenStreetMap)에 전해져요.',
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
            ],
          );
        },
      ),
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
  const _Count(this.label, this.count);

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Expanded(
    child: MergeSemantics(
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
            child: InkWell(
              onTap: () => openPage<void>(
                context,
                PostScreen(store: store, market: market, postId: p.id),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 164,
                    width: double.infinity,
                    child: BouquetTile(bouquet: p.bouquet),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: strongStyle,
                  ),
                  Text(
                    '좋아요 ${p.totalLikes}, 댓글 ${market.commentsOf(p).length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: noteStyle,
                  ),
                ],
              ),
            ),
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
