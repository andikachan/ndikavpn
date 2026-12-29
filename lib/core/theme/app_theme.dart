import 'package:flutter/cupertino.dart';
import 'app_tokens.dart';

class AppTheme {
  static CupertinoThemeData buildCupertinoTheme({
    required Brightness brightness,
    required Color accent,
  }) {
    final isDark = brightness == Brightness.dark;
    return CupertinoThemeData(
      brightness: brightness,
      primaryColor: accent,
      primaryContrastingColor: CupertinoColors.white,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0A0B0F) : const Color(0xFFF4F1EB),
      barBackgroundColor: (isDark
              ? const Color(0xFF141720)
              : const Color(0xFFFFFCF7))
          .withValues(alpha: 0.78),
      textTheme: CupertinoTextThemeData(
        primaryColor: accent,
        textStyle: TextStyle(
          fontSize: 15,
          height: 1.35,
          letterSpacing: -0.2,
          color: isDark ? const Color(0xFFF5F6FA) : const Color(0xFF14161C),
        ),
        navLargeTitleTextStyle: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          color: isDark ? const Color(0xFFF5F6FA) : const Color(0xFF14161C),
        ),
        navTitleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: isDark ? const Color(0xFFF5F6FA) : const Color(0xFF14161C),
        ),
        navActionTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: accent,
        ),
      ),
    );
  }
}

/// Inherited holder exposing the resolved [GlassPalette] cleanly down the tree.
class GlassPaletteScope extends InheritedWidget {
  final GlassPalette palette;

  const GlassPaletteScope({
    super.key,
    required this.palette,
    required super.child,
  });

  static GlassPalette of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<GlassPaletteScope>();
    if (scope != null) return scope.palette;
    final brightness = CupertinoTheme.brightnessOf(context);
    return GlassPalette.resolve(
      brightness: brightness,
      accent: AppTokens.brandGold,
      reduceTransparency: false,
    );
  }

  @override
  bool updateShouldNotify(covariant GlassPaletteScope oldWidget) =>
      oldWidget.palette != palette;
}
