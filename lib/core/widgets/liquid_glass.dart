import 'dart:ui';
import 'package:flutter/cupertino.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Soft ambient mesh background placed behind Liquid Glass surfaces.
class LiquidGlassMeshBackground extends StatelessWidget {
  final Widget child;
  final Color? dynamicTint;

  const LiquidGlassMeshBackground({
    super.key,
    required this.child,
    this.dynamicTint,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final tint = (dynamicTint ?? p.accent).withValues(alpha: p.isDark ? 0.22 : 0.18);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[p.canvasTop, p.canvasMid, p.canvasBottom],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          IgnorePointer(
            child: Stack(
              children: <Widget>[
                Positioned(
                  top: -110,
                  left: -80,
                  child: _GlowBlob(color: tint, size: 320),
                ),
                Positioned(
                  top: 140,
                  right: -120,
                  child: _GlowBlob(color: p.orbGlowB, size: 300),
                ),
                Positioned(
                  bottom: -100,
                  left: 30,
                  child: _GlowBlob(
                    color: p.orbGlowA.withValues(alpha: p.isDark ? 0.12 : 0.10),
                    size: 280,
                  ),
                ),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final Color color;
  final double size;

  const _GlowBlob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[color, color.withValues(alpha: 0.0)],
        ),
      ),
    );
  }
}

/// Core Liquid Glass surface with translucent tint, optional blur, specular
/// top-bottom rim highlight, and subtle ambient shadow.
class LiquidGlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final bool elevated;
  final Color? tintColor;
  final bool enableBlur;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = AppTokens.rLarge,
    this.blurSigma = AppTokens.blurRegular,
    this.elevated = false,
    this.tintColor,
    this.enableBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final effectiveBlur =
        enableBlur && !p.reduceTransparency ? blurSigma * p.blurFactor : 0.0;
    final fill = tintColor ?? (elevated ? p.surfaceElevated : p.surface);

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          width: 0.9,
          color: p.isDark ? p.borderTop.withValues(alpha: 0.18) : p.borderBottom,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.alphaBlend(
              CupertinoColors.white.withValues(alpha: p.isDark ? 0.08 : 0.35),
              fill,
            ),
            fill,
          ],
        ),
      ),
      child: child,
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: p.isDark ? 0.32 : 0.07),
            blurRadius: elevated ? 28 : 18,
            offset: Offset(0, elevated ? 10 : 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: effectiveBlur > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: effectiveBlur,
                  sigmaY: effectiveBlur,
                ),
                child: inner,
              )
            : inner,
      ),
    );
  }
}

/// Performance-friendly glass card (skips per-item BackdropFilter inside long lists).
class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final double borderRadius;
  final bool blur;
  final Color? tintColor;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.s16),
    this.margin,
    this.onTap,
    this.borderRadius = AppTokens.rLarge,
    this.blur = false,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final card = LiquidGlassContainer(
      padding: padding,
      margin: margin,
      borderRadius: borderRadius,
      blurSigma: AppTokens.blurSubtle,
      enableBlur: blur,
      tintColor: tintColor,
      child: child,
    );
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}

/// Capsule button in Liquid Glass style.
class LiquidGlassButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final Color? color;
  final bool busy;

  const LiquidGlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.primary = false,
    this.color,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final accent = color ?? p.accent;
    final fg = primary ? CupertinoColors.white : accent;

    return Opacity(
      opacity: onPressed == null ? 0.5 : 1.0,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minSize: AppTokens.minHitTarget,
        onPressed: busy ? null : onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTokens.minHitTarget),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.rPill),
            color: primary
                ? accent
                : accent.withValues(alpha: p.isDark ? 0.16 : 0.12),
            border: Border.all(
              color: primary
                  ? CupertinoColors.white.withValues(alpha: 0.25)
                  : accent.withValues(alpha: 0.28),
              width: 0.8,
            ),
            boxShadow: primary
                ? <BoxShadow>[
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (busy)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: CupertinoActivityIndicator(radius: 8, color: fg),
                )
              else if (icon != null)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: Icon(icon, size: 18, color: fg),
                ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating Liquid Glass pill navigation bar (inspired by Apple HIG Liquid Glass tab bars).
class LiquidGlassPillTabBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<LiquidTabItem> items;

  const LiquidGlassPillTabBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset > 0 ? bottomInset : 12),
      child: LiquidGlassContainer(
        elevated: true,
        blurSigma: AppTokens.blurStrong,
        borderRadius: AppTokens.rPill,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: List<Widget>.generate(items.length, (i) {
            final selected = i == currentIndex;
            final item = items[i];
            final color = selected ? p.accent : p.textSecondary;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: AppTokens.animFast,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTokens.rPill),
                    color: selected
                        ? p.accent.withValues(alpha: p.isDark ? 0.20 : 0.14)
                        : const Color(0x00000000),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(selected ? item.activeIcon : item.icon,
                          size: 22, color: color),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: color,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class LiquidTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const LiquidTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Modal glass sheet helper following HIG presentation conventions.
Future<T?> showLiquidGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    barrierColor: const Color(0x66000000),
    builder: (ctx) {
      final p = GlassPaletteScope.of(ctx);
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: 10,
            right: 10,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 10,
          ),
          child: LiquidGlassContainer(
            elevated: true,
            borderRadius: AppTokens.rCard,
            blurSigma: AppTokens.blurStrong,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 38,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: p.textTertiary.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(AppTokens.rPill),
                  ),
                ),
                Flexible(child: builder(ctx)),
              ],
            ),
          ),
        ),
      );
    },
  );
}
