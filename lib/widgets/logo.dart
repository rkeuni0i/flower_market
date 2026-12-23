import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'logo_path.dart';

/// 흐르는 글씨 로고. 그림 파일이 아니라서 어떤 크기에서도 또렷하다.
class Logo extends StatelessWidget {
  const Logo({super.key, this.height = 44, this.color = ink});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '꽃다발 만들기',
    image: true,
    child: CustomPaint(
      size: Size(height * logoWidth / logoHeight, height),
      painter: _LogoPainter(color),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.color);

  final Color color;

  static final _letters = _parse(logoLetters);
  static final _stem = _parse(logoStem);
  static final _leaf = _parse(logoLeaf);

  /// tool/logo.py가 쓰는 SVG 명령(대문자, 절대 좌표)만 읽는다.
  static Path _parse(String data) {
    final path = Path();
    var x = 0.0, y = 0.0;
    for (final m in RegExp('([MLHVQCZ])([^MLHVQCZ]*)').allMatches(data)) {
      final n = [
        for (final v in RegExp(r'-?\d*\.?\d+').allMatches(m[2]!))
          double.parse(v[0]!),
      ];
      final step = switch (m[1]) {
        'M' || 'L' => 2,
        'H' || 'V' => 1,
        'Q' => 4,
        'C' => 6,
        _ => 0,
      };
      if (step == 0) path.close();
      for (var i = 0; step > 0 && i + step <= n.length; i += step) {
        switch (m[1]) {
          case 'M' when i == 0:
            path.moveTo(n[0], n[1]);
          case 'M' || 'L':
            path.lineTo(n[i], n[i + 1]);
          case 'H':
            path.lineTo(n[i], y);
          case 'V':
            path.lineTo(x, n[i]);
          case 'Q':
            path.quadraticBezierTo(n[i], n[i + 1], n[i + 2], n[i + 3]);
          case 'C':
            path.cubicTo(
              n[i],
              n[i + 1],
              n[i + 2],
              n[i + 3],
              n[i + 4],
              n[i + 5],
            );
        }
        if (m[1] == 'H') {
          x = n[i];
        } else if (m[1] == 'V') {
          y = n[i];
        } else {
          x = n[i + step - 2];
          y = n[i + step - 1];
        }
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / logoHeight);
    final fill = Paint()..color = color;
    Paint line(double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(_letters, fill)
      ..drawPath(_letters, line(1.4))
      ..drawPath(_stem, line(2))
      ..drawPath(_leaf, fill);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}
