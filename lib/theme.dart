import 'package:material_ui/material_ui.dart';

import 'models/catalog.dart';

const ink = Color(0xFF151515);
const paper = Colors.white;

/// 흰 바탕 위에서 묶음과 칸을 나누는 회색.
const mist = Color(0xFFF4F4F4);

/// 검정과 함께만 쓰는 포인트 색.
const pop = Color(0xFFFFEE32);
const heart = Color(0xFFE53324);

const softShadow = [
  BoxShadow(color: Color(0x24000000), blurRadius: 14, offset: Offset(0, 4)),
];

/// 포장지에 맞춰 바뀌는 만들기 화면의 색.
@immutable
class SceneColors {
  const SceneColors._(this.scene, this.ink, this.tray, this.cell);

  factory SceneColors.of(WrapStyle wrap) => wrap.dark
      ? SceneColors._(
          wrap.scene,
          Colors.white,
          const Color(0xFF151515),
          const Color(0xFF2B2B2B),
        )
      : SceneColors._(wrap.scene, const Color(0xFF151515), Colors.white, mist);

  final Color scene;
  final Color ink;
  final Color tray;
  final Color cell;

  bool get _dark => tray != Colors.white;

  /// 가장 중요한 버튼. 밝은 화면은 검정 위에 노랑, 어두운 화면은 반대다.
  Color get action => _dark ? pop : const Color(0xFF151515);
  Color get onAction => _dark ? const Color(0xFF151515) : pop;

  Color get faint => ink.withValues(alpha: 0.66);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: ink,
    onPrimary: Colors.white,
    secondary: ink,
    secondaryContainer: mist,
    onSecondaryContainer: ink,
    surface: Colors.white,
    onSurface: ink,
    outline: Color(0xFF8A8A8A),
    outlineVariant: Color(0xFFE5E5E5),
  );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(6)),
  );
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
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        textStyle: label,
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        textStyle: label,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFDADADA)),
        minimumSize: const Size(64, 50),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: shape,
      side: BorderSide.none,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? ink
            : states.contains(WidgetState.disabled)
            ? const Color(0xFFFAFAFA)
            : mist,
      ),
      labelStyle: TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : states.contains(WidgetState.disabled)
              ? const Color(0xFF9A9A9A)
              : ink,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: mist,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      border: UnderlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide.none,
      ),
      focusedBorder: const UnderlineInputBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
        borderSide: BorderSide(color: ink, width: 1.5),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: paper,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      titleTextStyle: const TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: ink,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: label),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: ink,
      behavior: SnackBarBehavior.floating,
      shape: shape,
      contentTextStyle: TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 14,
        color: Colors.white,
      ),
      actionTextColor: pop,
    ),
  );
}
