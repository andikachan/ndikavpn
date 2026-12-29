import 'package:flutter/cupertino.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Tentang ndikavpn'),
      ),
      child: LiquidGlassMeshBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
            children: <Widget>[
              Center(
                child: Column(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: p.accent.withValues(alpha: 0.45),
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'ndikavpn',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'Versi 1.0.0  •  xyz.ndika.vpn',
                      style: TextStyle(fontSize: 13, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              const SectionLabel('Arsitektur & Desain'),
              LiquidGlassCard(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Dibangun dengan Flutter/Dart & widget Cupertino berbalut material Apple Liquid Glass (Human Interface Guidelines). Bebas iklan, tanpa pelacak tersembunyi.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: p.textPrimary,
                    height: 1.45,
                  ),
                ),
              ),
              const SectionLabel('Protokol Didukung'),
              const LiquidGlassCard(
                padding: EdgeInsets.all(14),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    StatusBadge(text: 'VLESS', color: AppTokens.connecting),
                    StatusBadge(text: 'VMess', color: AppTokens.connecting),
                    StatusBadge(text: 'Trojan', color: AppTokens.purple),
                    StatusBadge(text: 'Hysteria2', color: AppTokens.purple),
                    StatusBadge(text: 'Shadowsocks', color: AppTokens.connected),
                    StatusBadge(text: 'WireGuard', color: AppTokens.connected),
                    StatusBadge(text: 'SSH / Payload', color: AppTokens.brandGold),
                    StatusBadge(text: 'SlowDNS', color: AppTokens.brandGold),
                    StatusBadge(text: 'OpenVPN', color: AppTokens.teal),
                    StatusBadge(text: 'Psiphon', color: AppTokens.teal),
                    StatusBadge(text: 'UDP Custom', color: AppTokens.warning),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
