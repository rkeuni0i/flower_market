import 'package:material_ui/material_ui.dart';

import 'models/catalog.dart';

const ink = Color(0xFF191517);
const paper = Color(0xFFEFEFED);

/// 포장지에 맞춰 바뀌는 만들기 화면의 색.
@immutable
class SceneColors {
  const SceneColors._(this.scene, this.ink, this.tray, this.cell);

  factory SceneColors.of(WrapStyle wrap) => wrap.dark
      ? SceneColors._(
          wrap.scene,
          const Color(0xFFF4EEEC),
          const Color(0xFF1A1819),
          const Color(0xFF3A3637),
        )
      : SceneColors._(
          wrap.scene,
          const Color(0xFF191517),
          const Color(0xFFF3F3F1),
          const Color(0xFFDCDEDC),
        );

  final Color scene;
  final Color ink;
  final Color tray;
  final Color cell;

  Color get faint => ink.withValues(alpha: 0.66);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: ink,
    onPrimary: Colors.white,
    secondary: ink,
    surface: Colors.white,
    onSurface: ink,
    outline: Color(0xFF8A8686),
    outlineVariant: Color(0xFFD5D4D2),
  );
  const shape = StadiumBorder();
  const label = TextStyle(
    fontFamily: 'Pretendard',
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Pretendard',
    scaffoldBackgroundColor: paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        textStyle: label,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 24),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: label),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: ink,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 14,
        color: Colors.white,
      ),
      actionTextColor: Color(0xFFF1B9C6),
    ),
  );
}
