import 'package:flutter/cupertino.dart';

/// Semantic tokens for ndikavpn following Apple HIG + Liquid Glass materials
/// harmonized with the warm golden-amber kitsune brand emblem.
abstract final class AppTokens {
  // Brand accents harmonized with logo.png (#E8A04C / #F4C06E)
  static const Color brandGold = Color(0xFFE59A46);
  static const Color brandGoldSoft = Color(0xFFF3C376);
  static const Color brandGoldDeep = Color(0xFFB86E1E);

  // Apple HIG semantic status colors
  static const Color connected = Color(0xFF34C759);
  static const Color connecting = Color(0xFF0A84FF);
  static const Color warning = Color(0xFFFF9F0A);
  static const Color danger = Color(0xFFFF453A);
  static const Color purple = Color(0xFFBF5AF2);
  static const Color teal = Color(0xFF5AC8FA);

  // Spacing scale (8pt grid with 4pt micro-step)
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  // Concentric radius tokens
  static const double rSmall = 10;
  static const double rMedium = 16;
  static const double rLarge = 22;
  static const double rCard = 26;
  static const double rPill = 999;

  // Liquid Glass blur sigma presets
  static const double blurSubtle = 14;
  static const double blurRegular = 22;
  static const double blurStrong = 30;

  // Hit target minimum (Apple HIG 44x44pt)
  static const double minHitTarget = 44;

  // Animation durations
  static const Duration animFast = Duration(milliseconds: 180);
  static const Duration animNormal = Duration(milliseconds: 280);
  static const Duration animSlow = Duration(milliseconds: 450);

  // Tabular figures helper for metrics, speed, ping, timers
  static const List<FontFeature> tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  // Adaptive accent helper
  static Color accentFromName(String name) {
    switch (name) {
      case 'azure':
        return connecting;
      case 'emerald':
        return connected;
      case 'purple':
        return purple;
      case 'teal':
        return teal;
      case 'gold':
      default:
        return brandGold;
    }
  }
}

/// Resolved palette for current brightness, contrast, and transparency mode.
class GlassPalette {
  final Brightness brightness;
  final Color accent;
  final Color canvasTop;
  final Color canvasMid;
  final Color canvasBottom;
  final Color orbGlowA;
  final Color orbGlowB;
  final Color surface;
  final Color surfaceElevated;
  final Color borderTop;
  final Color borderBottom;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color divider;
  final bool reduceTransparency;
  final String contrast; // normal | medium | high

  const GlassPalette({
    required this.brightness,
    required this.accent,
    required this.canvasTop,
    required this.canvasMid,
    required this.canvasBottom,
    required this.orbGlowA,
    required this.orbGlowB,
    required this.surface,
    required this.surfaceElevated,
    required this.borderTop,
    required this.borderBottom,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.divider,
    required this.reduceTransparency,
    required this.contrast,
  });

  bool get isDark => brightness == Brightness.dark;

  double get blurFactor => reduceTransparency ? 0.0 : 1.0;

  static GlassPalette resolve({
    required Brightness brightness,
    required Color accent,
    required bool reduceTransparency,
    String contrast = 'normal',
  }) {
    final isDark = brightness == Brightness.dark;
    final alphaBoost = contrast == 'high'
        ? 0.20
        : (contrast == 'medium' ? 0.10 : 0.0);
    final borderBoost = contrast == 'high' ? 0.22 : 0.0;

    if (isDark) {
      final baseAlpha = reduceTransparency ? 0.94 : (0.58 + alphaBoost).clamp(0.0, 0.96);
      final elevAlpha = reduceTransparency ? 0.96 : (0.72 + alphaBoost).clamp(0.0, 0.98);
      return GlassPalette(
        brightness: Brightness.dark,
        accent: accent,
        canvasTop: const Color(0xFF0A0B0F),
        canvasMid: const Color(0xFF10131A),
        canvasBottom: const Color(0xFF0D0E12),
        orbGlowA: accent.withValues(alpha: 0.22),
        orbGlowB: const Color(0xFF0A84FF).withValues(alpha: 0.14),
        surface: const Color(0xFF1C1F28).withValues(alpha: baseAlpha),
        surfaceElevated: const Color(0xFF252936).withValues(alpha: elevAlpha),
        borderTop: const Color(0xFFFFFFFF).withValues(alpha: (0.20 + borderBoost).clamp(0.0, 0.6)),
        borderBottom: const Color(0xFFFFFFFF).withValues(alpha: (0.06 + borderBoost * 0.5).clamp(0.0, 0.4)),
        textPrimary: const Color(0xFFF5F6FA),
        textSecondary: const Color(0xFFAEB4C2),
        textTertiary: const Color(0xFF777E90),
        divider: const Color(0xFFFFFFFF).withValues(alpha: 0.09),
        reduceTransparency: reduceTransparency,
        contrast: contrast,
      );
    }

    final baseAlpha = reduceTransparency ? 0.95 : (0.68 + alphaBoost).clamp(0.0, 0.97);
    final elevAlpha = reduceTransparency ? 0.98 : (0.82 + alphaBoost).clamp(0.0, 0.99);
    return GlassPalette(
      brightness: Brightness.light,
      accent: accent,
      canvasTop: const Color(0xFFFFFBF4),
      canvasMid: const Color(0xFFF4F1EB),
      canvasBottom: const Color(0xFFECEEF3),
      orbGlowA: accent.withValues(alpha: 0.20),
      orbGlowB: const Color(0xFF5AC8FA).withValues(alpha: 0.14),
      surface: const Color(0xFFFFFFFF).withValues(alpha: baseAlpha),
      surfaceElevated: const Color(0xFFFFFFFF).withValues(alpha: elevAlpha),
      borderTop: const Color(0xFFFFFFFF).withValues(alpha: (0.90).clamp(0.0, 1.0)),
      borderBottom: const Color(0xFF000000).withValues(alpha: (0.06 + borderBoost * 0.5).clamp(0.0, 0.35)),
      textPrimary: const Color(0xFF14161C),
      textSecondary: const Color(0xFF5C6270),
      textTertiary: const Color(0xFF8C92A0),
      divider: const Color(0xFF000000).withValues(alpha: 0.08),
      reduceTransparency: reduceTransparency,
      contrast: contrast,
    );
  }
}
