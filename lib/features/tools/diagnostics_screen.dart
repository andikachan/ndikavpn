import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../../core/services/network_diagnostics.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class DiagnosticsScreen extends StatefulWidget {
  final VpnController vpn;
  final LogsController logs;

  const DiagnosticsScreen({
    super.key,
    required this.vpn,
    required this.logs,
  });

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  bool _running = false;
  String _ip = '--';
  String _isp = '--';
  String _country = '--';
  String _dnsCheck = '--';

  Future<void> _runDiagnostics() async {
    setState(() => _running = true);
    final ip = await NetworkDiagnostics.fetchPublicIp();
    String isp = '--';
    String country = '--';
    if (ip.isNotEmpty) {
      final info = await NetworkDiagnostics.lookupIpOwner(ip);
      if (info != null) {
        isp = (info['connection']?['org'] ?? info['isp'] ?? '--').toString();
        country = (info['country'] ?? '--').toString();
      }
    }
    final dns = await NetworkDiagnostics.resolveDns('one.one.one.one');
    if (mounted) {
      setState(() {
        _ip = ip.isEmpty ? 'Tidak terjangkau' : ip;
        _isp = isp;
        _country = country;
        _dnsCheck = dns.isNotEmpty ? dns.first : 'Gagal resolve';
        _running = false;
      });
    }
  }

  void _copyRedactedReport() {
    final redacted = widget.logs.exportText().replaceAllMapped(
          RegExp(r'(password|uuid|secret|key)\s*([:=])\s*\S+',
              caseSensitive: false),
          (m) => '${m.group(1)}${m.group(2)}***REDACTED***',
        );
    final report = '''
ndikavpn Diagnostic Report
Public IP: $_ip
ISP/ASN: $_isp
Country: $_country
DNS Test: $_dnsCheck
Native Engine: ${widget.vpn.telemetry.nativeEngineAvailable}
--- LOGS ---
$redacted
''';
    Clipboard.setData(ClipboardData(text: report));
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Diagnostik & Leak Test'),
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
                    LiquidGlassButton(
                      label: 'Jalankan Diagnostik',
                      icon: CupertinoIcons.bolt_horizontal_circle_fill,
                      primary: true,
                      busy: _running,
                      onPressed: _runDiagnostics,
                    ),
                    const SizedBox(height: 10),
                    LiquidGlassButton(
                      label: 'Salin Laporan (Tersamarkan)',
                      icon: CupertinoIcons.doc_on_clipboard,
                      onPressed: _copyRedactedReport,
                    ),
                  ],
                ),
              ),
              const SectionLabel('Hasil'),
              LiquidGlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(
                  children: <Widget>[
                    GlassRow(
                      icon: CupertinoIcons.globe,
                      iconColor: AppTokens.connecting,
                      title: 'IP Publik',
                      subtitle: _ip,
                    ),
                    const GlassDivider(),
                    GlassRow(
                      icon: CupertinoIcons.building_2_fill,
                      iconColor: p.accent,
                      title: 'ISP / ASN',
                      subtitle: _isp,
                    ),
                    const GlassDivider(),
                    GlassRow(
                      icon: CupertinoIcons.flag_fill,
                      iconColor: AppTokens.connected,
                      title: 'Negara',
                      subtitle: _country,
                    ),
                    const GlassDivider(),
                    GlassRow(
                      icon: CupertinoIcons.search_circle_fill,
                      iconColor: AppTokens.purple,
                      title: 'DNS Resolver Check',
                      subtitle: _dnsCheck,
                    ),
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
