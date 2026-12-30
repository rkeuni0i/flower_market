import 'package:material_ui/material_ui.dart';

import '../data/account.dart';
import '../data/design_store.dart';
import '../data/market_store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'explore_screen.dart';
import 'profile_screen.dart';
import 'shops_screen.dart';
import 'workbench_screen.dart';

/// 하단 메뉴로 네 화면을 오간다.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.store,
    required this.market,
    this.account,
    this.openDraftAfter,
  });

  final DesignStore store;
  final MarketStore market;
  final Account? account;

  /// 선물 링크로 들어왔다면 그 화면이 닫힌 뒤에 만들던 꽃다발을 연다.
  final Future<void>? openDraftAfter;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    widget.account?.addListener(_onAccount);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onAccount());
  }

  @override
  void dispose() {
    widget.account?.removeListener(_onAccount);
    super.dispose();
  }

  void _onAccount() {
    if (mounted && (widget.account?.takeFailure() ?? false)) {
      showMessage(context, '로그인하지 못했어요. 다시 시도해 주세요');
    }
  }

  /// 처음 열 때만 만들어 시작을 늦추지 않는다.
  final _opened = {0};

  /// 작업대 제목. 내 정보에서 꽃다발 수를 누르면 여기로 온다.
  final _designs = GlobalKey();

  void _showDesigns() {
    setState(() => _index = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_designs.currentContext case final heading?) {
        Scrollable.ensureVisible(heading, alignment: 0.05);
      }
    });
  }

  Widget _page(int i) => switch (i) {
    0 => WorkbenchScreen(
      store: widget.store,
      market: widget.market,
      openDraftAfter: widget.openDraftAfter,
      headingKey: _designs,
    ),
    1 => ExploreScreen(store: widget.store, market: widget.market),
    2 => ShopsScreen(store: widget.store, market: widget.market),
    _ => ProfileScreen(
      store: widget.store,
      market: widget.market,
      account: widget.account,
      onDesigns: _showDesigns,
    ),
  };

  @override
  Widget build(BuildContext context) => PopScope(
    // 다른 메뉴에서 뒤로 가면 앱을 닫기 전에 작업대로 돌아온다.
    canPop: _index == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) setState(() => _index = 0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < 4; i++)
            _opened.contains(i) ? _page(i) : const SizedBox(),
        ],
      ),
      bottomNavigationBar: _BottomMenu(
        index: _index,
        onTap: (i) => setState(() {
          _index = i;
          _opened.add(i);
        }),
      ),
    ),
  );
}

/// 하단 메뉴.
class _BottomMenu extends StatelessWidget {
  const _BottomMenu({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.local_florist_outlined, Icons.local_florist, '만들기'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, '둘러보기'),
    (Icons.place_outlined, Icons.place, '꽃집'),
    (Icons.person_outline, Icons.person, '내 정보'),
  ];

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const Border(top: BorderSide(color: Color(0xFFE9E9E9))),
    child: SafeArea(
      top: false,
      // 좁은 메뉴 안에서 글자가 넘치지 않게 크기 한도를 둔다.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Row(
          children: [
            for (final (i, item) in _items.indexed)
              Expanded(child: _button(i, item)),
          ],
        ),
      ),
    ),
  );

  Widget _button(int i, (IconData, IconData, String) item) {
    final selected = i == index;
    final color = selected ? ink : const Color(0xFF757575);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => onTap(i),
        child: SizedBox(
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? item.$2 : item.$1, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                item.$3,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
