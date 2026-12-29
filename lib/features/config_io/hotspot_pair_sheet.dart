import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import '../../core/models/vpn_profile.dart';
import '../../core/models/vpn_protocol.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

/// Camera-free 1-tap Hotspot pairing sheet designed for Android TV / STB
/// and any device that wants to connect to a phone running ndikavpn Share Net.
class HotspotPairSheet extends StatefulWidget {
  final VpnController vpn;
  final ProfilesController profiles;
  final LogsController logs;

  const HotspotPairSheet({
    super.key,
    required this.vpn,
    required this.profiles,
    required this.logs,
  });

  @override
  State<HotspotPairSheet> createState() => _HotspotPairSheetState();
}

class _HotspotPairSheetState extends State<HotspotPairSheet> {
  final _ipCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _probing = false;
  bool _connecting = false;
  bool _found = false;
  bool _authRequired = false;
  String _mode = 'socks5'; // socks5 | http
  int _socksPort = 10808;
  int _httpPort = 10809;
  String _statusText = 'Mendeteksi IP Hotspot otomatis...';

  @override
  void initState() {
    super.initState();
    _autoDetectAndProbe();
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _autoDetectAndProbe() async {
    setState(() {
      _probing = true;
      _found = false;
      _statusText = 'Mencari HP ndikavpn di jaringan Hotspot...';
    });

    final gw = await widget.vpn.bridge.getWifiGatewayIp();
    final targetIp = gw.isNotEmpty ? gw : '192.168.43.1';
    if (_ipCtrl.text.trim().isEmpty) {
      _ipCtrl.text = targetIp;
    }

    await _probeHost(_ipCtrl.text.trim());
  }

  Future<void> _probeHost(String host) async {
    if (host.isEmpty) {
      setState(() {
        _probing = false;
        _found = false;
        _statusText = 'Masukkan IP Hotspot HP terlebih dahulu.';
      });
      return;
    }
    setState(() {
      _probing = true;
      _found = false;
      _statusText = 'Memeriksa $host...';
    });

    // Try PAC/discovery port 10810 (Native Xray Go) then 10809 (Relay)
    for (final port in const <int>[10810, 10809]) {
      try {
        final uri = Uri.parse('http://$host:$port/ndika-pair');
        final res = await http.get(uri).timeout(const Duration(seconds: 2));
        if (res.statusCode == 200 && res.body.contains('ndikavpn')) {
          final map = jsonDecode(res.body) as Map<String, dynamic>;
          if (!mounted) return;
          setState(() {
            _found = true;
            _probing = false;
            _mode = (map['mode'] as String?) ?? 'socks5';
            _socksPort = (map['socksPort'] as num?)?.toInt() ?? 10808;
            _httpPort = (map['httpPort'] as num?)?.toInt() ?? 10809;
            _authRequired = map['auth'] as bool? ?? false;
            _statusText = _mode == 'socks5'
                ? 'Ditemukan! Mode SOCKS5 Full UDP (Netflix aman).'
                : 'Ditemukan! Mode HTTP Relay (TCP).';
          });
          return;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _probing = false;
      _found = false;
      _statusText =
          'Auto-deteksi belum menemukan host. Pastikan Hotspot tersambung & Share Net aktif di HP utama (atau langsung hubungkan manual ke port 10808).';
    });
  }

  Future<void> _connect({bool forceHttp = false}) async {
    final host = _ipCtrl.text.trim();
    if (host.isEmpty || _connecting) return;
    setState(() => _connecting = true);
    try {
      final useSocks = !forceHttp && (_mode == 'socks5' || !_found);
      final port = useSocks ? _socksPort : _httpPort;
      final now = DateTime.now();
      final profile = VpnProfile(
        id: 'hotspot_client_ndikavpn',
        name: useSocks
            ? 'ndikavpn Hotspot (SOCKS5)'
            : 'ndikavpn Hotspot (HTTP)',
        protocol: useSocks ? VpnProtocol.socks5 : VpnProtocol.http,
        host: host,
        port: port,
        username: _userCtrl.text.trim(),
        password: _passCtrl.text,
        createdAt: now,
        updatedAt: now,
      );
      await widget.profiles.upsertProfile(profile, select: true);
      widget.logs.info('HOTSPOT', 'Auto-pair ke $host:$port (${profile.protocol.shortTag})');
      final res = await widget.vpn.connect(profile);
      if (!mounted) return;
      if (res.ok) {
        Navigator.pop(context);
      } else {
        setState(() => _statusText = 'Gagal menghubungkan: ${res.message}');
      }
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(CupertinoIcons.tv, size: 22, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sambung ke Hotspot HP',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              if (_probing) const CupertinoActivityIndicator(radius: 9),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cocok untuk Android TV & perangkat tanpa kamera. Cukup sambungkan Wi-Fi ke Hotspot HP utama.',
            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
          ),
          const SizedBox(height: 12),
          StatusBadge(
            text: _statusText,
            color: _found ? AppTokens.connected : AppTokens.warning,
            icon: _found
                ? CupertinoIcons.checkmark_circle_fill
                : CupertinoIcons.info_circle_fill,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: CupertinoTextField(
                  controller: _ipCtrl,
                  placeholder: 'IP Hotspot HP (mis. 192.168.43.1)',
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlassButton(
                label: 'Cek',
                busy: _probing,
                onPressed: () => _probeHost(_ipCtrl.text.trim()),
              ),
            ],
          ),
          if (_authRequired) ...<Widget>[
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _userCtrl,
              placeholder: 'Username Basic Auth',
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: _passCtrl,
              obscureText: true,
              placeholder: 'Password Basic Auth',
            ),
          ],
          const SizedBox(height: 14),
          LiquidGlassButton(
            label: _found && _mode == 'http'
                ? 'Hubungkan via HTTP ($_httpPort)'
                : 'Hubungkan Sekarang (SOCKS5 $_socksPort)',
            icon: CupertinoIcons.power,
            primary: true,
            busy: _connecting,
            onPressed: () => _connect(forceHttp: _found && _mode == 'http'),
          ),
        ],
      ),
    );
  }
}
