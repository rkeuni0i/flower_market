import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/bouquet.dart';
import 'bouquet_picture.dart';

/// 꽃을 끌어서 옮길 수 있는 꽃다발 그림.
class BouquetCanvas extends StatelessWidget {
  const BouquetCanvas({super.key, required this.bouquet, required this.ink});

  final Bouquet bouquet;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => bouquet.select(null),
      child: Center(
        child: BouquetPicture(
          bouquet: bouquet,
          stemBuilder: (stem, child) => TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: still ? Duration.zero : const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            // 꽃이 포장지 안쪽에서 줄기 방향으로 올라온다.
            builder: (_, t, child) => FractionalTranslation(
              translation: Offset(0, (1 - t) * 0.6),
              child: child,
            ),
            child: child,
          ),
          overlay: (w) => [for (final s in bouquet.stems) _handle(s, w)],
        ),
      ),
    );
  }

  Widget _handle(Stem stem, double w) {
    final bloom = StemPose(stem).bloom;
    final size = math.max(
      44.0,
      math.min(bloom.width, bloom.height).clamp(0.12, 0.24) * w,
    );
    final selected = bouquet.selectedId == stem.id;
    return Positioned(
      key: ValueKey(('handle', stem.id)),
      left: stem.position.dx * w - size / 2,
      top: stem.position.dy * w - size / 2,
      width: size,
      height: size,
      child: Semantics(
        label: stem.flower.name,
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => bouquet.select(stem.id),
          onPanStart: (_) => bouquet.bringToFront(stem.id),
          onPanUpdate: (d) => bouquet.moveBy(stem.id, d.delta / w),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: selected ? Border.all(color: ink, width: 2) : null,
            ),
          ),
        ),
      ),
    );
  }
}
