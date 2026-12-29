import 'package:flutter_test/flutter_test.dart';
import 'package:ndikavpn/core/models/app_settings.dart';
import 'package:ndikavpn/core/models/routing_rule.dart';
import 'package:ndikavpn/core/models/vpn_profile.dart';
import 'package:ndikavpn/core/models/vpn_protocol.dart';
import 'package:ndikavpn/core/services/storage_service.dart';
import 'package:ndikavpn/core/state/profiles_controller.dart';
import 'package:ndikavpn/core/state/settings_controller.dart';

class _ConstEmptyStorage extends StorageService {
  List<VpnProfile> savedProfiles = <VpnProfile>[];
  List<RoutingRule> savedRules = <RoutingRule>[];

  @override
  Future<AppSettings> loadSettings() async => const AppSettings();

  @override
  Future<List<VpnProfile>> loadProfiles() async => const <VpnProfile>[];

  @override
  Future<List<SubscriptionItem>> loadSubscriptions() async =>
      const <SubscriptionItem>[];

  @override
  Future<List<RoutingRule>> loadRoutingRules() async => const <RoutingRule>[];

  @override
  Future<String?> loadActiveProfileId() async => null;

  @override
  Future<void> saveActiveProfileId(String? id) async {}

  @override
  Future<void> saveProfiles(List<VpnProfile> profiles) async {
    savedProfiles = List<VpnProfile>.from(profiles);
  }

  @override
  Future<void> saveRoutingRules(List<RoutingRule> rules) async {
    savedRules = List<RoutingRule>.from(rules);
  }
}

void main() {
  test('can add profile and routing rule even if storage returns const []', () async {
    final storage = _ConstEmptyStorage();
    final profiles = ProfilesController(storage);
    final settings = SettingsController(storage);
    await profiles.load();
    await settings.load();

    final now = DateTime(2026, 1, 1);
    await profiles.upsertProfile(
      VpnProfile(
        id: 'p_new',
        name: 'First',
        protocol: VpnProtocol.vless,
        host: 'example.com',
        port: 443,
        createdAt: now,
        updatedAt: now,
      ),
      select: true,
    );
    expect(profiles.profiles.length, 1);
    expect(storage.savedProfiles.length, 1);

    await settings.addRule(RoutingRule.presetBypassLan());
    expect(settings.routingRules.length, 1);
    expect(storage.savedRules.length, 1);
  });
}
