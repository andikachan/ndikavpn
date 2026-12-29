import 'package:flutter/cupertino.dart';
import '../../core/services/network_diagnostics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class ResponseCheckerScreen extends StatefulWidget {
  const ResponseCheckerScreen({super.key});

  @override
  State<ResponseCheckerScreen> createState() => _ResponseCheckerScreenState();
}

class _ResponseCheckerScreenState extends State<ResponseCheckerScreen> {
  final _targetCtrl = TextEditingController(text: 'https://cp.cloudflare.com/generate_204');
  String _mode = 'http'; // http | dns
  String _method = 'GET';
  bool _loading = false;
  HttpCheckResult? _httpRes;
  List<String> _dnsRes = const <String>[];
  String? _ownerInfo;

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _httpRes = null;
      _dnsRes = const <String>[];
      _ownerInfo = null;
    });

    if (_mode == 'http') {
      final r = await NetworkDiagnostics.checkHttp(
        url: _targetCtrl.text,
        method: _method,
      );
      setState(() => _httpRes = r);
      if (r.remoteIp != null) {
        final owner = await NetworkDiagnostics.lookupIpOwner(r.remoteIp!);
        if (owner != null && mounted) {
          final org = owner['connection']?['org'] ?? owner['isp'] ?? '';
          final country = owner['country'] ?? '';
          setState(() => _ownerInfo = '$org • $country');
        }
      }
    } else {
      final addrs = await NetworkDiagnostics.resolveDns(_targetCtrl.text);
      setState(() => _dnsRes = addrs);
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Response Checker'),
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
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: _mode,
                      children: const <String, Widget>{
                        'http': Text('HTTP / CDN'),
                        'dns': Text('DNS Lookup'),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _mode = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    CupertinoTextField(
                      controller: _targetCtrl,
                      placeholder: _mode == 'http'
                          ? 'https://domain.com'
                          : 'domain.com',
                      keyboardType: TextInputType.url,
                    ),
                    if (_mode == 'http') ...<Widget>[
                      const SizedBox(height: 10),
                      CupertinoSlidingSegmentedControl<String>(
                        groupValue: _method,
                        children: const <String, Widget>{
                          'GET': Text('GET'),
                          'HEAD': Text('HEAD'),
                          'POST': Text('POST'),
                        },
                        onValueChanged: (v) {
                          if (v != null) setState(() => _method = v);
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    LiquidGlassButton(
                      label: 'Mulai Uji',
                      icon: CupertinoIcons.play_fill,
                      primary: true,
                      busy: _loading,
                      onPressed: _run,
                    ),
                  ],
                ),
              ),
              if (_httpRes != null) ...<Widget>[
                const SectionLabel('Hasil HTTP'),
                LiquidGlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          StatusBadge(
                            text: _httpRes!.ok
                                ? 'HTTP ${_httpRes!.statusCode}'
                                : 'FAILED',
                            color: _httpRes!.ok
                                ? AppTokens.connected
                                : AppTokens.danger,
                          ),
                          if (_httpRes!.ok)
                            StatusBadge(
                              text: '${_httpRes!.elapsedMs} ms',
                              color: AppTokens.connecting,
                            ),
                          StatusBadge(
                            text: 'CDN: ${_httpRes!.cdn}',
                            color: p.accent,
                          ),
                        ],
                      ),
                      if (_httpRes!.remoteIp != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          'IP: ${_httpRes!.remoteIp}${_ownerInfo != null ? "  ($_ownerInfo)" : ""}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                      if (_httpRes!.error != null) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(_httpRes!.error!,
                            style: const TextStyle(color: AppTokens.danger)),
                      ],
                      if (_httpRes!.headersText.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          _httpRes!.headersText,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontFamily: 'monospace',
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (_mode == 'dns' && !_loading && _dnsRes.isNotEmpty) ...<Widget>[
                const SectionLabel('Hasil DNS'),
                LiquidGlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _dnsRes
                        .map((e) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text(
                                e,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                  color: p.textPrimary,
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
