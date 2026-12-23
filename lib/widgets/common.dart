import 'package:material_ui/material_ui.dart';

import '../models/bouquet.dart';
import '../models/market.dart';
import '../theme.dart';
import 'bouquet_picture.dart';

const _faint = Color(0xFF6E6E6E);

const titleStyle = TextStyle(
  fontFamily: 'Pretendard',
  fontSize: 28,
  fontWeight: FontWeight.w700,
  height: 1.2,
  letterSpacing: -0.8,
  color: ink,
);
const headingStyle = TextStyle(
  fontFamily: 'Pretendard',
  fontSize: 20,
  fontWeight: FontWeight.w700,
  height: 1.35,
  letterSpacing: -0.3,
  color: ink,
);
const strongStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
const bodyStyle = TextStyle(fontSize: 15, height: 1.5);
const noteStyle = TextStyle(fontSize: 13, height: 1.45, color: _faint);

/// 포장지 색을 배경으로 한 꽃다발 그림.
class BouquetTile extends StatefulWidget {
  const BouquetTile({super.key, required this.bouquet, this.radius = 24});

  final Json bouquet;
  final double radius;

  @override
  State<BouquetTile> createState() => _BouquetTileState();
}

class _BouquetTileState extends State<BouquetTile> {
  late var _bouquet = bouquetOf(widget.bouquet);

  @override
  void didUpdateWidget(BouquetTile old) {
    super.didUpdateWidget(old);
    if (!identical(old.bouquet, widget.bouquet)) {
      _bouquet = bouquetOf(widget.bouquet);
    }
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(widget.radius),
    child: ColoredBox(
      color: _bouquet.wrap.scene,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Center(child: BouquetPicture(bouquet: _bouquet)),
      ),
    ),
  );
}

/// 하나만 고르는 칩 묶음.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.scroll = false,
    this.enabled,
  });

  final List<T> values;
  final T? selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  /// 한 줄로 두고 옆으로 민다.
  final bool scroll;
  final bool Function(T)? enabled;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final v in values)
        ChoiceChip(
          label: Text(label(v)),
          selected: v == selected,
          onSelected: enabled?.call(v) ?? true ? (_) => onSelected(v) : null,
        ),
    ];
    if (!scroll) return Wrap(spacing: 8, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final c in chips)
            Padding(padding: const EdgeInsets.only(right: 8), child: c),
        ],
      ),
    );
  }
}

/// 흰 바탕의 묶음.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: mist,
    borderRadius: BorderRadius.circular(6),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// 화면의 데이터가 예시라는 안내처럼 짧게 덧붙이는 말.
class SampleNotice extends StatelessWidget {
  const SampleNotice(this.text, {super.key, this.tag = '예시'});

  final String text;
  final String tag;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: const ShapeDecoration(
              color: ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(4)),
              ),
            ),
            child: Text(
              tag,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: pop,
              ),
            ),
          ),
        ),
        TextSpan(text: text),
      ],
    ),
    style: noteStyle,
  );
}

class Stars extends StatelessWidget {
  const Stars(this.count, {super.key, this.size = 16});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '별점 5점 만점에 $count점',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= count ? Icons.star : Icons.star_border, size: size),
      ],
    ),
  );
}

Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// 저장에 실패했을 때만 알린다.
Future<bool> guardSave(BuildContext context, Future<bool> job) async {
  final saved = await job;
  if (!saved && context.mounted) {
    showMessage(context, '저장하지 못했어요. 다시 시도해 주세요');
  }
  return saved;
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// 여러 까닭 중 하나를 고르게 한다. 닫으면 null이다.
Future<String?> pickReason(
  BuildContext context, {
  required String title,
  required List<String> reasons,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(title, style: headingStyle),
          ),
          for (final r in reasons)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(r),
              onTap: () => Navigator.pop(context, r),
            ),
        ],
      ),
    ),
  ),
);

/// 꽃다발의 재료를 한 줄씩 적는다.
class IngredientList extends StatelessWidget {
  const IngredientList({super.key, required this.bouquet, this.swaps});

  final Bouquet bouquet;

  /// 원래 꽃 이름 → 대신 쓸 꽃 이름.
  final Map<String, String>? swaps;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final line in bouquet.flowerLines)
        Text(switch (swaps?[line.name]) {
          null => '${line.name} ${line.count}송이',
          final other => '${line.name} → $other ${line.count}송이',
        }, style: bodyStyle),
      Text(
        '${bouquet.wrap.name} 포장지, ${bouquet.ribbon.name} 리본, '
        '${bouquet.size.label} 크기',
        style: noteStyle,
      ),
    ],
  );
}

/// 작은 안내글과 굵은 제목.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.eyebrow});

  final String title;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (eyebrow case final eyebrow?) Text(eyebrow, style: noteStyle),
      Semantics(
        header: true,
        child: Text(title, style: headingStyle.copyWith(fontSize: 22)),
      ),
    ],
  );
}

/// 사진 위에 붙는 검정 바탕 노랑 글씨 표시.
class PopTag extends StatelessWidget {
  const PopTag(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        fontSize: 11,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: pop,
      ),
    ),
  );
}
