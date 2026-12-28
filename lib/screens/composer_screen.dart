import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../data/market_store.dart';
import '../models/bouquet.dart';
import '../models/market.dart';
import '../theme.dart';
import '../widgets/bouquet_canvas.dart';
import '../widgets/common.dart';
import '../widgets/material_tray.dart';
import '../widgets/name_dialog.dart';
import 'gift_screen.dart';
import 'order_form_screen.dart';
import 'order_screen.dart';
import 'order_sheet_screen.dart';
import 'publish_screen.dart';
import 'recommend_screen.dart';

enum _Next { sheet, shop, gift, publish }

/// 꽃다발을 만들고 고치는 화면.
class ComposerScreen extends StatefulWidget {
  const ComposerScreen({
    super.key,
    required this.store,
    required this.market,
    this.designId,
    this.initial,
    this.postId,
    this.shopId,
  });

  final DesignStore store;
  final MarketStore market;

  /// 저장된 꽃다발을 고칠 때의 번호.
  final String? designId;

  /// 처음에 보여 줄 꽃다발([Bouquet.toJson]). 없으면 빈 꽃다발이다.
  final Map<String, Object?>? initial;

  /// 둘러보기에서 가져온 디자인이면 원래 글 번호.
  final String? postId;

  /// 이 꽃집에 있는 재료로만 만든다.
  final String? shopId;

  @override
  State<ComposerScreen> createState() => _ComposerScreenState();
}

class _ComposerScreenState extends State<ComposerScreen> {
  final _bouquet = Bouquet();
  late final AppLifecycleListener _lifecycle;
  Timer? _draftTimer;
  String? _designId;

  /// 사용자가 손을 댔는지. 예시를 열어 보기만 한 것은 버려도 된다.
  bool _touched = false;

  late String? _shopId = widget.market.shops.any((s) => s.id == widget.shopId)
      ? widget.shopId
      : null;

  DesignStore get _store => widget.store;
  Shop? get _shop => _shopId == null ? null : widget.market.shop(_shopId!);
  Design? get _design => _store.byId(_designId);

  bool get _hasUnsavedChanges {
    final saved = _design;
    return saved == null
        ? _touched && _bouquet.stems.isNotEmpty
        : !saved.matches(_bouquet);
  }

  @override
  void initState() {
    super.initState();
    _designId = widget.designId;
    if (widget.initial case final initial?) _bouquet.load(initial);
    // 다시 이어서 만드는 중이라면 이미 손을 댄 꽃다발이다.
    _touched = _store.draft != null;
    // 다른 앱에 간 사이 종료되거나 갑자기 꺼져도 작업이 남게 한다.
    _lifecycle = AppLifecycleListener(onHide: _saveDraft);
    _bouquet.addListener(_onChanged);
  }

  /// 꽃을 끄는 동안 계속 저장하지 않도록 잠깐 멈췄을 때 저장한다.
  void _onChanged() {
    _touched = true;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 500), _saveDraft);
  }

  void _saveDraft() {
    _draftTimer?.cancel();
    if (_hasUnsavedChanges) {
      unawaited(_store.saveDraft(_designId, _bouquet, shopId: _shopId));
    } else {
      unawaited(_store.clearDraft());
    }
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _lifecycle.dispose();
    _bouquet.dispose();
    super.dispose();
  }

  void _message(String text, {SnackBarAction? action}) {
    // 어두운 포장지 위에서도 안내가 배경에 묻히지 않게 색을 맞춘다.
    final colors = SceneColors.of(_bouquet.wrap);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, style: TextStyle(color: colors.tray)),
          backgroundColor: colors.ink,
          action: action,
          persist: false,
        ),
      );
  }

  void _clear() {
    final previous = _bouquet.clear();
    _message(
      '꽃을 모두 뺐어요',
      action: SnackBarAction(
        label: '되돌리기',
        textColor: SceneColors.of(_bouquet.wrap).tray,
        onPressed: () => _bouquet.restore(previous),
      ),
    );
  }

  Future<void> _save() async {
    var design = _design;
    if (design == null) {
      final name = await askDesignName(
        context,
        title: '꽃다발 저장',
        initial: _store.suggestName(),
      );
      if (name == null) return;
      design = Design.create(name, _bouquet);
    } else {
      design = design.withBouquet(_bouquet);
    }
    final saved = await _store.save(design);
    if (!mounted) return;
    if (saved) {
      setState(() => _designId = design!.id);
      _saveDraft();
    }
    _message(saved ? '‘${design.name}’ 저장했어요' : '저장하지 못했어요. 다시 시도해 주세요');
  }

  Future<void> _close() async {
    if (_hasUnsavedChanges) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('저장하지 않고 닫을까요?'),
          content: const Text('지금 만들던 꽃다발의 바뀐 내용이 사라져요.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('계속 만들기'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('저장 안 함'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _draftTimer?.cancel();
    unawaited(_store.clearDraft());
    Navigator.of(context).pop();
  }

  Future<void> _pickShop() async {
    // 빈 문자열은 꽃집을 정하지 않는다는 뜻이다.
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text('어느 꽃집 재료로 만들까요?', style: headingStyle),
              ),
              for (final (id, name, note) in [
                ('', '모든 재료', '꽃집은 나중에 골라요'),
                for (final s in widget.market.shops)
                  (s.id, s.name, '${s.area}, 예시 꽃집'),
              ])
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  selected: id == (_shopId ?? ''),
                  title: Text(name, style: strongStyle),
                  subtitle: Text(note, style: noteStyle),
                  trailing: id == (_shopId ?? '')
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(context, id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id == null || !mounted) return;
    setState(() => _shopId = id.isEmpty ? null : id);
    if (_store.draft != null) _saveDraft();
  }

  Future<void> _setBudget() async {
    // 0은 예산을 정하지 않는다는 뜻이다.
    final budget = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('예산 정하기', style: headingStyle),
              const SizedBox(height: 4),
              const Text('예산에서 얼마가 남았는지 알려 드려요.', style: noteStyle),
              const SizedBox(height: 12),
              Choices<int>(
                values: const [0, ...budgetSteps],
                selected: _bouquet.budget ?? 0,
                label: (b) => b == 0 ? '정하지 않음' : budgetLabel(b),
                onSelected: (b) => Navigator.pop(context, b),
              ),
            ],
          ),
        ),
      ),
    );
    if (budget != null && mounted) {
      _bouquet.setBudget(budget == 0 ? null : budget);
    }
  }

  Future<void> _finish() async {
    _bouquet.select(null);
    final next = await showModalBottomSheet<_Next>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NextSheet(shop: _shop),
    );
    if (next == null || !mounted) return;
    switch (next) {
      case _Next.sheet:
        await openPage<void>(
          context,
          OrderSheetScreen(bouquet: _bouquet, shop: _shop),
        );
      case _Next.shop:
        String? id;
        if (_shop case final shop?) {
          id = await openPage<String>(
            context,
            OrderFormScreen(
              market: widget.market,
              shopId: shop.id,
              bouquet: _bouquet,
              postId: widget.postId,
            ),
          );
        } else {
          final pick = await openPage<ShopPick>(
            context,
            ShopPickScreen(
              market: widget.market,
              bouquet: _bouquet,
              postId: widget.postId,
            ),
          );
          if (!mounted) return;
          if (pick?.editShopId case final shopId?) {
            setState(() => _shopId = shopId);
          }
          id = pick?.orderId;
        }
        if (id == null || !mounted) return;
        await openPage<void>(
          context,
          OrderScreen(store: _store, market: widget.market, orderId: id),
        );
      case _Next.gift:
        await openPage<void>(
          context,
          GiftFormScreen(bouquet: _bouquet.toJson()),
        );
      case _Next.publish:
        // 저장한 꽃다발만 올릴 수 있어서 먼저 저장한다.
        if (_hasUnsavedChanges || _design == null) await _save();
        if (!mounted || _design == null || _hasUnsavedChanges) return;
        // 저장 안내가 다음 화면의 동의 칸을 가리지 않게 한다.
        ScaffoldMessenger.of(context).clearSnackBars();
        final done = await openPage<bool>(
          context,
          PublishScreen(
            store: _store,
            market: widget.market,
            designId: _designId,
          ),
        );
        if (done == true && mounted) _message('둘러보기에 올렸어요');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_close());
      },
      child: ListenableBuilder(
        listenable: Listenable.merge([_bouquet, widget.market]),
        builder: (context, _) {
          final colors = SceneColors.of(_bouquet.wrap);
          final still = MediaQuery.disableAnimationsOf(context);
          final canvas = _CanvasArea(
            bouquet: _bouquet,
            colors: colors,
            onClear: _clear,
          );
          final tray = _Tray(
            bouquet: _bouquet,
            colors: colors,
            shop: _shop,
            onMessage: _message,
            onBudget: _setBudget,
            onFinish: _finish,
          );
          final screen = MediaQuery.sizeOf(context);
          final landscape = screen.width > screen.height;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: _bouquet.wrap.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: AnimatedContainer(
              duration: still
                  ? Duration.zero
                  : const Duration(milliseconds: 360),
              color: colors.scene,
              child: Scaffold(
                backgroundColor: Colors.transparent,
                // 여기에 두어야 안내 문구가 버튼을 가리지 않고 그 위에 뜬다.
                bottomNavigationBar: landscape ? null : tray,
                body: SafeArea(
                  bottom: false,
                  child: Builder(
                    builder: (context) {
                      final main = Column(
                        children: [
                          _TopBar(
                            title: _design?.name ?? '새 꽃다발',
                            colors: colors,
                            onClose: _close,
                            onSave: _bouquet.stems.isEmpty ? null : _save,
                          ),
                          _ShopButton(
                            shop: _shop,
                            colors: colors,
                            onTap: _pickShop,
                          ),
                          Expanded(child: canvas),
                        ],
                      );
                      if (landscape) {
                        return Row(
                          children: [
                            Expanded(child: main),
                            Expanded(
                              child: ColoredBox(
                                color: colors.tray,
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: SingleChildScrollView(child: tray),
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                      return main;
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.colors,
    required this.onClose,
    required this.onSave,
  });

  final String title;
  final SceneColors colors;
  final VoidCallback onClose;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: colors.ink,
      disabledForegroundColor: colors.ink.withValues(alpha: 0.4),
      minimumSize: const Size(56, 48),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          TextButton(style: style, onPressed: onClose, child: const Text('닫기')),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colors.ink,
              ),
            ),
          ),
          TextButton(style: style, onPressed: onSave, child: const Text('저장')),
        ],
      ),
    );
  }
}

/// 어느 꽃집 재료로 만드는지 보여 주고 바꾼다.
class _ShopButton extends StatelessWidget {
  const _ShopButton({
    required this.shop,
    required this.colors,
    required this.onTap,
  });

  final Shop? shop;
  final SceneColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: colors.ink,
      side: BorderSide(color: colors.ink.withValues(alpha: 0.35)),
      minimumSize: const Size(64, 36),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      textStyle: const TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    onPressed: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            shop == null ? '모든 재료 보는 중' : '${shop!.name} 재료 보는 중',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const Icon(Icons.expand_more, size: 18),
      ],
    ),
  );
}

class _CanvasArea extends StatelessWidget {
  const _CanvasArea({
    required this.bouquet,
    required this.colors,
    required this.onClear,
  });

  final Bouquet bouquet;
  final SceneColors colors;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final selected = bouquet.selectedId;
    final empty = bouquet.stems.isEmpty;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BouquetCanvas(bouquet: bouquet, ink: colors.ink),
          ),
        ),
        if (empty)
          Align(
            alignment: const Alignment(0, -0.8),
            child: IgnorePointer(
              child: Text(
                '아래에서 꽃을 골라 꽂아 보세요',
                style: TextStyle(fontSize: 15, color: colors.ink),
              ),
            ),
          ),
        if (!empty || bouquet.canUndo)
          Positioned(
            left: 10,
            bottom: 8,
            child: Column(
              children: [
                if (bouquet.canUndo)
                  IconButton(
                    tooltip: '되돌리기',
                    color: colors.ink,
                    onPressed: bouquet.undo,
                    icon: const Icon(Icons.undo),
                  ),
                if (!empty) ...[
                  IconButton(
                    tooltip: '자동 정렬',
                    color: colors.ink,
                    onPressed: bouquet.arrange,
                    icon: const Icon(Icons.auto_fix_high),
                  ),
                  IconButton(
                    tooltip: '모두 빼기',
                    color: colors.ink,
                    onPressed: onClear,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ],
            ),
          ),
        if (selected != null)
          Positioned(
            right: 16,
            bottom: 14,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.ink,
                foregroundColor: colors.tray,
                minimumSize: const Size(64, 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              onPressed: () => bouquet.remove(selected),
              child: const Text('이 꽃 빼기'),
            ),
          ),
      ],
    );
  }
}

class _Tray extends StatelessWidget {
  const _Tray({
    required this.shop,
    required this.bouquet,
    required this.colors,
    required this.onMessage,
    required this.onBudget,
    required this.onFinish,
  });

  final Bouquet bouquet;
  final SceneColors colors;
  final ValueChanged<String> onMessage;
  final Shop? shop;
  final VoidCallback onBudget;
  final VoidCallback onFinish;

  int get _price => shop?.quote(bouquet) ?? bouquet.totalPrice;

  /// 지금 꽃집에 없거나 모자란 재료.
  List<String> get _missing => bouquet.stems.isEmpty
      ? const []
      : shop?.fit(bouquet, Substitution.never).missing ?? const [];

  String get _budgetText =>
      switch (bouquet.budget == null ? null : bouquet.budget! - _price) {
        null => '예산 정하기',
        < 0 && final left => '예산보다 ${formatWon(-left)} 넘었어요',
        final left => '예산에서 ${formatWon(left)} 남았어요',
      };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.tray,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 4),
            MaterialTray(
              bouquet: bouquet,
              colors: colors,
              shop: shop,
              onMessage: onMessage,
            ),
            if (_missing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
                child: Text(
                  '이 꽃집에 모자란 재료: ${_missing.join(', ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    // 글자를 크게 설정해도 가격이 여러 줄로 쪼개지지 않게 한다.
                    child: InkWell(
                      onTap: onBudget,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${bouquet.stems.length}/${bouquet.size.maxStems}송이, ${shop?.hasOwnPrices(bouquet) ?? false ? '꽃집' : '예시'} 가격',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.faint,
                              ),
                            ),
                            Text(
                              formatWon(_price),
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                color: colors.ink,
                              ),
                            ),
                            Text(
                              _budgetText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.ink,
                                decoration: bouquet.budget == null
                                    ? TextDecoration.underline
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.action,
                      foregroundColor: colors.onAction,
                      minimumSize: const Size(132, 54),
                      disabledBackgroundColor: colors.cell,
                      disabledForegroundColor: colors.faint,
                    ),
                    onPressed: bouquet.stems.isEmpty ? null : onFinish,
                    child: const Text('완성'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 완성한 꽃다발로 할 일을 고른다.
class _NextSheet extends StatelessWidget {
  const _NextSheet({required this.shop});

  final Shop? shop;

  @override
  Widget build(BuildContext context) {
    Widget item(_Next next, IconData icon, String title, String note) =>
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 22),
          leading: Icon(icon),
          title: Text(title, style: strongStyle),
          subtitle: Text(note, style: noteStyle),
          onTap: () => Navigator.pop(context, next),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item(
              _Next.sheet,
              Icons.receipt_long_outlined,
              '주문서 만들기',
              '이미지로 만들어 단골 꽃집에 보내요',
            ),
            item(
              _Next.gift,
              Icons.card_giftcard,
              '선물 링크 보내기',
              '메시지를 담아 꽃다발 그림을 보내요',
            ),
            item(
              _Next.shop,
              Icons.storefront_outlined,
              shop == null ? '꽃집에 맡기기' : '${shop!.name}에 맡기기',
              '예시 꽃집으로 주문 과정을 해 봐요',
            ),
            item(
              _Next.publish,
              Icons.grid_view_outlined,
              '둘러보기에 올리기',
              '내 디자인을 커뮤니티에 올려요',
            ),
          ],
        ),
      ),
    );
  }
}
