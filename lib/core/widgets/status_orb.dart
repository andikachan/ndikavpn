import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../models/vpn_state.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Signature glowing orb button for connecting / disconnecting ndikavpn.
class StatusOrbButton extends StatefulWidget {
  final VpnConnectionStatus status;
  final VoidCallback onTap;
  final String label;

  const StatusOrbButton({
    super.key,
    required this.status,
    required this.onTap,
    required this.label,
  });

  @override
  State<StatusOrbButton> createState() => _StatusOrbButtonState();
}

class _StatusOrbButtonState extends State<StatusOrbButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Color _ringColor(GlassPalette p) {
    switch (widget.status) {
      case VpnConnectionStatus.connected:
        return AppTokens.connected;
      case VpnConnectionStatus.connecting:
      case VpnConnectionStatus.disconnecting:
        return AppTokens.connecting;
      case VpnConnectionStatus.reconnecting:
        return AppTokens.warning;
      case VpnConnectionStatus.failed:
        return AppTokens.danger;
      case VpnConnectionStatus.disconnected:
        return p.accent;
    }
  }

  IconData _icon() {
    switch (widget.status) {
      case VpnConnectionStatus.connected:
        return CupertinoIcons.shield_fill;
      case VpnConnectionStatus.connecting:
      case VpnConnectionStatus.reconnecting:
      case VpnConnectionStatus.disconnecting:
        return CupertinoIcons.arrow_2_circlepath;
      case VpnConnectionStatus.failed:
        return CupertinoIcons.exclamationmark_shield_fill;
      case VpnConnectionStatus.disconnected:
        return CupertinoIcons.power;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final ring = _ringColor(p);
    final activePulse = widget.status == VpnConnectionStatus.connected ||
        widget.status == VpnConnectionStatus.connecting ||
        widget.status == VpnConnectionStatus.reconnecting;

    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) {
          setState(() => _pressed = false);
          HapticFeedback.mediumImpact();
          widget.onTap();
        },
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            final t = activePulse ? _pulse.value : 0.25;
            return AnimatedScale(
              scale: _pressed ? 0.94 : 1.0,
              duration: AppTokens.animFast,
              curve: Curves.easeOutBack,
              child: SizedBox(
                width: 158,
                height: 158,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    // Outer breathing aura
                    Container(
                      width: 146 + (t * 10),
                      height: 146 + (t * 10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: <Color>[
                            ring.withValues(alpha: 0.24 + (t * 0.14)),
                            ring.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                    // Glass rim ring
                    Container(
                      width: 124,
                      height: 124,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.surfaceElevated,
                        border: Border.all(
                          width: 2.2,
                          color: ring.withValues(alpha: 0.72),
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: ring.withValues(alpha: 0.28 + t * 0.15),
                            blurRadius: 24,
                            spreadRadius: 1,
                          ),
                          BoxShadow(
                            color: const Color(0xFF000000)
                                .withValues(alpha: p.isDark ? 0.40 : 0.10),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            Color.alphaBlend(
                              ring.withValues(alpha: p.isDark ? 0.18 : 0.14),
                              p.surfaceElevated,
                            ),
                            p.surface,
                          ],
                        ),
                      ),
                      child: child,
                    ),
                  ],
                ),
              ),
            );
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.status == VpnConnectionStatus.connecting ||
                  widget.status == VpnConnectionStatus.reconnecting ||
                  widget.status == VpnConnectionStatus.disconnecting)
                CupertinoActivityIndicator(radius: 17, color: ring)
              else
                Icon(_icon(), size: 42, color: ring),
              const SizedBox(height: 6),
              Text(
                widget.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: ring,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
