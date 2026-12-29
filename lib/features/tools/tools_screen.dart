import 'package:flutter/cupertino.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';
import 'diagnostics_screen.dart';
import 'ip_finder_screen.dart';
import 'payload_generator_screen.dart';
import 'response_checker_screen.dart';
import 'share_net_screen.dart';

class ToolsScreen extends StatelessWidget {
  final VpnController vpn;
  final ProfilesController profiles;
  final SettingsController settings;
  final LogsController logs;

  const ToolsScreen({
    super.key,
    required this.vpn,
    required this.profiles,
    required this.settings,
    required this.logs,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppStrings.of(context);
    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        CupertinoSliverNavigationBar(
          backgroundColor: const Color(0x00000000),
          border: null,
          largeTitle: Text(l.tabTools),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 118),
          sliver: SliverList.list(
            children: <Widget>[
              SectionLabel(l.t('Utilitas Tunneling', 'Tunneling Utilities')),
              LiquidGlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(
                  children: <Widget>[
                    GlassRow(
                      icon: CupertinoIcons.hammer_fill,
                      iconColor: AppTokens.brandGold,
                      title: 'Payload Generator',
                      subtitle: l.t(
                        'Bangun & validasi payload HTTP/WS/Split dengan cepat',
                        'Build and validate HTTP/WS/Split injection payloads',
                      ),
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) =>
                              PayloadGeneratorScreen(profiles: profiles),
                        ),
                      ),
                    ),
                    const GlassDivider(),
                    GlassRow(
                      icon: CupertinoIcons.waveform_path_ecg,
                      iconColor: AppTokens.connecting,
                      title: 'Response Checker',
                      subtitle: l.t(
                        'Uji HTTP/DNS/CDN host, IP owner & status respons',
                        'Probe HTTP/DNS/CDN hosts, IP owner & status codes',
                      ),
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => const ResponseCheckerScreen(),
                        ),
                      ),
                    ),
                    const GlassDivider(),
                    GlassRow(
                      icon: CupertinoIcons.location_circle_fill,
                      iconColor: AppTokens.purple,
                      title: 'IP Finder / Hunter',
                      subtitle: l.t(
                        'Cari prefix IP target (Assistant no-root & Root)',
                        'Hunt target IP patterns (Assistant no-root & Root)',
                      ),
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) =>
                              IpFinderScreen(vpn: vpn, logs: logs),
                        ),
                      ),
                    ),
                    const GlassDivider(),
                    GlassRow(
                      icon: CupertinoIcons.wifi,
                      iconColor: AppTokens.connected,
                      title: 'Share Net (Hotspot)',
                      subtitle: l.t(
                        'Bagikan tunnel via HTTP/SOCKS/PAC atau Transparent Root',
                        'Share tunnel over HTTP/SOCKS/PAC or Root Transparent',
                      ),
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => ShareNetScreen(
                            settings: settings,
                            vpn: vpn,
                            logs: logs,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SectionLabel(l.t('Diagnostik & Keamanan', 'Diagnostics & Security')),
              LiquidGlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(
                  children: <Widget>[
                    GlassRow(
                      icon: CupertinoIcons.shield_lefthalf_fill,
                      iconColor: AppTokens.teal,
                      title: l.t('Diagnostik & Leak Test', 'Diagnostics & Leak Test'),
                      subtitle: l.t(
                        'Cek IP publik, DNS resolver, ASN & bundel log tersamarkan',
                        'Check public IP, DNS resolver, ASN & redacted report',
                      ),
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => DiagnosticsScreen(
                            vpn: vpn,
                            logs: logs,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
