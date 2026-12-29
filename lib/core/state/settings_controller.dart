import 'package:flutter/cupertino.dart';
import '../models/app_settings.dart';
import '../models/routing_rule.dart';
import '../services/storage_service.dart';

class SettingsController extends ChangeNotifier {
  final StorageService _storage;
  AppSettings _settings = const AppSettings();
  List<RoutingRule> _routingRules = <RoutingRule>[];
  bool _loaded = false;

  SettingsController(this._storage);

  AppSettings get settings => _settings;
  List<RoutingRule> get routingRules => List<RoutingRule>.unmodifiable(_routingRules);
  bool get loaded => _loaded;

  Brightness resolveBrightness(Brightness platformBrightness) {
    if (_settings.themeMode == 'dark') return Brightness.dark;
    if (_settings.themeMode == 'light') return Brightness.light;
    return platformBrightness;
  }

  Future<void> load() async {
    _settings = await _storage.loadSettings();
    _routingRules = List<RoutingRule>.from(await _storage.loadRoutingRules());
    _loaded = true;
    notifyListeners();
  }

  Future<void> update(AppSettings Function(AppSettings current) updater) async {
    _settings = updater(_settings);
    notifyListeners();
    await _storage.saveSettings(_settings);
  }

  Future<void> addRule(RoutingRule rule) async {
    if (_routingRules.any((r) => r.id == rule.id)) return;
    _routingRules.add(rule);
    notifyListeners();
    await _storage.saveRoutingRules(_routingRules);
  }

  Future<void> toggleRule(String id, bool enabled) async {
    final idx = _routingRules.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    _routingRules[idx] = _routingRules[idx].copyWith(enabled: enabled);
    notifyListeners();
    await _storage.saveRoutingRules(_routingRules);
  }

  Future<void> removeRule(String id) async {
    _routingRules.removeWhere((r) => r.id == id);
    notifyListeners();
    await _storage.saveRoutingRules(_routingRules);
  }

  Future<void> replaceRules(List<RoutingRule> rules) async {
    _routingRules = List<RoutingRule>.from(rules);
    notifyListeners();
    await _storage.saveRoutingRules(_routingRules);
  }
}
