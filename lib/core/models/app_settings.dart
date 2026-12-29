import 'vpn_protocol.dart';

class AppSettings {
  final String themeMode; // system | light | dark
  final String contrast; // normal | medium | high
  final bool reduceTransparency;
  final String accentName; // gold | azure | emerald | purple | teal
  final String languageCode; // id | en
  final bool biometricLock;
  final bool autoReconnect;
  final bool killSwitch;
  final bool ipv6Enabled;
  final int mtu;
  final String dnsPrimaryV4;
  final String dnsFallbackV4;
  final String dnsPrimaryV6;
  final String dnsFallbackV6;
  final String dnsPreset; // cloudflare | adguard | quad9 | google | custom
  final String dohUrl;
  final SocksEngineType socksEngine;
  final bool socksUdpEnabled;
  final int udpgwPort;
  final UpstreamStrategy upstreamStrategy;
  final String autoPingMode; // off | auto_ping | data_ping | ip_finder
  final String autoPingProbe; // http | tcp | dns | stun
  final int autoPingIntervalSec;
  final String autoPingTarget;
  final bool healthCheckEnabled;
  final String healthCheckUrl;
  final int healthCheckIntervalSec;
  final int healthCheckMaxRetry;
  final bool healthCheckAutoStop;
  final String appRoutingMode; // all | exclude | only
  final List<String> routedPackages;
  final bool shareNetEnabled;
  final String shareNetMode; // nonroot | root
  final int shareNetHttpPort;
  final bool shareNetBasicAuth;
  final String shareNetUser;
  final String shareNetPass;
  final bool privacyAccepted;
  final String tvCursorMode; // auto | on | off

  const AppSettings({
    this.themeMode = 'system',
    this.contrast = 'normal',
    this.reduceTransparency = false,
    this.accentName = 'gold',
    this.languageCode = 'id',
    this.biometricLock = false,
    this.autoReconnect = true,
    this.killSwitch = false,
    this.ipv6Enabled = false,
    this.mtu = 1400,
    this.dnsPrimaryV4 = '1.1.1.1',
    this.dnsFallbackV4 = '1.0.0.1',
    this.dnsPrimaryV6 = '2606:4700:4700::1111',
    this.dnsFallbackV6 = '2606:4700:4700::1001',
    this.dnsPreset = 'cloudflare',
    this.dohUrl = 'https://cloudflare-dns.com/dns-query',
    this.socksEngine = SocksEngineType.hevSocks5Tunnel,
    this.socksUdpEnabled = true,
    this.udpgwPort = 7300,
    this.upstreamStrategy = UpstreamStrategy.fastest,
    this.autoPingMode = 'off',
    this.autoPingProbe = 'http',
    this.autoPingIntervalSec = 15,
    this.autoPingTarget = 'http://cp.cloudflare.com/generate_204',
    this.healthCheckEnabled = false,
    this.healthCheckUrl = 'https://cp.cloudflare.com/generate_204',
    this.healthCheckIntervalSec = 30,
    this.healthCheckMaxRetry = 3,
    this.healthCheckAutoStop = false,
    this.appRoutingMode = 'all',
    this.routedPackages = const <String>[],
    this.shareNetEnabled = false,
    this.shareNetMode = 'nonroot',
    this.shareNetHttpPort = 10809,
    this.shareNetBasicAuth = false,
    this.shareNetUser = '',
    this.shareNetPass = '',
    this.privacyAccepted = false,
    this.tvCursorMode = 'auto',
  });

  AppSettings copyWith({
    String? themeMode,
    String? contrast,
    bool? reduceTransparency,
    String? accentName,
    String? languageCode,
    bool? biometricLock,
    bool? autoReconnect,
    bool? killSwitch,
    bool? ipv6Enabled,
    int? mtu,
    String? dnsPrimaryV4,
    String? dnsFallbackV4,
    String? dnsPrimaryV6,
    String? dnsFallbackV6,
    String? dnsPreset,
    String? dohUrl,
    SocksEngineType? socksEngine,
    bool? socksUdpEnabled,
    int? udpgwPort,
    UpstreamStrategy? upstreamStrategy,
    String? autoPingMode,
    String? autoPingProbe,
    int? autoPingIntervalSec,
    String? autoPingTarget,
    bool? healthCheckEnabled,
    String? healthCheckUrl,
    int? healthCheckIntervalSec,
    int? healthCheckMaxRetry,
    bool? healthCheckAutoStop,
    String? appRoutingMode,
    List<String>? routedPackages,
    bool? shareNetEnabled,
    String? shareNetMode,
    int? shareNetHttpPort,
    bool? shareNetBasicAuth,
    String? shareNetUser,
    String? shareNetPass,
    bool? privacyAccepted,
    String? tvCursorMode,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      contrast: contrast ?? this.contrast,
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
      accentName: accentName ?? this.accentName,
      languageCode: languageCode ?? this.languageCode,
      biometricLock: biometricLock ?? this.biometricLock,
      autoReconnect: autoReconnect ?? this.autoReconnect,
      killSwitch: killSwitch ?? this.killSwitch,
      ipv6Enabled: ipv6Enabled ?? this.ipv6Enabled,
      mtu: mtu ?? this.mtu,
      dnsPrimaryV4: dnsPrimaryV4 ?? this.dnsPrimaryV4,
      dnsFallbackV4: dnsFallbackV4 ?? this.dnsFallbackV4,
      dnsPrimaryV6: dnsPrimaryV6 ?? this.dnsPrimaryV6,
      dnsFallbackV6: dnsFallbackV6 ?? this.dnsFallbackV6,
      dnsPreset: dnsPreset ?? this.dnsPreset,
      dohUrl: dohUrl ?? this.dohUrl,
      socksEngine: socksEngine ?? this.socksEngine,
      socksUdpEnabled: socksUdpEnabled ?? this.socksUdpEnabled,
      udpgwPort: udpgwPort ?? this.udpgwPort,
      upstreamStrategy: upstreamStrategy ?? this.upstreamStrategy,
      autoPingMode: autoPingMode ?? this.autoPingMode,
      autoPingProbe: autoPingProbe ?? this.autoPingProbe,
      autoPingIntervalSec: autoPingIntervalSec ?? this.autoPingIntervalSec,
      autoPingTarget: autoPingTarget ?? this.autoPingTarget,
      healthCheckEnabled: healthCheckEnabled ?? this.healthCheckEnabled,
      healthCheckUrl: healthCheckUrl ?? this.healthCheckUrl,
      healthCheckIntervalSec:
          healthCheckIntervalSec ?? this.healthCheckIntervalSec,
      healthCheckMaxRetry: healthCheckMaxRetry ?? this.healthCheckMaxRetry,
      healthCheckAutoStop: healthCheckAutoStop ?? this.healthCheckAutoStop,
      appRoutingMode: appRoutingMode ?? this.appRoutingMode,
      routedPackages: routedPackages ?? this.routedPackages,
      shareNetEnabled: shareNetEnabled ?? this.shareNetEnabled,
      shareNetMode: shareNetMode ?? this.shareNetMode,
      shareNetHttpPort: shareNetHttpPort ?? this.shareNetHttpPort,
      shareNetBasicAuth: shareNetBasicAuth ?? this.shareNetBasicAuth,
      shareNetUser: shareNetUser ?? this.shareNetUser,
      shareNetPass: shareNetPass ?? this.shareNetPass,
      privacyAccepted: privacyAccepted ?? this.privacyAccepted,
      tvCursorMode: tvCursorMode ?? this.tvCursorMode,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'themeMode': themeMode,
        'contrast': contrast,
        'reduceTransparency': reduceTransparency,
        'accentName': accentName,
        'languageCode': languageCode,
        'biometricLock': biometricLock,
        'autoReconnect': autoReconnect,
        'killSwitch': killSwitch,
        'ipv6Enabled': ipv6Enabled,
        'mtu': mtu,
        'dnsPrimaryV4': dnsPrimaryV4,
        'dnsFallbackV4': dnsFallbackV4,
        'dnsPrimaryV6': dnsPrimaryV6,
        'dnsFallbackV6': dnsFallbackV6,
        'dnsPreset': dnsPreset,
        'dohUrl': dohUrl,
        'socksEngine': socksEngine.name,
        'socksUdpEnabled': socksUdpEnabled,
        'udpgwPort': udpgwPort,
        'upstreamStrategy': upstreamStrategy.name,
        'autoPingMode': autoPingMode,
        'autoPingProbe': autoPingProbe,
        'autoPingIntervalSec': autoPingIntervalSec,
        'autoPingTarget': autoPingTarget,
        'healthCheckEnabled': healthCheckEnabled,
        'healthCheckUrl': healthCheckUrl,
        'healthCheckIntervalSec': healthCheckIntervalSec,
        'healthCheckMaxRetry': healthCheckMaxRetry,
        'healthCheckAutoStop': healthCheckAutoStop,
        'appRoutingMode': appRoutingMode,
        'routedPackages': routedPackages,
        'shareNetEnabled': shareNetEnabled,
        'shareNetMode': shareNetMode,
        'shareNetHttpPort': shareNetHttpPort,
        'shareNetBasicAuth': shareNetBasicAuth,
        'shareNetUser': shareNetUser,
        'shareNetPass': shareNetPass,
        'privacyAccepted': privacyAccepted,
        'tvCursorMode': tvCursorMode,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        themeMode: json['themeMode'] as String? ?? 'system',
        contrast: json['contrast'] as String? ?? 'normal',
        reduceTransparency: json['reduceTransparency'] as bool? ?? false,
        accentName: json['accentName'] as String? ?? 'gold',
        languageCode: json['languageCode'] as String? ?? 'id',
        biometricLock: json['biometricLock'] as bool? ?? false,
        autoReconnect: json['autoReconnect'] as bool? ?? true,
        killSwitch: json['killSwitch'] as bool? ?? false,
        ipv6Enabled: json['ipv6Enabled'] as bool? ?? false,
        mtu: (json['mtu'] as num?)?.toInt() ?? 1400,
        dnsPrimaryV4: json['dnsPrimaryV4'] as String? ?? '1.1.1.1',
        dnsFallbackV4: json['dnsFallbackV4'] as String? ?? '1.0.0.1',
        dnsPrimaryV6:
            json['dnsPrimaryV6'] as String? ?? '2606:4700:4700::1111',
        dnsFallbackV6:
            json['dnsFallbackV6'] as String? ?? '2606:4700:4700::1001',
        dnsPreset: json['dnsPreset'] as String? ?? 'cloudflare',
        dohUrl: json['dohUrl'] as String? ??
            'https://cloudflare-dns.com/dns-query',
        socksEngine: SocksEngineType.fromName(json['socksEngine'] as String?),
        socksUdpEnabled: json['socksUdpEnabled'] as bool? ?? true,
        udpgwPort: (json['udpgwPort'] as num?)?.toInt() ?? 7300,
        upstreamStrategy:
            UpstreamStrategy.fromName(json['upstreamStrategy'] as String?),
        autoPingMode: json['autoPingMode'] as String? ?? 'off',
        autoPingProbe: json['autoPingProbe'] as String? ?? 'http',
        autoPingIntervalSec:
            (json['autoPingIntervalSec'] as num?)?.toInt() ?? 15,
        autoPingTarget: json['autoPingTarget'] as String? ??
            'http://cp.cloudflare.com/generate_204',
        healthCheckEnabled: json['healthCheckEnabled'] as bool? ?? false,
        healthCheckUrl: json['healthCheckUrl'] as String? ??
            'https://cp.cloudflare.com/generate_204',
        healthCheckIntervalSec:
            (json['healthCheckIntervalSec'] as num?)?.toInt() ?? 30,
        healthCheckMaxRetry:
            (json['healthCheckMaxRetry'] as num?)?.toInt() ?? 3,
        healthCheckAutoStop: json['healthCheckAutoStop'] as bool? ?? false,
        appRoutingMode: json['appRoutingMode'] as String? ?? 'all',
        routedPackages: List<String>.from(
            json['routedPackages'] as List? ?? const <String>[]),
        shareNetEnabled: json['shareNetEnabled'] as bool? ?? false,
        shareNetMode: json['shareNetMode'] as String? ?? 'nonroot',
        shareNetHttpPort: (json['shareNetHttpPort'] as num?)?.toInt() ?? 10809,
        shareNetBasicAuth: json['shareNetBasicAuth'] as bool? ?? false,
        shareNetUser: json['shareNetUser'] as String? ?? '',
        shareNetPass: json['shareNetPass'] as String? ?? '',
        privacyAccepted: json['privacyAccepted'] as bool? ?? false,
        tvCursorMode: json['tvCursorMode'] as String? ?? 'auto',
      );
}
