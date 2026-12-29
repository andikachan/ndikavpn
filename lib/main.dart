import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'core/services/storage_service.dart';
import 'core/services/vpn_engine_bridge.dart';
import 'core/state/logs_controller.dart';
import 'core/state/profiles_controller.dart';
import 'core/state/settings_controller.dart';
import 'core/state/vpn_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    systemNavigationBarColor: Color(0x00000000),
  ));

  final storage = StorageService();
  final logs = LogsController();
  final settings = SettingsController(storage);
  final profiles = ProfilesController(storage);
  final bridge = VpnEngineBridge();
  final vpn = VpnController(
    bridge: bridge,
    profiles: profiles,
    settings: settings,
    logs: logs,
  );

  await settings.load();
  await profiles.load();
  await vpn.init();

  runApp(NdikaVpnApp(
    settings: settings,
    profiles: profiles,
    logs: logs,
    vpn: vpn,
  ));
}
