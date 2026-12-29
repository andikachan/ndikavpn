import 'package:flutter/cupertino.dart';
import '../../core/services/vpn_engine_bridge.dart';
import '../../core/state/settings_controller.dart';
import '../../core/state/vpn_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/liquid_glass.dart';

class AppRoutingScreen extends StatefulWidget {
  final SettingsController settings;
  final VpnController vpn;

  const AppRoutingScreen({
    super.key,
    required this.settings,
    required this.vpn,
  });

  @override
  State<AppRoutingScreen> createState() => _AppRoutingScreenState();
}

class _AppRoutingScreenState extends State<AppRoutingScreen> {
  final _manualCtrl = TextEditingController();
  List<InstalledAppInfo> _apps = const <InstalledAppInfo>[];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final apps = await widget.vpn.bridge.getInstalledApps();
    if (mounted) {
      setState(() {
        _apps = apps;
        _loading = false;
      });
    }
  }

  void _togglePkg(String pkg) {
    final current = List<String>.from(widget.settings.settings.routedPackages);
    if (current.contains(pkg)) {
      current.remove(pkg);
    } else {
      current.add(pkg);
    }
    widget.settings.update((c) => c.copyWith(routedPackages: current));
  }

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final s = widget.settings.settings;
        final filtered = _apps
            .where((a) =>
                a.label.toLowerCase().contains(_query.toLowerCase()) ||
                a.packageName.toLowerCase().contains(_query.toLowerCase()))
            .toList();

        return CupertinoPageScaffold(
          navigationBar: const CupertinoNavigationBar(
            middle: Text('Per-App Routing'),
          ),
          child: LiquidGlassMeshBackground(
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: <Widget>[
                  CupertinoSlidingSegmentedControl<String>(
                    groupValue: s.appRoutingMode,
                    children: const <String, Widget>{
                      'all': Text('Semua'),
                      'exclude': Text('Kecualikan'),
                      'only': Text('Hanya'),
                    },
                    onValueChanged: (v) {
                      if (v != null) {
                        widget.settings
                            .update((c) => c.copyWith(appRoutingMode: v));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CupertinoTextField(
                          controller: _manualCtrl,
                          placeholder: 'Tambah package (com.contoh.app)',
                        ),
                      ),
                      const SizedBox(width: 8),
                      LiquidGlassButton(
                        label: 'Tambah',
                        primary: true,
                        onPressed: () {
                          final pkg = _manualCtrl.text.trim();
                          if (pkg.isEmpty || pkg == 'xyz.ndika.vpn') return;
                          if (!s.routedPackages.contains(pkg)) {
                            _togglePkg(pkg);
                          }
                          _manualCtrl.clear();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CupertinoSearchTextField(
                    placeholder: 'Cari aplikasi...',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const Center(child: CupertinoActivityIndicator())
                  else if (filtered.isEmpty)
                    LiquidGlassCard(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'Daftar aplikasi diambil dari perangkat Android saat dijalankan di device. Anda tetap dapat menambah package secara manual di atas.\n\nDipilih: ${s.routedPackages.join(", ")}',
                        style: TextStyle(fontSize: 13, color: p.textSecondary),
                      ),
                    )
                  else
                    LiquidGlassCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      child: Column(
                        children: filtered.map((app) {
                          final checked =
                              s.routedPackages.contains(app.packageName);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(app.label,
                                          style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w500,
                                              color: p.textPrimary)),
                                      Text(app.packageName,
                                          style: TextStyle(
                                              fontSize: 11.5,
                                              color: p.textSecondary)),
                                    ],
                                  ),
                                ),
                                CupertinoSwitch(
                                  value: checked,
                                  onChanged: (_) => _togglePkg(app.packageName),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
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
