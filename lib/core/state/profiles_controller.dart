import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/vpn_profile.dart';
import '../services/network_diagnostics.dart';
import '../services/storage_service.dart';
import '../services/uri_parser.dart';

class ProfilesController extends ChangeNotifier {
  final StorageService _storage;
  List<VpnProfile> _profiles = <VpnProfile>[];
  List<SubscriptionItem> _subscriptions = <SubscriptionItem>[];
  String? _activeProfileId;
  bool _pingingAll = false;

  ProfilesController(this._storage);

  List<VpnProfile> get profiles => List<VpnProfile>.unmodifiable(_profiles);
  List<SubscriptionItem> get subscriptions =>
      List<SubscriptionItem>.unmodifiable(_subscriptions);
  String? get activeProfileId => _activeProfileId;
  bool get pingingAll => _pingingAll;

  VpnProfile? get activeProfile {
    if (_profiles.isEmpty) return null;
    if (_activeProfileId != null) {
      for (final p in _profiles) {
        if (p.id == _activeProfileId) return p;
      }
    }
    return _profiles.first;
  }

  Future<void> load() async {
    _profiles = List<VpnProfile>.from(await _storage.loadProfiles());
    _subscriptions =
        List<SubscriptionItem>.from(await _storage.loadSubscriptions());
    _activeProfileId = await _storage.loadActiveProfileId();
    if (_activeProfileId == null && _profiles.isNotEmpty) {
      _activeProfileId = _profiles.first.id;
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.saveProfiles(_profiles);
    await _storage.saveActiveProfileId(_activeProfileId);
  }

  Future<void> selectProfile(String id) async {
    _activeProfileId = id;
    notifyListeners();
    await _storage.saveActiveProfileId(id);
  }

  Future<void> upsertProfile(VpnProfile profile, {bool select = false}) async {
    final idx = _profiles.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      _profiles[idx] = profile.copyWith(updatedAt: DateTime.now());
    } else {
      _profiles.insert(0, profile);
    }
    if (select || _activeProfileId == null) {
      _activeProfileId = profile.id;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> duplicateProfile(String id) async {
    final idx = _profiles.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    final src = _profiles[idx];
    final now = DateTime.now();
    final copy = src.copyWith(
      id: 'p_${now.microsecondsSinceEpoch}',
      name: '${src.name} (Copy)',
      createdAt: now,
      updatedAt: now,
      clearPing: true,
    );
    _profiles.insert(idx + 1, copy);
    notifyListeners();
    await _persist();
  }

  Future<void> deleteProfile(String id) async {
    _profiles.removeWhere((p) => p.id == id);
    if (_activeProfileId == id) {
      _activeProfileId = _profiles.isNotEmpty ? _profiles.first.id : null;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _profiles.removeAt(oldIndex);
    _profiles.insert(newIndex, item);
    notifyListeners();
    await _persist();
  }

  Future<int> importFromText(String raw, {String subscriptionId = ''}) async {
    final parsed = UriParser.parseBatch(raw, subscriptionId: subscriptionId);
    if (parsed.isEmpty) return 0;
    for (final p in parsed.reversed) {
      _profiles.insert(0, p);
    }
    _activeProfileId ??= parsed.first.id;
    notifyListeners();
    await _persist();
    return parsed.length;
  }

  Future<int> addAndRefreshSubscription(String name, String url) async {
    final id = 'sub_${DateTime.now().microsecondsSinceEpoch}';
    final res = await http.get(Uri.parse(url.trim())).timeout(
          const Duration(seconds: 12),
        );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final count = await importFromText(res.body, subscriptionId: id);
    _subscriptions.insert(
      0,
      SubscriptionItem(
        id: id,
        name: name.trim().isEmpty ? Uri.parse(url).host : name.trim(),
        url: url.trim(),
        lastUpdated: DateTime.now(),
        nodeCount: count,
      ),
    );
    notifyListeners();
    await _storage.saveSubscriptions(_subscriptions);
    return count;
  }

  Future<void> removeSubscription(String id) async {
    _subscriptions.removeWhere((s) => s.id == id);
    notifyListeners();
    await _storage.saveSubscriptions(_subscriptions);
  }

  Future<VpnProfile?> pingAllAndPickFastest() async {
    if (_profiles.isEmpty || _pingingAll) return null;
    _pingingAll = true;
    notifyListeners();

    VpnProfile? fastest;
    await Future.wait(_profiles.map((p) async {
      final res = await NetworkDiagnostics.tcpPing(p.host, p.port);
      final idx = _profiles.indexWhere((x) => x.id == p.id);
      if (idx >= 0) {
        _profiles[idx] = _profiles[idx].copyWith(
          lastPingMs: res.ms,
          clearPing: res.ms == null,
        );
        if (res.ms != null) {
          if (fastest == null ||
              (res.ms! < (fastest!.lastPingMs ?? 999999))) {
            fastest = _profiles[idx];
          }
        }
      }
    }));

    _pingingAll = false;
    notifyListeners();
    await _persist();
    return fastest;
  }

  Future<int?> pingSingle(String id) async {
    final idx = _profiles.indexWhere((p) => p.id == id);
    if (idx < 0) return null;
    final p = _profiles[idx];
    final res = await NetworkDiagnostics.tcpPing(p.host, p.port);
    _profiles[idx] = p.copyWith(
      lastPingMs: res.ms,
      clearPing: res.ms == null,
    );
    notifyListeners();
    await _persist();
    return res.ms;
  }
}
