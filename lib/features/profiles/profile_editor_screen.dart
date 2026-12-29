import 'package:flutter/cupertino.dart';
import '../../core/models/vpn_profile.dart';
import '../../core/models/vpn_protocol.dart';
import '../../core/services/json_validator.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class ProfileEditorScreen extends StatefulWidget {
  final ProfilesController profiles;
  final VpnProfile? existing;

  const ProfileEditorScreen({
    super.key,
    required this.profiles,
    this.existing,
  });

  @override
  State<ProfileEditorScreen> createState() => _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends State<ProfileEditorScreen> {
  late VpnProtocol _protocol;
  late TextEditingController _name;
  late TextEditingController _host;
  late TextEditingController _port;
  late TextEditingController _user;
  late TextEditingController _pass;
  late TextEditingController _uuid;
  late TextEditingController _sni;
  late TextEditingController _path;
  late TextEditingController _hostHeader;
  late TextEditingController _payload;
  late TextEditingController _remoteProxy;
  late TextEditingController _realityPbk;
  late TextEditingController _realitySid;
  late TextEditingController _rawConfig;
  String _network = 'ws';
  String _security = 'tls';
  String _payloadMethod = 'none';
  bool _allowInsecure = false;
  bool _enableMux = false;
  bool _saving = false;
  String? _jsonStatus;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _protocol = e?.protocol ?? VpnProtocol.vless;
    _name = TextEditingController(text: e?.name ?? '');
    _host = TextEditingController(text: e?.host ?? '');
    _port = TextEditingController(text: '${e?.port ?? 443}');
    _user = TextEditingController(text: e?.username ?? '');
    _pass = TextEditingController(text: e?.password ?? '');
    _uuid = TextEditingController(text: e?.uuid ?? '');
    _sni = TextEditingController(text: e?.sni ?? '');
    _path = TextEditingController(text: e?.path ?? '');
    _hostHeader = TextEditingController(text: e?.hostHeader ?? '');
    _payload = TextEditingController(text: e?.payload ?? '');
    _remoteProxy = TextEditingController(text: e?.remoteProxy ?? '');
    _realityPbk = TextEditingController(text: e?.realityPublicKey ?? '');
    _realitySid = TextEditingController(text: e?.realityShortId ?? '');
    _rawConfig = TextEditingController(text: e?.rawConfig ?? '');
    _network = e?.network ?? 'ws';
    _security = e?.security ?? 'tls';
    _payloadMethod = e?.payloadMethod ?? 'none';
    _allowInsecure = e?.allowInsecure ?? false;
    _enableMux = e?.enableMux ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _host.dispose();
    _port.dispose();
    _user.dispose();
    _pass.dispose();
    _uuid.dispose();
    _sni.dispose();
    _path.dispose();
    _hostHeader.dispose();
    _payload.dispose();
    _remoteProxy.dispose();
    _realityPbk.dispose();
    _realitySid.dispose();
    _rawConfig.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    var host = _host.text.trim();
    var portText = _port.text.trim();
    // Auto-split "host:port" (like HTTP Custom) when pasted into Host / IP field.
    if (host.contains(':') &&
        !host.contains('[') &&
        ':'.allMatches(host).length == 1) {
      final idx = host.indexOf(':');
      final maybeHost = host.substring(0, idx).trim();
      final maybePort = int.tryParse(host.substring(idx + 1).trim());
      if (maybeHost.isNotEmpty &&
          maybePort != null &&
          maybePort >= 1 &&
          maybePort <= 65535) {
        host = maybeHost;
        portText = '$maybePort';
      }
    }
    final raw = _rawConfig.text.trim();
    final needsHost = _protocol != VpnProtocol.openvpn &&
        _protocol != VpnProtocol.psiphon;
    if (needsHost && host.isEmpty && raw.isEmpty) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Data Belum Lengkap'),
          content: const Text('Isi Host / IP server (atau Raw Config) terlebih dahulu.'),
          actions: <Widget>[
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final existing = widget.existing;
      final defaultName = host.isNotEmpty
          ? '${_protocol.displayName} $host'
          : '${_protocol.displayName} Profile';
      final profile = (existing ??
              VpnProfile(
                id: 'p_${now.microsecondsSinceEpoch}',
                name: '',
                protocol: _protocol,
                host: '',
                port: 443,
                createdAt: now,
                updatedAt: now,
              ))
          .copyWith(
        name: _name.text.trim().isEmpty ? defaultName : _name.text.trim(),
        protocol: existing?.isLocked == true ? existing!.protocol : _protocol,
        host: host,
        port: int.tryParse(portText) ?? 443,
        username: _user.text.trim(),
        password: _pass.text,
        uuid: _uuid.text.trim(),
        network: _network,
        security: _security,
        sni: _sni.text.trim(),
        path: _path.text.trim(),
        hostHeader: _hostHeader.text.trim(),
        payload: _payload.text,
        remoteProxy: _remoteProxy.text.trim(),
        payloadMethod: _payloadMethod,
        realityPublicKey: _realityPbk.text.trim(),
        realityShortId: _realitySid.text.trim(),
        rawConfig: _rawConfig.text,
        allowInsecure: _allowInsecure,
        enableMux: _enableMux,
        updatedAt: now,
      );
      await widget.profiles.upsertProfile(profile, select: true);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        await showCupertinoDialog<void>(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Gagal Menyimpan'),
            content: Text('$e'),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    final locked = widget.existing?.isLocked ?? false;
    final lockedPayloadOnly =
        widget.existing?.protection.accessMode == ConfigAccessMode.lockPayload;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(widget.existing == null ? 'Profil Baru' : 'Edit Profil'),
        trailing: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const CupertinoActivityIndicator(radius: 9)
              : const Text('Simpan',
                  style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
      child: LiquidGlassMeshBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: <Widget>[
              if (!locked) ...<Widget>[
                const SectionLabel('Protokol'),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: VpnProtocol.values.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final proto = VpnProtocol.values[i];
                      final selected = proto == _protocol;
                      return GestureDetector(
                        onTap: () => setState(() => _protocol = proto),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppTokens.rPill),
                            color: selected ? proto.accentColor : p.surface,
                            border: Border.all(
                              color: selected
                                  ? proto.accentColor
                                  : p.divider,
                            ),
                          ),
                          child: Text(
                            proto.displayName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? CupertinoColors.white
                                  : p.textPrimary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SectionLabel('Server'),
              LiquidGlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: <Widget>[
                    _field('Nama Profil', _name, 'Mis. SG Premium WS'),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          flex: 3,
                          child: _field('Host / IP', _host, 'server.example.com'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _field(
                            'Port',
                            _port,
                            '443',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_protocol == VpnProtocol.vless ||
                        _protocol == VpnProtocol.vmess)
                      _field('UUID', _uuid, 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx')
                    else ...<Widget>[
                      _field('Username', _user, 'user'),
                      const SizedBox(height: 10),
                      _field('Password', _pass, '••••••', obscure: true),
                    ],
                  ],
                ),
              ),
              if (!locked || !lockedPayloadOnly) ...<Widget>[
                if (_protocol.isV2RayFamily) ...<Widget>[
                  const SectionLabel('Transport & TLS / REALITY'),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: <Widget>[
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: _network,
                          children: const <String, Widget>{
                            'tcp': Text('TCP'),
                            'ws': Text('WS'),
                            'grpc': Text('gRPC'),
                            'xhttp': Text('XHTTP'),
                          },
                          onValueChanged: (v) {
                            if (v != null) setState(() => _network = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: _security,
                          children: const <String, Widget>{
                            'none': Text('None'),
                            'tls': Text('TLS'),
                            'reality': Text('REALITY'),
                          },
                          onValueChanged: (v) {
                            if (v != null) setState(() => _security = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        _field('SNI', _sni, 'bug.domain.com'),
                        const SizedBox(height: 10),
                        _field('Host Header', _hostHeader, 'cdn.domain.com'),
                        const SizedBox(height: 10),
                        _field('Path / Service Name', _path, '/vless'),
                        if (_security == 'reality') ...<Widget>[
                          const SizedBox(height: 10),
                          _field('REALITY Public Key', _realityPbk, 'pbk'),
                          const SizedBox(height: 10),
                          _field('REALITY Short ID', _realitySid, 'sid'),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text('Allow Insecure TLS',
                                      style: TextStyle(color: p.textPrimary)),
                                  Text(
                                    'Xray-core v26+ menghapus allowInsecure (diabaikan otomatis untuk Xray).',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: p.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            CupertinoSwitch(
                              value: _allowInsecure,
                              onChanged: (v) =>
                                  setState(() => _allowInsecure = v),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text('Enable Mux',
                                style: TextStyle(color: p.textPrimary)),
                            CupertinoSwitch(
                              value: _enableMux,
                              onChanged: (v) => setState(() => _enableMux = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (_protocol == VpnProtocol.ssh ||
                    _protocol == VpnProtocol.udpCustom) ...<Widget>[
                  const SectionLabel('Payload / Proxy / SlowDNS'),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: <Widget>[
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: _payloadMethod,
                          children: const <String, Widget>{
                            'none': Text('Direct'),
                            'http': Text('HTTP'),
                            'ssl': Text('SSL/SNI'),
                            'slowdns': Text('SlowDNS'),
                          },
                          onValueChanged: (v) {
                            if (v != null) setState(() => _payloadMethod = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        _field('SNI / Bug Host', _sni, 'bug.domain.com'),
                        const SizedBox(height: 10),
                        _field('Remote Proxy', _remoteProxy, '1.2.3.4:8080'),
                        const SizedBox(height: 10),
                        _field('Custom Payload', _payload,
                            'GET / HTTP/1.1[crlf]Host: [host][crlf][crlf]',
                            maxLines: 4),
                      ],
                    ),
                  ),
                ],
                if (_protocol == VpnProtocol.openvpn ||
                    _protocol == VpnProtocol.psiphon ||
                    _protocol.isV2RayFamily) ...<Widget>[
                  SectionLabel(
                    _protocol == VpnProtocol.openvpn
                        ? 'Raw .ovpn Config (Opsional)'
                        : 'Raw JSON Config (Opsional)',
                    trailing: _protocol.isV2RayFamily
                        ? CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              final r = JsonValidator.validate(_rawConfig.text);
                              setState(() {
                                _jsonStatus = r.isValid
                                    ? r.message
                                    : '${r.message}${r.line != null ? " (baris ${r.line}:${r.column})" : ""}';
                                if (r.formatted != null) {
                                  _rawConfig.text = r.formatted!;
                                }
                              });
                            },
                            child: Text('Validasi JSON',
                                style:
                                    TextStyle(fontSize: 12, color: p.accent)),
                          )
                        : null,
                  ),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        CupertinoTextField(
                          controller: _rawConfig,
                          maxLines: 6,
                          placeholder: _protocol == VpnProtocol.openvpn
                              ? 'Tempel isi file .ovpn di sini...'
                              : '{"outbounds": [...]}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontFamily: 'monospace',
                          ),
                        ),
                        if (_jsonStatus != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            _jsonStatus!,
                            style: TextStyle(
                              fontSize: 12,
                              color: _jsonStatus!.contains('valid.')
                                  ? AppTokens.connected
                                  : AppTokens.danger,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 18),
              LiquidGlassButton(
                label: 'Simpan Profil',
                icon: CupertinoIcons.checkmark_alt,
                primary: true,
                busy: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl,
    String placeholder, {
    bool obscure = false,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    final p = GlassPaletteScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        CupertinoTextField(
          controller: ctrl,
          obscureText: obscure,
          maxLines: maxLines,
          keyboardType: keyboardType,
          placeholder: placeholder,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ],
    );
  }
}
