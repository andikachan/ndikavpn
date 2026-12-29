import 'package:flutter/cupertino.dart';
import '../../core/state/logs_controller.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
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

  @override
  void initState() {
    super.initState();
    final s = widget.settings.settings;
    _portCtrl = TextEditingController(text: '${s.shareNetHttpPort}');
    _userCtrl = TextEditingController(text: s.shareNetUser);
    _passCtrl = TextEditingController(text: s.shareNetPass);
  }

  @override
  void dispose() {
    _portCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final s = widget.settings.settings;
        return CupertinoPageScaffold(
          navigationBar: const CupertinoNavigationBar(
            middle: Text('Share Net'),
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
                            Text('Aktifkan Share Net',
                                style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary)),
                            CupertinoSwitch(
                              value: s.shareNetEnabled,
                              onChanged: (v) async {
                                final port =
                                    int.tryParse(_portCtrl.text) ?? 10808;
                                await widget.settings.update((c) => c.copyWith(
                                      shareNetEnabled: v,
                                      shareNetHttpPort: port,
                                      shareNetUser: _userCtrl.text.trim(),
                                      shareNetPass: _passCtrl.text,
                                    ));
                                final ok = await widget.vpn.bridge.setShareNet(
                                  enabled: v,
                                  mode: s.shareNetMode,
                                  httpPort: port,
                                  basicAuth: s.shareNetBasicAuth,
                                  user: _userCtrl.text.trim(),
                                  pass: _passCtrl.text,
                                );
                                widget.logs.info(
                                  'SHARENET',
                                  ok
                                      ? 'Share Net ${v ? "aktif" : "nonaktif"}.'
                                      : 'Share Net membutuhkan native proxy listener.',
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: s.shareNetMode,
                          children: const <String, Widget>{
                            'nonroot': Text('Non-Root (Proxy/PAC)'),
                            'root': Text('Root (Transparent)'),
                          },
                          onValueChanged: (v) {
                            if (v != null) {
                              widget.settings
                                  .update((c) => c.copyWith(shareNetMode: v));
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        CupertinoTextField(
                          controller: _portCtrl,
                          keyboardType: TextInputType.number,
                          placeholder: 'Port HTTP Proxy (mis. 10808)',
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
                    ),
                  ),
                  const SectionLabel('Panduan Koneksi'),
                  LiquidGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Pada mode Non-Root, nyalakan Hotspot Wi-Fi lalu atur HTTP Proxy perangkat lain ke IP hotspot perangkat ini dengan port ${s.shareNetHttpPort}. Pada mode Root, trafik diteruskan secara transparan.',
                      style: TextStyle(fontSize: 13, color: p.textSecondary),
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
