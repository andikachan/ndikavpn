import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/models/vpn_protocol.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';
import 'about_screen.dart';
import 'app_routing_screen.dart';
import 'routing_rules_screen.dart';

class SettingsScreen extends StatelessWidget {
  final SettingsController settings;
  final VpnController vpn;
  final LogsController logs;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.vpn,
    required this.logs,
  });

  void _pickDnsPreset(BuildContext context) {
    final presets = <Map<String, String>>[
      {'id': 'cloudflare', 'name': 'Cloudflare', 'v4': '1.1.1.1', 'fb': '1.0.0.1', 'doh': 'https://cloudflare-dns.com/dns-query'},
      {'id': 'adguard', 'name': 'AdGuard (Ad-Block)', 'v4': '94.140.14.14', 'fb': '94.140.15.15', 'doh': 'https://dns.adguard-dns.com/dns-query'},
      {'id': 'quad9', 'name': 'Quad9 (Malware Block)', 'v4': '9.9.9.9', 'fb': '149.112.112.112', 'doh': 'https://dns.quad9.net/dns-query'},
      {'id': 'google', 'name': 'Google DNS', 'v4': '8.8.8.8', 'fb': '8.8.4.4', 'doh': 'https://dns.google/dns-query'},
    ];
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Preset DNS / DoH'),
        actions: presets
            .map(
              (pr) => CupertinoActionSheetAction(
                onPressed: () {
                  Navigator.pop(ctx);
                  settings.update((c) => c.copyWith(
                        dnsPreset: pr['id'],
                        dnsPrimaryV4: pr['v4'],
                        dnsFallbackV4: pr['fb'],
                        dohUrl: pr['doh'],
                      ));
                },
                child: Text('${pr['name']} (${pr['v4']})'),
              ),
            )
            .toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
  }

  void _pickMtu(BuildContext context) {
    final ctrl = TextEditingController(text: '${settings.settings.mtu}');
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('MTU Tunnel'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            placeholder: '1280 - 1500',
          ),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              final v = (int.tryParse(ctrl.text) ?? 1400).clamp(1280, 1500);
              settings.update((c) => c.copyWith(mtu: v));
              Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final l = AppStrings.of(context);

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final s = settings.settings;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            CupertinoSliverNavigationBar(
              backgroundColor: const Color(0x00000000),
              border: null,
              largeTitle: Text(l.tabSettings),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
              sliver: SliverList.list(
                children: <Widget>[
                  SectionLabel(l.t('Tampilan Liquid Glass', 'Liquid Glass Appearance')),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: s.themeMode,
                          children: const <String, Widget>{
                            'system': Text('System'),
                            'light': Text('Light'),
                            'dark': Text('Dark'),
                          },
                          onValueChanged: (v) {
                            if (v != null) {
                              settings.update((c) => c.copyWith(themeMode: v));
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(l.t('Warna Aksen', 'Accent Color'),
                                style: TextStyle(color: p.textPrimary)),
                            Row(
                              children: <String>['gold', 'azure', 'emerald', 'purple', 'teal']
                                  .map(
                                    (name) => GestureDetector(
                                      onTap: () => settings.update(
                                          (c) => c.copyWith(accentName: name)),
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        margin: const EdgeInsets.only(left: 8),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppTokens.accentFromName(name),
                                          border: s.accentName == name
                                              ? Border.all(
                                                  color: p.textPrimary, width: 2.2)
                                              : null,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: s.contrast,
                          children: const <String, Widget>{
                            'normal': Text('Normal', style: TextStyle(fontSize: 12)),
                            'medium': Text('Medium', style: TextStyle(fontSize: 12)),
                            'high': Text('High', style: TextStyle(fontSize: 12)),
                          },
                          onValueChanged: (v) {
                            if (v != null) {
                              settings.update((c) => c.copyWith(contrast: v));
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              l.t('Kurangi Transparansi', 'Reduce Transparency'),
                              style: TextStyle(color: p.textPrimary),
                            ),
                            CupertinoSwitch(
                              value: s.reduceTransparency,
                              onChanged: (v) => settings.update(
                                  (c) => c.copyWith(reduceTransparency: v)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: s.languageCode,
                          children: const <String, Widget>{
                            'id': Text('Bahasa Indonesia'),
                            'en': Text('English'),
                          },
                          onValueChanged: (v) {
                            if (v != null) {
                              settings.update((c) => c.copyWith(languageCode: v));
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              l.t('Kursor Remote TV', 'TV Remote Cursor'),
                              style: TextStyle(color: p.textPrimary),
                            ),
                            Text(
                              vpn.isAndroidTv
                                  ? l.t('TV terdeteksi', 'TV detected')
                                  : l.t('Non-TV', 'Non-TV'),
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: s.tvCursorMode,
                          children: <String, Widget>{
                            'auto': Text(
                              l.t('Otomatis', 'Auto'),
                              style: const TextStyle(fontSize: 12),
                            ),
                            'on': Text(
                              l.t('Aktif', 'On'),
                              style: const TextStyle(fontSize: 12),
                            ),
                            'off': Text(
                              l.t('Nonaktif', 'Off'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          },
                          onValueChanged: (v) {
                            if (v != null) {
                              settings.update((c) => c.copyWith(tvCursorMode: v));
                            }
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.t(
                            'D-pad untuk gerak • OK untuk klik • Tahan ▲/▼ di tepi layar untuk gulir.',
                            'D-pad to move • OK to click • Hold ▲/▼ at screen edge to scroll.',
                          ),
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),

                  SectionLabel(l.t('Perilaku VPN & Jaringan', 'VPN & Network')),
                  LiquidGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(
                      children: <Widget>[
                        GlassRow(
                          icon: CupertinoIcons.app_badge,
                          iconColor: AppTokens.connecting,
                          title: l.t('Per-App Split Tunneling', 'Per-App Routing'),
                          subtitle: s.appRoutingMode == 'all'
                              ? l.t('Semua aplikasi lewat VPN', 'All apps use VPN')
                              : '${s.appRoutingMode} (${s.routedPackages.length})',
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => AppRoutingScreen(
                                settings: settings,
                                vpn: vpn,
                              ),
                            ),
                          ),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.arrow_branch,
                          iconColor: AppTokens.purple,
                          title: 'V2Ray Routing Rules',
                          subtitle: '${settings.routingRules.length} rules',
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => RoutingRulesScreen(
                                settings: settings,
                              ),
                            ),
                          ),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.globe,
                          iconColor: AppTokens.connected,
                          title: 'DNS / DoH',
                          subtitle: '${s.dnsPrimaryV4} • ${s.dnsPreset.toUpperCase()}',
                          onTap: () => _pickDnsPreset(context),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.resize_h,
                          iconColor: p.accent,
                          title: 'MTU',
                          subtitle: '${s.mtu}',
                          onTap: () => _pickMtu(context),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.gear_alt_fill,
                          iconColor: AppTokens.teal,
                          title: 'SOCKS Engine',
                          subtitle: s.socksEngine.label,
                          onTap: () {
                            final next = s.socksEngine == SocksEngineType.hevSocks5Tunnel
                                ? SocksEngineType.tun2socks
                                : SocksEngineType.hevSocks5Tunnel;
                            settings.update((c) => c.copyWith(socksEngine: next));
                          },
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.arrow_2_circlepath,
                          iconColor: AppTokens.connecting,
                          title: 'Auto-Reconnect',
                          trailing: CupertinoSwitch(
                            value: s.autoReconnect,
                            onChanged: (v) => settings
                                .update((c) => c.copyWith(autoReconnect: v)),
                          ),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.lock_shield_fill,
                          iconColor: AppTokens.danger,
                          title: 'Kill Switch',
                          trailing: CupertinoSwitch(
                            value: s.killSwitch,
                            onChanged: (v) => settings
                                .update((c) => c.copyWith(killSwitch: v)),
                          ),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.number,
                          iconColor: AppTokens.warning,
                          title: 'IPv6 Routing',
                          trailing: CupertinoSwitch(
                            value: s.ipv6Enabled,
                            onChanged: (v) => settings
                                .update((c) => c.copyWith(ipv6Enabled: v)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SectionLabel(l.t('Sistem & Informasi', 'System & Info')),
                  LiquidGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(
                      children: <Widget>[
                        GlassRow(
                          icon: CupertinoIcons.battery_charging,
                          iconColor: AppTokens.connected,
                          title: l.t('Optimasi Baterai', 'Battery Optimization'),
                          subtitle: l.t('Izinkan berjalan di latar belakang',
                              'Allow background reconnect'),
                          onTap: vpn.bridge.openSystemBatterySettings,
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.checkmark_shield,
                          iconColor: AppTokens.connecting,
                          title: 'Always-on VPN',
                          onTap: vpn.bridge.openSystemVpnSettings,
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.tag_fill,
                          iconColor: p.accent,
                          title: 'Hardware ID',
                          subtitle: vpn.hardwareId,
                          trailing: CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: vpn.hardwareId),
                              );
                            },
                            child: Icon(CupertinoIcons.doc_on_doc,
                                size: 18, color: p.accent),
                          ),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.info_circle_fill,
                          iconColor: p.textSecondary,
                          title: l.t('Tentang ndikavpn', 'About ndikavpn'),
                          subtitle: 'v1.0.0 • xyz.ndika.vpn',
                          onTap: () => Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => const AboutScreen(),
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
      },
    );
  }
}
