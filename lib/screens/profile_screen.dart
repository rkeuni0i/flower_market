import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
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
        listenable: market,
        builder: (context, _) {
          final posts = market.posts.where((p) => p.mine).toList();
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 6, bottom: 12),
                child: Text('내 정보', style: titleStyle),
              ),
              Panel(
                onTap: () => _rename(context),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        market.nickname.isEmpty
                            ? '아직 닉네임이 없어요'
                            : market.nickname,
                        style: strongStyle,
                      ),
                    ),
                    Text(
                      market.nickname.isEmpty ? '정하기' : '바꾸기',
                      style: noteStyle,
                    ),
                  ],
                ),
              ),
              const _Heading('내가 올린 꽃다발'),
              if (posts.isEmpty)
                const Text('둘러보기에 올린 꽃다발이 여기에 모여요.', style: noteStyle),
              for (final p in posts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    onTap: () => openPage<void>(
                      context,
                      PostScreen(store: store, market: market, postId: p.id),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 60,
                          height: 72,
                          child: BouquetTile(bouquet: p.bouquet, radius: 6),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.title, style: strongStyle),
                              Text(
                                '좋아요 ${p.totalLikes}, 댓글 ${market.commentsOf(p).length}',
                                style: noteStyle,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton(
                    onPressed: () => _reset(context),
                    child: const Text('내 활동 모두 지우기'),
                  ),
                  OutlinedButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: '꽃다발 만들기',
                    ),
                    child: const Text('오픈소스 라이선스'),
                  ),
                ],
              ),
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
    padding: const EdgeInsets.fromLTRB(6, 24, 6, 10),
    child: Text(text, style: headingStyle),
  );
}
