import 'dart:async';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/log_entry.dart';
import '../models/routing_rule.dart';
import '../models/vpn_profile.dart';
import '../models/vpn_state.dart';

/// Real MethodChannel / EventChannel bridge to Android's NdikaVpnService.
/// Never fakes or simulates a connected VPN state.
class VpnEngineBridge {
  static const MethodChannel _methods =
      MethodChannel('xyz.ndika.vpn/methods');
  static const EventChannel _events =
      EventChannel('xyz.ndika.vpn/events');

  Stream<Map<String, dynamic>>? _eventStream;

  Stream<Map<String, dynamic>> get events {
    _eventStream ??= _events
        .receiveBroadcastStream()
        .where((e) => e is Map)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .handleError((_) {});
    return _eventStream!;
  }

  Future<bool> isEngineAvailable() async {
    try {
      final res = await _methods.invokeMethod<bool>('isEngineAvailable');
      return res ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<String> getHardwareId() async {
    try {
      final res = await _methods.invokeMethod<String>('getHardwareId');
      return (res != null && res.isNotEmpty) ? res : 'UNAVAILABLE';
    } catch (_) {
      return 'UNAVAILABLE';
    }
  }

  Future<bool> prepareVpnPermission() async {
    try {
      final res = await _methods.invokeMethod<bool>('prepareVpn');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<VpnStartResult> startTunnel({
    required VpnProfile profile,
    required AppSettings settings,
    required List<RoutingRule> routingRules,
  }) async {
    try {
      final res = await _methods.invokeMapMethod<String, dynamic>(
        'startTunnel',
        <String, dynamic>{
          'profile': profile.toJson(),
          'settings': settings.toJson(),
          'routingRules': routingRules.map((e) => e.toJson()).toList(),
        },
      );
      final ok = res?['ok'] as bool? ?? false;
      return VpnStartResult(
        ok: ok,
        code: res?['code'] as String? ?? (ok ? 'OK' : 'ENGINE_NOT_ATTACHED'),
        message: res?['message'] as String? ?? '',
      );
    } on MissingPluginException {
      return const VpnStartResult(
        ok: false,
        code: 'NO_NATIVE_CHANNEL',
        message: 'Native Android channel xyz.ndika.vpn/methods belum aktif.',
      );
    } on PlatformException catch (e) {
      return VpnStartResult(
        ok: false,
        code: e.code,
        message: e.message ?? 'Platform error',
      );
    }
  }

  Future<void> stopTunnel() async {
    try {
      await _methods.invokeMethod<void>('stopTunnel');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> setShareNet({
    required bool enabled,
    required String mode,
    required int httpPort,
    required bool basicAuth,
    required String user,
    required String pass,
    String dnsPrimary = '1.1.1.1',
    bool ipv6Enabled = false,
  }) async {
    try {
      final res = await _methods.invokeMapMethod<String, dynamic>(
        'setShareNet',
        <String, dynamic>{
          'enabled': enabled,
          'mode': mode,
          'httpPort': httpPort,
          'basicAuth': basicAuth,
          'user': user,
          'pass': pass,
          'dnsPrimary': dnsPrimary,
          'ipv6Enabled': ipv6Enabled,
        },
      );
      return res ?? const <String, dynamic>{'running': false};
    } catch (e) {
      return <String, dynamic>{'running': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> getShareNetStatus() async {
    try {
      final res = await _methods.invokeMapMethod<String, dynamic>(
        'getShareNetStatus',
      );
      return res ?? const <String, dynamic>{'running': false};
    } catch (_) {
      return const <String, dynamic>{'running': false};
    }
  }

  Future<String> getWifiGatewayIp() async {
    try {
      return await _methods.invokeMethod<String>('getWifiGatewayIp') ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<bool> isAndroidTv() async {
    try {
      return await _methods.invokeMethod<bool>('isAndroidTv') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openHotspotSettings() async {
    try {
      return await _methods.invokeMethod<bool>('openHotspotSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openSystemBatterySettings() async {
    try {
      return await _methods.invokeMethod<bool>('openBatterySettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openSystemVpnSettings() async {
    try {
      return await _methods.invokeMethod<bool>('openVpnSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final raw = await _methods.invokeListMethod<dynamic>('getInstalledApps');
      if (raw == null) return const <InstalledAppInfo>[];
      return raw
          .whereType<Map>()
          .map((e) => InstalledAppInfo.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const <InstalledAppInfo>[];
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _methods.invokeMethod<bool>('isIgnoringBattery') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestAssistantRole() async {
    try {
      return await _methods.invokeMethod<bool>('requestAssistantRole') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleMobileDataRadio({
    required bool airplaneOn,
    required String mode,
  }) async {
    try {
      return await _methods.invokeMethod<bool>(
            'toggleMobileDataRadio',
            <String, dynamic>{'airplaneOn': airplaneOn, 'mode': mode},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static VpnTelemetry parseTelemetryEvent(
    VpnTelemetry current,
    Map<String, dynamic> event,
  ) {
    final type = event['type'] as String? ?? '';
    if (type == 'state') {
      return current.copyWith(
        status: VpnConnectionStatus.fromName(event['status'] as String?),
        message: event['message'] as String? ?? '',
        errorCode: event['errorCode'] as String?,
        attempt: (event['attempt'] as num?)?.toInt() ?? current.attempt,
        clearError: event['errorCode'] == null,
      );
    }
    if (type == 'traffic') {
      final rx = (event['rxBps'] as num?)?.toInt() ?? 0;
      final tx = (event['txBps'] as num?)?.toInt() ?? 0;
      final peak = rx > current.peakRxBytesPerSec ? rx : current.peakRxBytesPerSec;
      return current.copyWith(
        rxBytesPerSec: rx,
        txBytesPerSec: tx,
        peakRxBytesPerSec: peak,
        totalRxBytes: (event['totalRx'] as num?)?.toInt() ?? current.totalRxBytes,
        totalTxBytes: (event['totalTx'] as num?)?.toInt() ?? current.totalTxBytes,
        pingMs: (event['pingMs'] as num?)?.toInt() ?? current.pingMs,
        publicIp: event['publicIp'] as String? ?? current.publicIp,
      );
    }
    return current;
  }

  static LogEntry? parseLogEvent(Map<String, dynamic> event) {
    if (event['type'] != 'log') return null;
    return LogEntry(
      timestamp: DateTime.now(),
      level: LogLevel.fromName(event['level'] as String?),
      tag: event['tag'] as String? ?? 'CORE',
      message: event['message'] as String? ?? '',
    );
  }
}

class VpnStartResult {
  final bool ok;
  final String code;
  final String message;

  const VpnStartResult({
    required this.ok,
    required this.code,
    required this.message,
  });
}

class InstalledAppInfo {
  final String packageName;
  final String label;
  final bool isSystemApp;

  const InstalledAppInfo({
    required this.packageName,
    required this.label,
    required this.isSystemApp,
  });

  factory InstalledAppInfo.fromMap(Map<String, dynamic> map) => InstalledAppInfo(
        packageName: map['packageName'] as String? ?? '',
        label: map['label'] as String? ?? '',
        isSystemApp: map['isSystemApp'] as bool? ?? false,
      );
}
