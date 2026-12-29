import 'package:flutter/cupertino.dart';
import '../../core/models/routing_rule.dart';
import '../../core/state/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/section_widgets.dart';

class RoutingRulesScreen extends StatelessWidget {
  final SettingsController settings;

  const RoutingRulesScreen({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final rules = settings.routingRules;
        return CupertinoPageScaffold(
          navigationBar: const CupertinoNavigationBar(
            middle: Text('V2Ray Routing Rules'),
          ),
          child: LiquidGlassMeshBackground(
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: <Widget>[
                  const SectionLabel('Preset Cepat'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      LiquidGlassButton(
                        label: '+ Bypass LAN',
                        onPressed: () =>
                            settings.addRule(RoutingRule.presetBypassLan()),
                      ),
                      LiquidGlassButton(
                        label: '+ Block BitTorrent',
                        onPressed: () =>
                            settings.addRule(RoutingRule.presetBlockBitTorrent()),
                      ),
                      LiquidGlassButton(
                        label: '+ Direct Indonesia',
                        onPressed: () =>
                            settings.addRule(RoutingRule.presetDirectIndonesia()),
                      ),
                    ],
                  ),
                  const SectionLabel('Aturan Aktif'),
                  if (rules.isEmpty)
                    const EmptyGlassState(
                      icon: CupertinoIcons.arrow_branch,
                      title: 'Belum Ada Aturan',
                      message: 'Ketuk preset cepat di atas untuk menambahkan aturan routing.',
                    )
                  else
                    ...rules.map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LiquidGlassCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      r.name,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Outbound: ${r.outboundTag.toUpperCase()} • ${r.domains.length} domain • ${r.ips.length} IP',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CupertinoSwitch(
                                value: r.enabled,
                                onChanged: (v) => settings.toggleRule(r.id, v),
                              ),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => settings.removeRule(r.id),
                                child: const Icon(CupertinoIcons.trash,
                                    size: 18, color: AppTokens.danger),
                              ),
                            ],
                          ),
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
