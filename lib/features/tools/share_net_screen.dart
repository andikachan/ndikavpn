import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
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

  void _copy(String text, String label) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    widget.logs.info('SHARENET', '$label disalin: $text');
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return ListenableBuilder(
      listenable: widget.settings,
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
        final isRootMode = s.shareNetMode == 'root';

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

                  const SectionLabel('Cara Agar Kecepatan Sama & Stabil'),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      isRootMode
                          ? 'Mode Root (Transparent NAT) meneruskan seluruh trafik Hotspot (termasuk game/UDP) langsung di kernel Android lewat antarmuka TUN VPN — tanpa perlu atur proxy di perangkat lain dan kecepatan identik dengan HP utama.'
                          : '1. Aktifkan "Aktifkan Share Net" lalu sambungkan VPN (Xray otomatis membuka inbound HTTP & SOCKS5 langsung di core Go tanpa proxy perantara agar kecepatan maksimal).\n'
                              '2. Tekan "Buka Setelan Hotspot HP" lalu nyalakan Hotspot Wi-Fi.\n'
                              '3. Di perangkat lain (HP/Laptop), sambungkan ke Hotspot lalu isi Wi-Fi Proxy → Manual: IP ${ip.isEmpty ? "<IP Hotspot>" : ip}, Port $httpPort (atau mode Otomatis dengan URL PAC).\n'
                              '• Jika mengubah pengaturan Share Net saat VPN aktif, putus & sambungkan ulang VPN agar mode Native Xray Go aktif.',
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
