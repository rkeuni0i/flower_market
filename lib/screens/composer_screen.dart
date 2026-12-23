import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/design_store.dart';
import '../models/bouquet.dart';
import '../theme.dart';
import '../widgets/bouquet_canvas.dart';
import '../widgets/material_tray.dart';
import '../widgets/name_dialog.dart';
import 'order_sheet_screen.dart';

/// 꽃다발을 만들고 고치는 화면.
class ComposerScreen extends StatefulWidget {
  const ComposerScreen({
    super.key,
    required this.store,
    this.designId,
    this.initial,
  });

  final DesignStore store;

  /// 저장된 꽃다발을 고칠 때의 번호.
  final String? designId;

  /// 처음에 보여 줄 꽃다발([Bouquet.toJson]). 없으면 빈 꽃다발이다.
  final Map<String, Object?>? initial;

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

  DesignStore get _store => widget.store;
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
      unawaited(_store.saveDraft(_designId, _bouquet));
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

  void _openOrderSheet() {
    _bouquet.select(null);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderSheetScreen(bouquet: _bouquet),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_close());
      },
      child: ListenableBuilder(
        listenable: _bouquet,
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
            onMessage: _message,
            onOrder: _openOrderSheet,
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
          )
        else
          Positioned(
            left: 10,
            bottom: 8,
            child: Column(
              children: [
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
    required this.bouquet,
    required this.colors,
    required this.onMessage,
    required this.onOrder,
  });

  final Bouquet bouquet;
  final SceneColors colors;
  final ValueChanged<String> onMessage;
  final VoidCallback onOrder;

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
              onMessage: onMessage,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    // 글자를 크게 설정해도 가격이 여러 줄로 쪼개지지 않게 한다.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${bouquet.stems.length}/${bouquet.size.maxStems}송이, 예상 가격',
                            style: TextStyle(fontSize: 12, color: colors.faint),
                          ),
                          Text(
                            formatWon(bouquet.totalPrice),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: colors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.ink,
                      foregroundColor: colors.tray,
                      disabledBackgroundColor: colors.cell,
                      disabledForegroundColor: colors.faint,
                    ),
                    onPressed: bouquet.stems.isEmpty ? null : onOrder,
                    child: const Text('주문서 만들기'),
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
