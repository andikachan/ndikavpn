import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class ShareNetScreen extends StatefulWidget {
  final SettingsController settings;
  final VpnController vpn;
  final LogsController logs;

  const ShareNetScreen({
    super.key,
    required this.settings,
    required this.vpn,
    required this.logs,
  });

  @override
  State<ShareNetScreen> createState() => _ShareNetScreenState();
}

class _ShareNetScreenState extends State<ShareNetScreen> {
  late TextEditingController _portCtrl;
  late TextEditingController _userCtrl;
  late TextEditingController _passCtrl;
  Map<String, dynamic> _status = const <String, dynamic>{};
  Timer? _pollTimer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final s = widget.settings.settings;
    final initialPort = s.shareNetHttpPort == 10808 ? 10809 : s.shareNetHttpPort;
    _portCtrl = TextEditingController(text: '$initialPort');
    _userCtrl = TextEditingController(text: s.shareNetUser);
    _passCtrl = TextEditingController(text: s.shareNetPass);
    _refreshStatus();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshStatus(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _portCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final st = await widget.vpn.bridge.getShareNetStatus();
    if (mounted) setState(() => _status = st);
  }

  Future<void> _applyShareNet(bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final rawPort = int.tryParse(_portCtrl.text.trim()) ?? 10809;
      final port = rawPort == 10808 ? 10809 : rawPort.clamp(1024, 65530);
      _portCtrl.text = '$port';
      final s = widget.settings.settings;
      await widget.settings.update((c) => c.copyWith(
            shareNetEnabled: enabled,
            shareNetHttpPort: port,
            shareNetUser: _userCtrl.text.trim(),
            shareNetPass: _passCtrl.text,
          ));
      final st = await widget.vpn.bridge.setShareNet(
        enabled: enabled,
        mode: s.shareNetMode,
        httpPort: port,
        basicAuth: s.shareNetBasicAuth,
        user: _userCtrl.text.trim(),
        pass: _passCtrl.text,
        dnsPrimary: s.dnsPrimaryV4,
        ipv6Enabled: s.ipv6Enabled,
      );
      if (mounted) setState(() => _status = st);
      final running = st['running'] as bool? ?? false;
      final err = (st['error'] as String?) ?? '';
      if (err.isNotEmpty) {
        widget.logs.info('SHARENET', 'Error: $err');
        if (mounted) {
          await showCupertinoDialog<void>(
            context: context,
            builder: (ctx) => CupertinoAlertDialog(
              title: const Text('Share Net Gagal'),
              content: Text(err),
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
      } else {
        widget.logs.info(
          'SHARENET',
          running ? 'Share Net aktif (${st['mode']}).' : 'Share Net nonaktif.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reconnectVpn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final rawPort = int.tryParse(_portCtrl.text.trim()) ?? 10809;
      final port = rawPort == 10808 ? 10809 : rawPort.clamp(1024, 65530);
      await widget.settings.update((c) => c.copyWith(
            shareNetEnabled: true,
            shareNetHttpPort: port,
            shareNetUser: _userCtrl.text.trim(),
            shareNetPass: _passCtrl.text,
          ));
      if (widget.vpn.telemetry.status.isActive) {
        await widget.vpn.disconnect();
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      final res = await widget.vpn.connect();
      if (!res.ok) {
        widget.logs.info('SHARENET', 'Gagal menghubungkan VPN: ${res.message}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await _refreshStatus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _copy(String text, String label) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    widget.logs.info('SHARENET', '$label disalin: $text');
  }

  Widget _checkRow(GlassPalette p, bool done, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(
            done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
            size: 18,
            color: done ? AppTokens.connected : p.textTertiary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: done ? p.textPrimary : p.textSecondary,
                fontWeight: done ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[widget.settings, widget.vpn]),
      builder: (context, _) {
        final s = widget.settings.settings;
        final running = _status['running'] as bool? ?? false;
        final ip = (_status['ip'] as String?) ?? '';
        final httpPort = (_status['httpPort'] as num?)?.toInt() ?? s.shareNetHttpPort;
        final socksPort = (_status['socksPort'] as num?)?.toInt() ?? 10808;
        final pacUrl = (_status['pacUrl'] as String?) ?? '';
        final clients = (_status['clients'] as num?)?.toInt() ?? 0;
        final iface = (_status['tetherInterface'] as String?) ?? '';
        final nativeXray = _status['nativeXrayLan'] as bool? ?? false;
        final vpnActive = widget.vpn.telemetry.status.isActive;
        final isRootMode = s.shareNetMode == 'root';
        final hasCreds = s.shareNetBasicAuth &&
            (s.shareNetUser.isNotEmpty || s.shareNetPass.isNotEmpty);
        final clientSocksUri = (!isRootMode && nativeXray && ip.isNotEmpty)
            ? Uri(
                scheme: 'socks5',
                userInfo: hasCreds ? '${s.shareNetUser}:${s.shareNetPass}' : '',
                host: ip,
                port: socksPort,
                fragment: 'ndikavpn-Hotspot',
              ).toString()
            : '';
        final clientHttpUri = (!isRootMode && running && !nativeXray && ip.isNotEmpty)
            ? Uri(
                scheme: 'http',
                userInfo: hasCreds ? '${s.shareNetUser}:${s.shareNetPass}' : '',
                host: ip,
                port: httpPort,
                fragment: 'ndikavpn-HTTP',
              ).toString()
            : '';

        return CupertinoPageScaffold(
          navigationBar: CupertinoNavigationBar(
            middle: const Text('Share Net (Hotspot)'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _refreshStatus,
              child: Icon(CupertinoIcons.refresh, color: p.accent),
            ),
          ),
          child: LiquidGlassMeshBackground(
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: <Widget>[
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Aktifkan Share Net',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  running
                                      ? (isRootMode
                                          ? 'Aktif • Root NAT (Full Speed + UDP)'
                                          : (nativeXray
                                              ? 'Aktif • Native Xray Go (Full Speed)'
                                              : 'Aktif • High-Speed Relay 64KB'))
                                      : 'Nonaktif',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: running
                                        ? AppTokens.connected
                                        : p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            _busy
                                ? const CupertinoActivityIndicator()
                                : CupertinoSwitch(
                                    value: running || s.shareNetEnabled,
                                    onChanged: _applyShareNet,
                                  ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LiquidGlassButton(
                          label: 'Buka Setelan Hotspot HP',
                          icon: CupertinoIcons.wifi,
                          primary: true,
                          onPressed: widget.vpn.bridge.openHotspotSettings,
                        ),
                        const SizedBox(height: 12),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: s.shareNetMode,
                          children: const <String, Widget>{
                            'nonroot': Text('Non-Root (Proxy/PAC)',
                                style: TextStyle(fontSize: 12)),
                            'root': Text('Root (Tanpa Proxy)',
                                style: TextStyle(fontSize: 12)),
                          },
                          onValueChanged: (v) async {
                            if (v == null) return;
                            await widget.settings
                                .update((c) => c.copyWith(shareNetMode: v));
                            if (running) await _applyShareNet(true);
                          },
                        ),
                        if (!isRootMode) ...<Widget>[
                          const SizedBox(height: 12),
                          CupertinoTextField(
                            controller: _portCtrl,
                            keyboardType: TextInputType.number,
                            placeholder: 'Port HTTP Proxy (default 10809)',
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text('Basic Auth',
                                  style: TextStyle(color: p.textPrimary)),
                              CupertinoSwitch(
                                value: s.shareNetBasicAuth,
                                onChanged: (v) => widget.settings.update(
                                    (c) => c.copyWith(shareNetBasicAuth: v)),
                              ),
                            ],
                          ),
                          if (s.shareNetBasicAuth) ...<Widget>[
                            const SizedBox(height: 8),
                            CupertinoTextField(
                              controller: _userCtrl,
                              placeholder: 'Username proxy',
                            ),
                            const SizedBox(height: 8),
                            CupertinoTextField(
                              controller: _passCtrl,
                              obscureText: true,
                              placeholder: 'Password proxy',
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),

                  const SectionLabel('Status & Alamat Koneksi'),
                  LiquidGlassCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 4),
                    child: Column(
                      children: <Widget>[
                        GlassRow(
                          icon: CupertinoIcons.antenna_radiowaves_left_right,
                          iconColor: ip.isNotEmpty
                              ? AppTokens.connected
                              : p.textTertiary,
                          title: 'IP Hotspot${iface.isNotEmpty ? " ($iface)" : ""}',
                          subtitle: ip.isEmpty
                              ? 'Nyalakan Hotspot Wi-Fi terlebih dahulu'
                              : ip,
                          trailing: ip.isNotEmpty
                              ? CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  onPressed: () => _copy(ip, 'IP Hotspot'),
                                  child: Icon(CupertinoIcons.doc_on_doc,
                                      size: 18, color: p.accent),
                                )
                              : null,
                        ),
                        if (!isRootMode) ...<Widget>[
                          const GlassDivider(),
                          GlassRow(
                            icon: CupertinoIcons.globe,
                            iconColor: AppTokens.connecting,
                            title: 'HTTP / HTTPS Proxy',
                            subtitle: ip.isEmpty
                                ? 'Port $httpPort'
                                : '$ip:$httpPort',
                            trailing: ip.isNotEmpty
                                ? CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    onPressed: () =>
                                        _copy('$ip:$httpPort', 'HTTP Proxy'),
                                    child: Icon(CupertinoIcons.doc_on_doc,
                                        size: 18, color: p.accent),
                                  )
                                : null,
                          ),
                          if (nativeXray) ...<Widget>[
                            const GlassDivider(),
                            GlassRow(
                              icon: CupertinoIcons.arrow_swap,
                              iconColor: AppTokens.purple,
                              title: 'SOCKS5 Proxy (Direct Xray Go)',
                              subtitle: ip.isEmpty
                                  ? 'Port $socksPort'
                                  : '$ip:$socksPort',
                              trailing: ip.isNotEmpty
                                  ? CupertinoButton(
                                      padding: EdgeInsets.zero,
                                      onPressed: () => _copy(
                                          '$ip:$socksPort', 'SOCKS5 Proxy'),
                                      child: Icon(CupertinoIcons.doc_on_doc,
                                          size: 18, color: p.accent),
                                    )
                                  : null,
                            ),
                          ],
                          if (pacUrl.isNotEmpty) ...<Widget>[
                            const GlassDivider(),
                            GlassRow(
                              icon: CupertinoIcons.link,
                              iconColor: AppTokens.brandGold,
                              title: 'URL Auto-Config (PAC)',
                              subtitle: pacUrl,
                              trailing: CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => _copy(pacUrl, 'PAC URL'),
                                child: Icon(CupertinoIcons.doc_on_doc,
                                    size: 18, color: p.accent),
                              ),
                            ),
                          ],
                          const GlassDivider(),
                          GlassRow(
                            icon: CupertinoIcons.person_2_fill,
                            iconColor: AppTokens.connected,
                            title: 'Koneksi Klien Aktif',
                            subtitle: '$clients koneksi',
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (!isRootMode) ...<Widget>[
                    const SectionLabel('QR Client Mode (Full UDP • Netflix Aman)'),
                    LiquidGlassCard(
                      padding: const EdgeInsets.all(16),
                      child: clientSocksUri.isNotEmpty
                          ? Column(
                              children: <Widget>[
                                const StatusBadge(
                                  text: 'SOCKS5 Native Xray Go • Full UDP',
                                  color: AppTokens.connected,
                                  icon: CupertinoIcons.checkmark_shield_fill,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Scan dari ndikavpn di HP/TV Android lain',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tanpa root & tanpa atur proxy Wi-Fi. Semua aplikasi (Netflix, game, UDP, DNS) masuk penuh lewat tunnel.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: CupertinoColors.white,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: QrImageView(
                                    data: clientSocksUri,
                                    version: QrVersions.auto,
                                    size: 190,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                LiquidGlassButton(
                                  label: 'Salin Link SOCKS5',
                                  icon: CupertinoIcons.doc_on_doc,
                                  primary: true,
                                  onPressed: () =>
                                      _copy(clientSocksUri, 'SOCKS5 URI'),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  clientHttpUri.isNotEmpty
                                      ? 'Mode Relay HTTP aktif (TCP saja)'
                                      : 'QR Client Mode belum siap',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _checkRow(p, running || s.shareNetEnabled,
                                    'Share Net aktif (Non-Root)'),
                                _checkRow(p, ip.isNotEmpty,
                                    'Hotspot Wi-Fi menyala & IP terdeteksi'),
                                _checkRow(p, vpnActive && nativeXray,
                                    'VPN Xray aktif di mode Native Go (Full UDP)'),
                                if (clientHttpUri.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 12),
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: CupertinoColors.white,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: QrImageView(
                                        data: clientHttpUri,
                                        version: QrVersions.auto,
                                        size: 155,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  LiquidGlassButton(
                                    label: 'Salin Link HTTP Proxy',
                                    icon: CupertinoIcons.doc_on_doc,
                                    onPressed: () =>
                                        _copy(clientHttpUri, 'HTTP URI'),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                if (!running && !s.shareNetEnabled)
                                  LiquidGlassButton(
                                    label: 'Aktifkan Share Net',
                                    icon: CupertinoIcons.power,
                                    primary: true,
                                    busy: _busy,
                                    onPressed: () => _applyShareNet(true),
                                  )
                                else if (ip.isEmpty)
                                  LiquidGlassButton(
                                    label: 'Buka Setelan Hotspot HP',
                                    icon: CupertinoIcons.wifi,
                                    primary: true,
                                    onPressed:
                                        widget.vpn.bridge.openHotspotSettings,
                                  )
                                else
                                  LiquidGlassButton(
                                    label: vpnActive
                                        ? 'Hubungkan Ulang VPN (Aktifkan QR SOCKS5)'
                                        : 'Hubungkan VPN Sekarang',
                                    icon: CupertinoIcons.arrow_2_circlepath,
                                    primary: true,
                                    busy: _busy,
                                    onPressed: _reconnectVpn,
                                  ),
                              ],
                            ),
                    ),
                  ],

                  const SectionLabel('Cara Agar Kecepatan Sama & Netflix Aman'),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      isRootMode
                          ? 'Mode Root (Transparent NAT + Anti DNS/IPv6 Leak):\n'
                              '• Semua trafik Hotspot (Netflix, game, UDP, DNS port 53) langsung lewat antarmuka TUN VPN di kernel Android.\n'
                              '• IPv6 otomatis diblokir saat VPN IPv4-only agar tidak bocor.\n'
                              '• Perangkat lain tidak perlu atur proxy sama sekali — kecepatan identik dengan HP utama.'
                          : '• Untuk HP lain: sambung Hotspot → buka ndikavpn → Pindai QR "Client Mode" di atas.\n'
                              '• Untuk Android TV (tanpa kamera): sambung Hotspot → buka ndikavpn → tekan "Sambung ke Hotspot HP (TV / Tanpa Kamera)" di Beranda (auto-deteksi tanpa ketik proxy!).\n'
                              '• Untuk Laptop / Browser: atur Wi-Fi Proxy Manual ke IP ${ip.isEmpty ? "<IP Hotspot>" : ip} Port $httpPort (atau URL PAC).\n'
                              '• Nyalakan Share Net dulu sebelum Hubungkan VPN agar mode Native Xray Go (Full UDP • Netflix aman) aktif.',
                      style: TextStyle(
                        fontSize: 12.8,
                        color: p.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
