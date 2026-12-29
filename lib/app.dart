import 'package:flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/l10n/app_strings.dart';
import 'core/state/logs_controller.dart';
import 'core/state/profiles_controller.dart';
import 'core/state/settings_controller.dart';
import 'core/state/vpn_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_tokens.dart';
import 'core/widgets/liquid_glass.dart';
import 'core/widgets/tv_cursor_overlay.dart';
import 'features/home/home_screen.dart';
import 'features/logs/logs_screen.dart';
import 'features/profiles/profiles_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/tools/tools_screen.dart';

class NdikaVpnApp extends StatefulWidget {
  final SettingsController settings;
  final ProfilesController profiles;
  final LogsController logs;
  final VpnController vpn;

  const NdikaVpnApp({
    super.key,
    required this.settings,
    required this.profiles,
    required this.logs,
    required this.vpn,
  });

  @override
  State<NdikaVpnApp> createState() => _NdikaVpnAppState();
}

class _NdikaVpnAppState extends State<NdikaVpnApp>
    with WidgetsBindingObserver {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final s = widget.settings.settings;
        final platformBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final brightness = widget.settings.resolveBrightness(platformBrightness);
        final accent = AppTokens.accentFromName(s.accentName);
        final palette = GlassPalette.resolve(
          brightness: brightness,
          accent: accent,
          reduceTransparency: s.reduceTransparency,
          contrast: s.contrast,
        );

        return GlassPaletteScope(
          palette: palette,
          child: CupertinoApp(
            title: 'ndikavpn',
            debugShowCheckedModeBanner: false,
            locale: Locale(s.languageCode),
            supportedLocales: const <Locale>[
              Locale('id'),
              Locale('en'),
            ],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            theme: AppTheme.buildCupertinoTheme(
              brightness: brightness,
              accent: accent,
            ),
            builder: (context, child) {
              return ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  widget.settings,
                  widget.vpn,
                ]),
                builder: (context, _) {
                  final mode = widget.settings.settings.tvCursorMode;
                  final cursorEnabled = mode == 'on' ||
                      (mode == 'auto' && widget.vpn.isAndroidTv);
                  return TvCursorOverlay(
                    enabled: cursorEnabled,
                    child: child ?? const SizedBox.shrink(),
                  );
                },
              );
            },
            home: _MainShell(
              currentIndex: _tabIndex,
              onSelectTab: (i) => setState(() => _tabIndex = i),
              settings: widget.settings,
              profiles: widget.profiles,
              logs: widget.logs,
              vpn: widget.vpn,
            ),
          ),
        );
      },
    );
  }
}

class _MainShell extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final SettingsController settings;
  final ProfilesController profiles;
  final LogsController logs;
  final VpnController vpn;

  const _MainShell({
    required this.currentIndex,
    required this.onSelectTab,
    required this.settings,
    required this.profiles,
    required this.logs,
    required this.vpn,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppStrings.of(context);
    final pages = <Widget>[
      HomeScreen(
        vpn: vpn,
        profiles: profiles,
        settings: settings,
        logs: logs,
        onOpenProfiles: () => onSelectTab(1),
      ),
      ProfilesScreen(
        profiles: profiles,
        vpn: vpn,
        settings: settings,
        logs: logs,
      ),
      ToolsScreen(
        vpn: vpn,
        profiles: profiles,
        settings: settings,
        logs: logs,
      ),
      LogsScreen(logs: logs),
      SettingsScreen(
        settings: settings,
        vpn: vpn,
        logs: logs,
      ),
    ];

    return CupertinoPageScaffold(
      child: LiquidGlassMeshBackground(
        child: Stack(
          children: <Widget>[
            IndexedStack(index: currentIndex, children: pages),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LiquidGlassPillTabBar(
                currentIndex: currentIndex,
                onTap: onSelectTab,
                items: <LiquidTabItem>[
                  LiquidTabItem(
                    icon: CupertinoIcons.house,
                    activeIcon: CupertinoIcons.house_fill,
                    label: l.tabHome,
                  ),
                  LiquidTabItem(
                    icon: CupertinoIcons.square_stack_3d_up,
                    activeIcon: CupertinoIcons.square_stack_3d_up_fill,
                    label: l.tabProfiles,
                  ),
                  LiquidTabItem(
                    icon: CupertinoIcons.wrench,
                    activeIcon: CupertinoIcons.wrench_fill,
                    label: l.tabTools,
                  ),
                  LiquidTabItem(
                    icon: CupertinoIcons.doc_text,
                    activeIcon: CupertinoIcons.doc_text_fill,
                    label: l.tabLogs,
                  ),
                  LiquidTabItem(
                    icon: CupertinoIcons.gear,
                    activeIcon: CupertinoIcons.gear_solid,
                    label: l.tabSettings,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
