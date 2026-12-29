import 'package:flutter/cupertino.dart';
import '../../core/services/network_diagnostics.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class IpFinderScreen extends StatefulWidget {
  final VpnController vpn;
  final LogsController logs;

  const IpFinderScreen({super.key, required this.vpn, required this.logs});

  @override
  State<IpFinderScreen> createState() => _IpFinderScreenState();
}

class _IpFinderScreenState extends State<IpFinderScreen> {
  final _patternCtrl = TextEditingController(text: '100.');
  String _matchMode = 'starts_with';
  String _toggleMode = 'assistant'; // assistant | root
  bool _running = false;
  String _currentIp = '--';
  int _attempts = 0;
  final List<String> _history = <String>[];

  @override
  void dispose() {
    _patternCtrl.dispose();
    super.dispose();
  }

  bool _matches(String ip, String pattern) {
    final pat = pattern.trim();
    if (pat.isEmpty) return false;
    switch (_matchMode) {
      case 'ends_with':
        return ip.endsWith(pat);
      case 'contains':
        return ip.contains(pat);
      case 'exact':
        return ip == pat;
      case 'starts_with':
      default:
        return ip.startsWith(pat);
    }
  }

  Future<void> _start() async {
    setState(() {
      _running = true;
      _attempts = 0;
    });
    const maxAttempts = 12;
    for (var i = 1; i <= maxAttempts && _running; i++) {
      setState(() => _attempts = i);
      final ip = await NetworkDiagnostics.fetchPublicIp();
      if (ip.isNotEmpty) {
        setState(() {
          _currentIp = ip;
          _history.insert(0, ip);
        });
        if (_matches(ip, _patternCtrl.text)) {
          widget.logs.info('IP_FINDER', 'IP cocok ditemukan: $ip');
          setState(() => _running = false);
          return;
        }
      }
      await widget.vpn.bridge.toggleMobileDataRadio(
        airplaneOn: true,
        mode: _toggleMode,
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      await widget.vpn.bridge.toggleMobileDataRadio(
        airplaneOn: false,
        mode: _toggleMode,
      );
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('IP Finder'),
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
                    Text(
                      'IP Saat Ini: $_currentIp',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                        fontFeatures: AppTokens.tabular,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Percobaan: $_attempts',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: p.textSecondary,
                        fontFeatures: AppTokens.tabular,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CupertinoTextField(
                      controller: _patternCtrl,
                      placeholder: 'Pola IP target (mis. 100. / 10.22.)',
                    ),
                    const SizedBox(height: 10),
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: _matchMode,
                      children: const <String, Widget>{
                        'starts_with': Text('Awal', style: TextStyle(fontSize: 12)),
                        'contains': Text('Isi', style: TextStyle(fontSize: 12)),
                        'ends_with': Text('Akhir', style: TextStyle(fontSize: 12)),
                        'exact': Text('Persis', style: TextStyle(fontSize: 12)),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _matchMode = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: _toggleMode,
                      children: const <String, Widget>{
                        'assistant': Text('Assistant (No Root)', style: TextStyle(fontSize: 12)),
                        'root': Text('Root Mode', style: TextStyle(fontSize: 12)),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _toggleMode = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: LiquidGlassButton(
                            label: _running ? 'Hentikan' : 'Mulai Cari',
                            icon: _running
                                ? CupertinoIcons.stop_fill
                                : CupertinoIcons.search,
                            color: _running ? AppTokens.danger : p.accent,
                            primary: true,
                            onPressed: _running
                                ? () => setState(() => _running = false)
                                : _start,
                          ),
                        ),
                        const SizedBox(width: 8),
                        LiquidGlassButton(
                          label: 'Set Asisten',
                          onPressed: widget.vpn.bridge.requestAssistantRole,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_history.isNotEmpty) ...<Widget>[
                const SectionLabel('Riwayat IP'),
                LiquidGlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _history
                        .take(15)
                        .map((ip) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text(
                                ip,
                                style: TextStyle(
                                  fontFamily: 'monospace',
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
