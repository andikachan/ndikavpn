import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/routing_rule.dart';
import '../models/vpn_profile.dart';

/// Persistent local storage for settings, profiles, routing rules, and subscriptions.
/// Sensitive credentials backup/keys use Android Keystore via FlutterSecureStorage.
class StorageService {
  static const _kProfiles = 'ndika_profiles_v1';
  static const _kProfilesFallback = 'ndika_profiles_fallback_v1';
  static const _kActiveProfileId = 'ndika_active_profile_v1';
  static const _kSubscriptions = 'ndika_subscriptions_v1';
  static const _kSettings = 'ndika_settings_v1';
  static const _kRoutingRules = 'ndika_routing_rules_v1';

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<AppSettings> loadSettings() async {
    final p = await _prefs;
    final raw = p.getString(_kSettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final p = await _prefs;
    await p.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  List<VpnProfile> _decodeProfiles(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .whereType<Map>()
        .map((e) => VpnProfile.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<VpnProfile>> loadProfiles() async {
    try {
      final raw = await _secure.read(key: _kProfiles);
      if (raw != null && raw.isNotEmpty) {
        return _decodeProfiles(raw);
      }
    } catch (_) {
      // Fall through to SharedPreferences fallback when Android Keystore fails.
    }
    try {
      final p = await _prefs;
      final fallback = p.getString(_kProfilesFallback);
      if (fallback != null && fallback.isNotEmpty) {
        return _decodeProfiles(fallback);
      }
    } catch (_) {}
    return const <VpnProfile>[];
  }

  Future<void> saveProfiles(List<VpnProfile> profiles) async {
    final encoded = jsonEncode(profiles.map((e) => e.toJson()).toList());
    // Always keep a fallback copy if Keystore/EncryptedSharedPreferences throws.
    var savedSecure = false;
    try {
      await _secure.write(key: _kProfiles, value: encoded);
      savedSecure = true;
    } catch (_) {
      savedSecure = false;
    }
    final p = await _prefs;
    if (savedSecure) {
      await p.remove(_kProfilesFallback);
    } else {
      await p.setString(_kProfilesFallback, encoded);
    }
  }

  Future<String?> loadActiveProfileId() async {
    final p = await _prefs;
    return p.getString(_kActiveProfileId);
  }

  Future<void> saveActiveProfileId(String? id) async {
    final p = await _prefs;
    if (id == null) {
      await p.remove(_kActiveProfileId);
    } else {
      await p.setString(_kActiveProfileId, id);
    }
  }

  Future<List<SubscriptionItem>> loadSubscriptions() async {
    final p = await _prefs;
    final raw = p.getString(_kSubscriptions);
    if (raw == null || raw.isEmpty) return const <SubscriptionItem>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => SubscriptionItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const <SubscriptionItem>[];
    }
  }

  Future<void> saveSubscriptions(List<SubscriptionItem> subs) async {
    final p = await _prefs;
    await p.setString(
      _kSubscriptions,
      jsonEncode(subs.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<RoutingRule>> loadRoutingRules() async {
    final p = await _prefs;
    final raw = p.getString(_kRoutingRules);
    if (raw == null || raw.isEmpty) return const <RoutingRule>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => RoutingRule.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const <RoutingRule>[];
    }
  }

  Future<void> saveRoutingRules(List<RoutingRule> rules) async {
    final p = await _prefs;
    await p.setString(
      _kRoutingRules,
      jsonEncode(rules.map((e) => e.toJson()).toList()),
    );
  }
}
