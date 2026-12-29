import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/log_entry.dart';
import '../models/vpn_profile.dart';
import '../models/vpn_state.dart';
import '../services/network_diagnostics.dart';
import '../services/vpn_engine_bridge.dart';
import 'logs_controller.dart';
import 'profiles_controller.dart';
import 'settings_controller.dart';

class VpnController extends ChangeNotifier {
  final VpnEngineBridge _bridge;
  final ProfilesController _profiles;
  final SettingsController _settings;
  final LogsController _logs;

  VpnTelemetry _telemetry = const VpnTelemetry();
  final List<double> _rxHistory = List<double>.filled(28, 0, growable: true);
  final List<double> _txHistory = List<double>.filled(28, 0, growable: true);
  String _hardwareId = 'Loading...';
  bool _isAndroidTv = false;
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _durationTimer;
  DateTime? _connectedSince;

  VpnController({
    required VpnEngineBridge bridge,
    required ProfilesController profiles,
    required SettingsController settings,
    required LogsController logs,
  })  : _bridge = bridge,
        _profiles = profiles,
        _settings = settings,
        _logs = logs;

  VpnTelemetry get telemetry => _telemetry;
  List<double> get rxHistory => List<double>.unmodifiable(_rxHistory);
  List<double> get txHistory => List<double>.unmodifiable(_txHistory);
  String get hardwareId => _hardwareId;
  bool get isAndroidTv => _isAndroidTv;
  VpnEngineBridge get bridge => _bridge;

  Future<void> init() async {
    _logs.info('APP', 'ndikavpn siap (package: xyz.ndika.vpn).',
        level: LogLevel.essential);
    final available = await _bridge.isEngineAvailable();
    _hardwareId = await _bridge.getHardwareId();
    _isAndroidTv = await _bridge.isAndroidTv();
    _telemetry = _telemetry.copyWith(nativeEngineAvailable: available);
    _logs.info(
      'ENGINE',
      available
          ? 'Native VPN engine terdeteksi dan siap.'
          : 'Native VPN core (.so/.aar) belum terpasang — mode UI & diagnostik aktif.',
      level: LogLevel.essential,
    );

    _sub = _bridge.events.listen((event) {
      final log = VpnEngineBridge.parseLogEvent(event);
      if (log != null) {
        _logs.add(log);
        return;
      }
      final prevStatus = _telemetry.status;
      _telemetry = VpnEngineBridge.parseTelemetryEvent(_telemetry, event);
      if (event['type'] == 'traffic') {
        _pushSample(_telemetry.rxBytesPerSec.toDouble(),
            _telemetry.txBytesPerSec.toDouble());
      }
      if (prevStatus != _telemetry.status) {
        if (_telemetry.status == VpnConnectionStatus.connected) {
          _startDurationTicker();
        } else if (!_telemetry.status.isActive) {
          _stopDurationTicker();
        }
      }
      notifyListeners();
    });

    unawaited(refreshPublicIp());
    notifyListeners();
  }

  void _pushSample(double rx, double tx) {
    if (_rxHistory.length >= 28) _rxHistory.removeAt(0);
    if (_txHistory.length >= 28) _txHistory.removeAt(0);
    _rxHistory.add(rx);
    _txHistory.add(tx);
  }

  void _startDurationTicker() {
    _connectedSince = DateTime.now();
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_connectedSince == null) return;
      _telemetry = _telemetry.copyWith(
        connectedDuration: DateTime.now().difference(_connectedSince!),
      );
      notifyListeners();
    });
  }

  void _stopDurationTicker() {
    _durationTimer?.cancel();
    _durationTimer = null;
    _connectedSince = null;
    _telemetry = _telemetry.copyWith(
      connectedDuration: Duration.zero,
      rxBytesPerSec: 0,
      txBytesPerSec: 0,
    );
  }

  Future<void> refreshPublicIp() async {
    final ip = await NetworkDiagnostics.fetchPublicIp();
    if (ip.isNotEmpty) {
      _telemetry = _telemetry.copyWith(publicIp: ip);
      notifyListeners();
    }
  }

  Future<VpnStartResult?> toggleConnection() async {
    if (_telemetry.status.isActive) {
      await disconnect();
      return null;
    }
    return connect();
  }

  Future<VpnStartResult> connect([VpnProfile? overrideProfile]) async {
    final profile = overrideProfile ?? _profiles.activeProfile;
    if (profile == null) {
      const r = VpnStartResult(
        ok: false,
        code: 'NO_PROFILE',
        message: 'Pilih atau impor profil terlebih dahulu.',
      );
      _logs.info('VPN', r.message, level: LogLevel.essential);
      return r;
    }
    if (profile.protection.isExpired) {
      const r = VpnStartResult(
        ok: false,
        code: 'EXPIRED',
        message: 'Config profil sudah kedaluwarsa.',
      );
      _logs.info('VPN', r.message, level: LogLevel.essential);
      _telemetry = _telemetry.copyWith(
        status: VpnConnectionStatus.failed,
        message: r.message,
        errorCode: r.code,
      );
      notifyListeners();
      return r;
    }

    _telemetry = _telemetry.copyWith(
      status: VpnConnectionStatus.connecting,
      message: 'Menyiapkan ${profile.protocol.displayName} (${profile.endpointDisplay})',
      clearError: true,
    );
    _logs.info(
      'VPN',
      'Memulai ${profile.protocol.displayName} -> ${profile.endpointDisplay}',
      level: LogLevel.essential,
    );
    notifyListeners();

    final permitted = await _bridge.prepareVpnPermission();
    if (!permitted) {
      final available = await _bridge.isEngineAvailable();
      final msg = available
          ? 'Izin VPN sistem ditolak.'
          : 'Native VPN core belum terpasang. Lihat README.md untuk memasang Xray-core / OpenVPN3 / tun2socks.';
      _telemetry = _telemetry.copyWith(
        status: VpnConnectionStatus.failed,
        message: msg,
        errorCode: available ? 'PERMISSION_DENIED' : 'ENGINE_NOT_ATTACHED',
        nativeEngineAvailable: available,
      );
      _logs.info('VPN', msg, level: LogLevel.essential);
      notifyListeners();
      return VpnStartResult(
        ok: false,
        code: available ? 'PERMISSION_DENIED' : 'ENGINE_NOT_ATTACHED',
        message: msg,
      );
    }

    final result = await _bridge.startTunnel(
      profile: profile,
      settings: _settings.settings,
      routingRules: _settings.routingRules,
    );
    if (!result.ok) {
      _telemetry = _telemetry.copyWith(
        status: VpnConnectionStatus.failed,
        message: result.message.isNotEmpty ? result.message : result.code,
        errorCode: result.code,
      );
      _logs.info('VPN', 'Gagal memulai tunnel: ${result.code} — ${result.message}',
          level: LogLevel.essential);
      notifyListeners();
    }
    return result;
  }

  Future<void> disconnect() async {
    _telemetry = _telemetry.copyWith(
      status: VpnConnectionStatus.disconnecting,
      message: 'Menghentikan tunnel...',
    );
    notifyListeners();
    await _bridge.stopTunnel();
    _stopDurationTicker();
    _telemetry = _telemetry.copyWith(
      status: VpnConnectionStatus.disconnected,
      message: '',
      clearError: true,
    );
    _logs.info('VPN', 'Tunnel dihentikan.', level: LogLevel.essential);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _durationTimer?.cancel();
    super.dispose();
  }
}
