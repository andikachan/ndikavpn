import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/models/log_entry.dart';
import '../../core/models/vpn_state.dart';
import '../../core/services/nvpn_codec.dart';
import '../../core/services/uri_parser.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';
import '../../core/widgets/status_orb.dart';
import '../../core/widgets/traffic_sparkline.dart';
import '../config_io/cloud_config_sheet.dart';
import '../config_io/hotspot_pair_sheet.dart';
import '../config_io/qr_scanner_screen.dart';
import '../config_io/save_config_sheet.dart';

class HomeScreen extends StatelessWidget {
  final VpnController vpn;
  final ProfilesController profiles;
  final SettingsController settings;
  final LogsController logs;
  final VoidCallback onOpenProfiles;

  const HomeScreen({
    super.key,
    required this.vpn,
    required this.profiles,
    required this.settings,
    required this.logs,
    required this.onOpenProfiles,
  });

  String _statusLabel(AppStrings l, VpnConnectionStatus s) {
    switch (s) {
      case VpnConnectionStatus.connected:
        return l.statusConnected;
      case VpnConnectionStatus.connecting:
        return l.statusConnecting;
      case VpnConnectionStatus.reconnecting:
        return l.statusReconnecting;
      case VpnConnectionStatus.disconnecting:
        return l.statusDisconnecting;
      case VpnConnectionStatus.failed:
        return l.statusFailed;
      case VpnConnectionStatus.disconnected:
        return l.statusIdle;
    }
  }

  Color _statusColor(GlassPalette p, VpnConnectionStatus s) {
    switch (s) {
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
        return p.textSecondary;
    }
  }

  Future<void> _openConfigFile(BuildContext context) async {
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.any);
      if (picked == null || picked.files.single.path == null) return;
      final file = File(picked.files.single.path!);
      final content = await file.readAsString();

      // Try .nvpn envelope first
      final decoded = NvpnCodec.decode(
        content: content,
        currentHwid: vpn.hardwareId,
      );
      if (decoded.success && decoded.profile != null) {
        await profiles.upsertProfile(decoded.profile!, select: true);
        logs.info('CONFIG', 'Config .nvpn dimuat: ${decoded.profile!.name}',
            level: LogLevel.essential);
        if (context.mounted) {
          _showNotice(context, 'Config Dimuat', decoded.profile!.name);
        }
        return;
      }

      if (decoded.errorCode == 'PASSWORD_REQUIRED' ||
          decoded.errorCode == 'WRONG_PASSWORD') {
        if (!context.mounted) return;
        final pass = await _promptPassword(context);
        if (pass == null || pass.isEmpty) return;
        final retry = NvpnCodec.decode(
          content: content,
          password: pass,
          currentHwid: vpn.hardwareId,
        );
        if (retry.success && retry.profile != null) {
          await profiles.upsertProfile(retry.profile!, select: true);
          logs.info('CONFIG', 'Config terproteksi dimuat: ${retry.profile!.name}');
          return;
        }
        if (context.mounted) {
          _showNotice(
            context,
            'Gagal Membuka',
            retry.errorMessage ?? 'Password tidak valid.',
          );
        }
        return;
      }

      // Fallback: parse URI batch / subscription text
      final imported = await profiles.importFromText(content);
      if (imported > 0) {
        logs.info('CONFIG', '$imported profil diimpor dari file.');
        if (context.mounted) {
          _showNotice(context, 'Berhasil', '$imported profil berhasil diimpor.');
        }
      } else if (context.mounted) {
        _showNotice(
          context,
          'Format Tidak Didukung',
          decoded.errorMessage ?? 'File bukan config .nvpn atau URI VPN valid.',
        );
      }
    } catch (e) {
      if (context.mounted) _showNotice(context, 'Error', e.toString());
    }
  }

  Future<String?> _promptPassword(BuildContext context) async {
    final ctrl = TextEditingController();
    return showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Password Config'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: ctrl,
            obscureText: true,
            placeholder: 'Masukkan password...',
          ),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Buka'),
          ),
        ],
      ),
    );
  }

  void _showNotice(BuildContext context, String title, String message) {
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _pasteClipboard(BuildContext context) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (context.mounted) {
        _showNotice(context, 'Clipboard Kosong', 'Salin link vless/vmess/trojan/ss/hy2/wg terlebih dahulu.');
      }
      return;
    }
    final count = UriParser.parseBatch(text).length;
    if (count > 0) {
      await profiles.importFromText(text);
      logs.info('IMPORT', '$count profil diimpor dari clipboard.');
      if (context.mounted) {
        _showNotice(context, 'Impor Berhasil', '$count profil ditambahkan.');
      }
    } else if (context.mounted) {
      _showNotice(context, 'Tidak Valid', 'Teks clipboard bukan URI VPN yang didukung.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final l = AppStrings.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[vpn, profiles, settings]),
      builder: (context, _) {
        final t = vpn.telemetry;
        final active = profiles.activeProfile;
        final stColor = _statusColor(p, t.status);

        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            CupertinoSliverNavigationBar(
              backgroundColor: const Color(0x00000000),
              border: null,
              largeTitle: Row(
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text('ndikavpn'),
                ],
              ),
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => _pasteClipboard(context),
                child: Icon(CupertinoIcons.doc_on_clipboard, color: p.accent),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 118),
              sliver: SliverList.list(
                children: <Widget>[
                  if (!t.nativeEngineAvailable)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: LiquidGlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        tintColor: AppTokens.warning.withValues(
                          alpha: p.isDark ? 0.16 : 0.12,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(CupertinoIcons.info_circle_fill,
                                size: 18, color: AppTokens.warning),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l.engineNoticeBody,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textPrimary,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Hero Liquid Glass Control Card
                  LiquidGlassContainer(
                    elevated: true,
                    blurSigma: AppTokens.blurRegular,
                    borderRadius: AppTokens.rCard,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                    child: Column(
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            StatusBadge(
                              text: _statusLabel(l, t.status),
                              color: stColor,
                              icon: t.status == VpnConnectionStatus.connected
                                  ? CupertinoIcons.checkmark_shield_fill
                                  : CupertinoIcons.circle_fill,
                            ),
                            Text(
                              formatDuration(t.connectedDuration),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                                fontFeatures: AppTokens.tabular,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        StatusOrbButton(
                          status: t.status,
                          label: t.status.isActive ? l.disconnect : l.connect,
                          onTap: () async {
                            final res = await vpn.toggleConnection();
                            if (res != null && !res.ok && context.mounted) {
                              _showNotice(context, res.code, res.message);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        if (t.message.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              t.message,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: t.status == VpnConnectionStatus.failed
                                    ? AppTokens.danger
                                    : p.textSecondary,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        TrafficSparkline(
                          downloadSamples: vpn.rxHistory,
                          uploadSamples: vpn.txHistory,
                          height: 68,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: MetricTile(
                                icon: CupertinoIcons.arrow_down_circle_fill,
                                iconColor: AppTokens.connected,
                                label: l.download,
                                value: formatBytesPerSec(t.rxBytesPerSec),
                              ),
                            ),
                            Expanded(
                              child: MetricTile(
                                icon: CupertinoIcons.arrow_up_circle_fill,
                                iconColor: p.accent,
                                label: l.upload,
                                value: formatBytesPerSec(t.txBytesPerSec),
                              ),
                            ),
                            Expanded(
                              child: MetricTile(
                                icon: CupertinoIcons.gauge,
                                iconColor: AppTokens.connecting,
                                label: l.latency,
                                value: (t.pingMs ?? active?.lastPingMs) != null
                                    ? '${t.pingMs ?? active!.lastPingMs} ms'
                                    : '--',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  SectionLabel(l.t('Profil Aktif', 'Active Profile')),
                  LiquidGlassCard(
                    onTap: onOpenProfiles,
                    padding: const EdgeInsets.all(14),
                    child: active == null
                        ? Row(
                            children: <Widget>[
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppTokens.rSmall),
                                  color: p.accent.withValues(alpha: 0.16),
                                ),
                                child: Icon(CupertinoIcons.add_circled,
                                    color: p.accent),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      l.noActiveProfile,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l.selectProfileHint,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: p.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(CupertinoIcons.chevron_forward,
                                  size: 16, color: p.textTertiary),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  StatusBadge(
                                    text: active.protocol.shortTag,
                                    color: active.protocol.accentColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      active.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (active.isLocked)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: Icon(CupertinoIcons.lock_fill,
                                          size: 15, color: AppTokens.warning),
                                    ),
                                  Icon(CupertinoIcons.chevron_forward,
                                      size: 16, color: p.textTertiary),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${active.endpointDisplay}  •  ${active.network.toUpperCase()} / ${active.security.toUpperCase()}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: p.textSecondary,
                                  fontFeatures: AppTokens.tabular,
                                ),
                              ),
                              if (active.protection.expiresAt != null) ...<Widget>[
                                const SizedBox(height: 6),
                                Text(
                                  'Expiry: ${active.protection.expiresAt!.toLocal().toString().split(' ').first}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: active.protection.isExpired
                                        ? AppTokens.danger
                                        : AppTokens.warning,
                                  ),
                                ),
                              ],
                              if (active.protection.noteHtml.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: p.divider,
                                    borderRadius:
                                        BorderRadius.circular(AppTokens.rSmall),
                                  ),
                                  child: Text(
                                    active.protection.noteHtml
                                        .replaceAll(RegExp(r'<[^>]*>'), ''),
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),

                  SectionLabel(l.t('Aksi Cepat', 'Quick Actions')),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _QuickActionTile(
                          icon: CupertinoIcons.folder_open,
                          label: l.openConfig,
                          color: AppTokens.connecting,
                          onTap: () => _openConfigFile(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickActionTile(
                          icon: CupertinoIcons.square_arrow_up,
                          label: l.saveConfig,
                          color: p.accent,
                          onTap: () {
                            if (active == null) {
                              _showNotice(context, 'Kosong', 'Pilih profil dulu.');
                              return;
                            }
                            showLiquidGlassSheet<void>(
                              context: context,
                              builder: (_) => SaveConfigSheet(
                                profile: active,
                                logs: logs,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickActionTile(
                          icon: CupertinoIcons.cloud_download,
                          label: l.cloudConfig,
                          color: AppTokens.purple,
                          onTap: () {
                            showLiquidGlassSheet<void>(
                              context: context,
                              builder: (_) => CloudConfigSheet(
                                profiles: profiles,
                                logs: logs,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickActionTile(
                          icon: CupertinoIcons.qrcode_viewfinder,
                          label: l.scanQr,
                          color: AppTokens.connected,
                          onTap: () {
                            Navigator.of(context).push(
                              CupertinoPageRoute<void>(
                                builder: (_) => QrScannerScreen(
                                  profiles: profiles,
                                  logs: logs,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LiquidGlassCard(
                    onTap: () {
                      showLiquidGlassSheet<void>(
                        context: context,
                        builder: (_) => HotspotPairSheet(
                          vpn: vpn,
                          profiles: profiles,
                          logs: logs,
                        ),
                      );
                    },
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppTokens.teal.withValues(alpha: 0.16),
                            borderRadius:
                                BorderRadius.circular(AppTokens.rSmall),
                          ),
                          child: const Icon(CupertinoIcons.tv,
                              size: 18, color: AppTokens.teal),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                l.t('Sambung ke Hotspot HP (TV / Tanpa Kamera)',
                                    'Connect to Phone Hotspot (TV / No Camera)'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                l.t('Auto-deteksi IP & langsung hubungkan (Netflix aman)',
                                    'Auto-detect host IP and connect in 1 tap'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(CupertinoIcons.chevron_forward,
                            size: 16, color: p.textTertiary),
                      ],
                    ),
                  ),

                  SectionLabel(l.t('Ringkasan Jaringan', 'Network Snapshot')),
                  LiquidGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(
                      children: <Widget>[
                        GlassRow(
                          icon: CupertinoIcons.globe,
                          iconColor: AppTokens.connecting,
                          title: l.publicIp,
                          subtitle: t.publicIp.isEmpty ? '--' : t.publicIp,
                          trailing: CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: vpn.refreshPublicIp,
                            child: Icon(CupertinoIcons.refresh,
                                size: 18, color: p.accent),
                          ),
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.chart_bar_alt_fill,
                          iconColor: AppTokens.connected,
                          title: l.t('Total Sesi & Puncak', 'Session Total & Peak'),
                          subtitle:
                              '↓ ${formatTotalBytes(t.totalRxBytes)}  ↑ ${formatTotalBytes(t.totalTxBytes)}  •  ${l.peak}: ${formatBytesPerSec(t.peakRxBytesPerSec)}',
                        ),
                        const GlassDivider(),
                        GlassRow(
                          icon: CupertinoIcons.slider_horizontal_3,
                          iconColor: p.accent,
                          title: 'SOCKS / DNS',
                          subtitle:
                              '${settings.settings.socksEngine.label}  •  DNS ${settings.settings.dnsPrimaryV4}',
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

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return LiquidGlassCard(
      onTap: onTap,
      borderRadius: AppTokens.rMedium,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      child: Column(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: p.isDark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(AppTokens.rSmall),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
