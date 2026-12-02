import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  // Keep native launch resources and web/index.html in sync with this color.
  static const brandPrimary = Color(0xff09645c);
  static const brandOnPrimary = Colors.white;
  static const brandHighlight = Color(0xff96f0dc);
  static const fontFamily = 'Inter';

  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color gain(BuildContext context) =>
      isDark(context) ? const Color(0xff65e0ab) : const Color(0xff10674a);

  static Color loss(BuildContext context) =>
      isDark(context) ? const Color(0xffff9a9c) : const Color(0xffa72c39);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          brightness: brightness,
          seedColor: brandPrimary,
        ).copyWith(
          primary: dark ? const Color(0xff7be3cd) : brandPrimary,
          onPrimary: dark ? const Color(0xff09332b) : brandOnPrimary,
          surface: dark ? const Color(0xff10171d) : const Color(0xfff4f7f7),
          surfaceContainer: dark
              ? const Color(0xff18232b)
              : const Color(0xffffffff),
          surfaceContainerHigh: dark
              ? const Color(0xff22303a)
              : const Color(0xffe9efee),
          primaryContainer: dark
              ? const Color(0xff173c37)
              : const Color(0xffd9f2ea),
          onPrimaryContainer: dark
              ? const Color(0xff9cf0da)
              : const Color(0xff0a534b),
          onSurface: dark ? const Color(0xffeef5f7) : const Color(0xff14242b),
          onSurfaceVariant: dark
              ? const Color(0xffa8bac3)
              : const Color(0xff4d646c),
          outlineVariant: dark
              ? const Color(0xff2c3d47)
              : const Color(0xffdbe5e4),
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: fontFamily,
    );
    return base.copyWith(
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 65,
        elevation: 0,
        backgroundColor: colors.surfaceContainer,
        indicatorColor: colors.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
            size: 22,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontSize: 30,
          height: 1.17,
          letterSpacing: -.95,
          fontWeight: FontWeight.w800,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -.35,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainer,
        isDense: true,
        hintStyle: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
  }
}
