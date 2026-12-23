import 'package:material_ui/material_ui.dart';

import '../models/bouquet.dart';
import '../models/catalog.dart';

/// 꽃다발 그림. [stemBuilder]로 꽃마다 움직임을 붙이고
/// [overlay]로 조작 영역을 덧댈 수 있다.
class BouquetPicture extends StatelessWidget {
  const BouquetPicture({
    super.key,
    required this.bouquet,
    this.stemBuilder,
    this.overlay,
  });

  final Bouquet bouquet;
  final Widget Function(Stem stem, Widget child)? stemBuilder;

  /// 그림 너비를 받아 꽃 위에 놓을 위젯을 만든다.
  final List<Widget> Function(double width)? overlay;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1 / sceneHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final wrap = bouquet.wrap;
          // 작은 꽃다발은 아래를 기준으로 전체를 줄인다.
          return AnimatedScale(
            scale: bouquet.size.scale,
            alignment: Alignment.bottomCenter,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _photo(wrap.backAsset, wrapRect, w),
                Positioned.fill(
                  child: ClipRect(
                    clipper: const _BelowWaist(),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final stem in bouquet.stems) _stem(stem, w),
                      ],
                    ),
                  ),
                ),
                _photo(wrap.frontAsset, wrapRect, w),
                _ribbon(w),
                ...?overlay?.call(w),
              ],
            ),
          );
        },
      ),
    );
  }

  static Widget _photo(String asset, Rect at, double w) => Positioned(
    left: at.left * w,
    top: at.top * w,
    width: at.width * w,
    height: at.height * w,
    child: IgnorePointer(
      child: Image.asset(
        asset,
        fit: BoxFit.fill,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    ),
  );

  Widget _stem(Stem stem, double w) {
    final pose = StemPose(stem);
    final size = pose.size * w;
    final head = pose.head * w;
    Widget image = Image.asset(
      stem.flower.asset,
      width: size.width,
      height: size.height,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    if (stem.flipped) image = Transform.flip(flipX: true, child: image);
    image = Transform.rotate(
      angle: pose.angle,
      alignment: Alignment.topLeft,
      origin: head,
      child: image,
    );
    return Positioned(
      key: ValueKey(stem.id),
      left: stem.position.dx * w - head.dx,
      top: stem.position.dy * w - head.dy,
      width: size.width,
      height: size.height,
      child: IgnorePointer(child: stemBuilder?.call(stem, image) ?? image),
    );
  }

  Widget _ribbon(double w) {
    final RibbonStyle(:art, :asset) = bouquet.ribbon;
    final waist = bouquet.wrap.art;
    final width = waist.waistWidth * wrapRect.width * art.waistScale;
    final height = width / art.aspect;
    return _photo(
      asset,
      Rect.fromLTWH(
        wrapRect.left + waist.waistX * wrapRect.width - art.knotX * width,
        wrapRect.top + waist.waistY * wrapRect.height - art.knotY * height,
        width,
        height,
      ),
      w,
    );
  }
}

/// 묶은 자리 아래로 내려간 줄기만 가린다. 꽃은 그림 밖으로 뻗어도 된다.
class _BelowWaist extends CustomClipper<Rect> {
  const _BelowWaist();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -size.width,
    -size.height,
    size.width * 2,
    (tiePoint.dy + 0.04) * size.width,
  );

  @override
  bool shouldReclip(_BelowWaist oldClipper) => false;
}
