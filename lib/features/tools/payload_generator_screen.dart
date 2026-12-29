import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../../core/services/payload_generator.dart';
import '../../core/state/profiles_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class PayloadGeneratorScreen extends StatefulWidget {
  final ProfilesController profiles;

  const PayloadGeneratorScreen({super.key, required this.profiles});

  @override
  State<PayloadGeneratorScreen> createState() => _PayloadGeneratorScreenState();
}

class _PayloadGeneratorScreenState extends State<PayloadGeneratorScreen> {
  final _bugCtrl = TextEditingController(text: 'example.com');
  final _outCtrl = TextEditingController();
  String _method = 'GET';
  String _mode = 'normal';
  String _split = 'none';
  bool _keepAlive = true;
  bool _userAgent = true;
  bool _onlineHost = true;
  bool _dualConnect = false;
  List<String> _warnings = const <String>[];

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  void dispose() {
    _bugCtrl.dispose();
    _outCtrl.dispose();
    super.dispose();
  }

  void _generate() {
    final result = PayloadGenerator.generate(
      bugHost: _bugCtrl.text,
      requestMethod: _method,
      injectionMode: _mode,
      splitMode: _split,
      keepAlive: _keepAlive,
      userAgent: _userAgent,
      onlineHost: _onlineHost,
      dualConnect: _dualConnect,
    );
    setState(() {
      _outCtrl.text = result;
      _warnings = PayloadGenerator.validate(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Payload Generator'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {
            Clipboard.setData(ClipboardData(text: _outCtrl.text));
          },
          child: const Icon(CupertinoIcons.doc_on_doc),
        ),
      ),
      child: LiquidGlassMeshBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: <Widget>[
              const SectionLabel('Konfigurasi'),
              LiquidGlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    CupertinoTextField(
                      controller: _bugCtrl,
                      placeholder: 'URL / Bug Host (mis. bug.domain.com)',
                    ),
                    const SizedBox(height: 12),
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: _method,
                      children: const <String, Widget>{
                        'GET': Text('GET'),
                        'POST': Text('POST'),
                        'HEAD': Text('HEAD'),
                        'CONNECT': Text('CONN', style: TextStyle(fontSize: 12)),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _method = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: _mode,
                      children: const <String, Widget>{
                        'normal': Text('Normal', style: TextStyle(fontSize: 12)),
                        'front_inject': Text('Front', style: TextStyle(fontSize: 12)),
                        'back_inject': Text('Back', style: TextStyle(fontSize: 12)),
                        'websocket': Text('WS', style: TextStyle(fontSize: 12)),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _mode = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: _split,
                      children: const <String, Widget>{
                        'none': Text('No Split', style: TextStyle(fontSize: 11)),
                        'split': Text('Split', style: TextStyle(fontSize: 11)),
                        'delay_split': Text('Delay', style: TextStyle(fontSize: 11)),
                        'instant_split': Text('Instant', style: TextStyle(fontSize: 11)),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _split = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    _sw('Keep-Alive', _keepAlive, (v) => setState(() => _keepAlive = v)),
                    _sw('User-Agent', _userAgent, (v) => setState(() => _userAgent = v)),
                    _sw('Online-Host / Upgrade', _onlineHost,
                        (v) => setState(() => _onlineHost = v)),
                    _sw('Dual Connect', _dualConnect,
                        (v) => setState(() => _dualConnect = v)),
                    const SizedBox(height: 10),
                    LiquidGlassButton(
                      label: 'Generate Payload',
                      icon: CupertinoIcons.wand_stars,
                      primary: true,
                      onPressed: _generate,
                    ),
                  ],
                ),
              ),
              const SectionLabel('Hasil Payload'),
              LiquidGlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    CupertinoTextField(
                      controller: _outCtrl,
                      maxLines: 6,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontFamily: 'monospace',
                      ),
                      onChanged: (v) => setState(
                          () => _warnings = PayloadGenerator.validate(v)),
                    ),
                    if (_warnings.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      ..._warnings.map(
                        (w) => Text(
                          '• $w',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTokens.warning,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: PayloadGenerator.placeholders
                          .take(8)
                          .map(
                            (tag) => GestureDetector(
                              onTap: () {
                                _outCtrl.text += tag;
                                setState(() => _warnings =
                                    PayloadGenerator.validate(_outCtrl.text));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: p.accent.withValues(alpha: 0.14),
                                  borderRadius:
                                      BorderRadius.circular(AppTokens.rPill),
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: p.accent,
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    LiquidGlassButton(
                      label: 'Terapkan ke Profil Aktif',
                      icon: CupertinoIcons.checkmark_alt,
                      onPressed: widget.profiles.activeProfile == null
                          ? null
                          : () async {
                              final active = widget.profiles.activeProfile!;
                              await widget.profiles.upsertProfile(
                                active.copyWith(payload: _outCtrl.text),
                              );
                              if (context.mounted) Navigator.pop(context);
                            },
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

  Widget _sw(String label, bool value, ValueChanged<bool> onChanged) {
    final p = GlassPaletteScope.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: TextStyle(fontSize: 14, color: p.textPrimary)),
        CupertinoSwitch(value: value, onChanged: onChanged),
      ],
    );
  }
}
