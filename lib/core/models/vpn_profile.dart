import 'config_protection.dart';
import 'vpn_protocol.dart';

class VpnProfile {
  final String id;
  final String name;
  final VpnProtocol protocol;
  final String host;
  final int port;
  final String username;
  final String password;
  final String uuid;
  final String network; // tcp | ws | grpc | xhttp | mkcp | quic
  final String security; // none | tls | reality
  final String sni;
  final String tlsVersion; // default | 1.0 | 1.1 | 1.2 | 1.3
  final String path;
  final String hostHeader;
  final String alpn;
  final String fingerprint;
  final String flow;
  final String realityPublicKey;
  final String realityShortId;
  final String realitySpiderX;
  final String echConfig;
  final bool allowInsecure;
  final bool enableMux;
  final int muxConcurrency;
  final String ssMethod;
  final String wgPublicKey;
  final String wgSecretKey;
  final String wgPresharedKey;
  final String wgAddress;
  final int wgMtu;
  final String hy2Obfs;
  final String hy2ObfsPassword;
  final String hy2PortRange;
  final int hy2UpMbps;
  final int hy2DownMbps;
  // SSH / Payload / SlowDNS / UDP Custom / OpenVPN / Psiphon
  final String payload;
  final String remoteProxy;
  final String payloadMethod; // none | http | ssl | enhanced | slowdns
  final String slowDnsServer;
  final String slowDnsNs;
  final String slowDnsPubKey;
  final String rawConfig; // JSON (V2Ray), .ovpn (OpenVPN), server entry (Psiphon)
  final String subscriptionId;
  final ConfigProtection protection;
  final int? lastPingMs;
  final int totalRxBytes;
  final int totalTxBytes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VpnProfile({
    required this.id,
    required this.name,
    required this.protocol,
    required this.host,
    required this.port,
    this.username = '',
    this.password = '',
    this.uuid = '',
    this.network = 'tcp',
    this.security = 'none',
    this.sni = '',
    this.tlsVersion = 'default',
    this.path = '',
    this.hostHeader = '',
    this.alpn = '',
    this.fingerprint = 'chrome',
    this.flow = '',
    this.realityPublicKey = '',
    this.realityShortId = '',
    this.realitySpiderX = '',
    this.echConfig = '',
    this.allowInsecure = false,
    this.enableMux = false,
    this.muxConcurrency = 8,
    this.ssMethod = 'chacha20-ietf-poly1305',
    this.wgPublicKey = '',
    this.wgSecretKey = '',
    this.wgPresharedKey = '',
    this.wgAddress = '10.0.0.2/32',
    this.wgMtu = 1280,
    this.hy2Obfs = '',
    this.hy2ObfsPassword = '',
    this.hy2PortRange = '',
    this.hy2UpMbps = 50,
    this.hy2DownMbps = 100,
    this.payload = '',
    this.remoteProxy = '',
    this.payloadMethod = 'none',
    this.slowDnsServer = '1.1.1.1:53',
    this.slowDnsNs = '',
    this.slowDnsPubKey = '',
    this.rawConfig = '',
    this.subscriptionId = '',
    this.protection = const ConfigProtection(),
    this.lastPingMs,
    this.totalRxBytes = 0,
    this.totalTxBytes = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  String get endpointDisplay =>
      host.isEmpty ? '-' : '$host:${port > 0 ? port : 443}';

  bool get isLocked => protection.isLocked;

  VpnProfile copyWith({
    String? id,
    String? name,
    VpnProtocol? protocol,
    String? host,
    int? port,
    String? username,
    String? password,
    String? uuid,
    String? network,
    String? security,
    String? sni,
    String? tlsVersion,
    String? path,
    String? hostHeader,
    String? alpn,
    String? fingerprint,
    String? flow,
    String? realityPublicKey,
    String? realityShortId,
    String? realitySpiderX,
    String? echConfig,
    bool? allowInsecure,
    bool? enableMux,
    int? muxConcurrency,
    String? ssMethod,
    String? wgPublicKey,
    String? wgSecretKey,
    String? wgPresharedKey,
    String? wgAddress,
    int? wgMtu,
    String? hy2Obfs,
    String? hy2ObfsPassword,
    String? hy2PortRange,
    int? hy2UpMbps,
    int? hy2DownMbps,
    String? payload,
    String? remoteProxy,
    String? payloadMethod,
    String? slowDnsServer,
    String? slowDnsNs,
    String? slowDnsPubKey,
    String? rawConfig,
    String? subscriptionId,
    ConfigProtection? protection,
    int? lastPingMs,
    bool clearPing = false,
    int? totalRxBytes,
    int? totalTxBytes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VpnProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      protocol: protocol ?? this.protocol,
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
      uuid: uuid ?? this.uuid,
      network: network ?? this.network,
      security: security ?? this.security,
      sni: sni ?? this.sni,
      tlsVersion: tlsVersion ?? this.tlsVersion,
      path: path ?? this.path,
      hostHeader: hostHeader ?? this.hostHeader,
      alpn: alpn ?? this.alpn,
      fingerprint: fingerprint ?? this.fingerprint,
      flow: flow ?? this.flow,
      realityPublicKey: realityPublicKey ?? this.realityPublicKey,
      realityShortId: realityShortId ?? this.realityShortId,
      realitySpiderX: realitySpiderX ?? this.realitySpiderX,
      echConfig: echConfig ?? this.echConfig,
      allowInsecure: allowInsecure ?? this.allowInsecure,
      enableMux: enableMux ?? this.enableMux,
      muxConcurrency: muxConcurrency ?? this.muxConcurrency,
      ssMethod: ssMethod ?? this.ssMethod,
      wgPublicKey: wgPublicKey ?? this.wgPublicKey,
      wgSecretKey: wgSecretKey ?? this.wgSecretKey,
      wgPresharedKey: wgPresharedKey ?? this.wgPresharedKey,
      wgAddress: wgAddress ?? this.wgAddress,
      wgMtu: wgMtu ?? this.wgMtu,
      hy2Obfs: hy2Obfs ?? this.hy2Obfs,
      hy2ObfsPassword: hy2ObfsPassword ?? this.hy2ObfsPassword,
      hy2PortRange: hy2PortRange ?? this.hy2PortRange,
      hy2UpMbps: hy2UpMbps ?? this.hy2UpMbps,
      hy2DownMbps: hy2DownMbps ?? this.hy2DownMbps,
      payload: payload ?? this.payload,
      remoteProxy: remoteProxy ?? this.remoteProxy,
      payloadMethod: payloadMethod ?? this.payloadMethod,
      slowDnsServer: slowDnsServer ?? this.slowDnsServer,
      slowDnsNs: slowDnsNs ?? this.slowDnsNs,
      slowDnsPubKey: slowDnsPubKey ?? this.slowDnsPubKey,
      rawConfig: rawConfig ?? this.rawConfig,
      subscriptionId: subscriptionId ?? this.subscriptionId,
      protection: protection ?? this.protection,
      lastPingMs: clearPing ? null : (lastPingMs ?? this.lastPingMs),
      totalRxBytes: totalRxBytes ?? this.totalRxBytes,
      totalTxBytes: totalTxBytes ?? this.totalTxBytes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'protocol': protocol.name,
        'host': host,
        'port': port,
        'username': username,
        'password': password,
        'uuid': uuid,
        'network': network,
        'security': security,
        'sni': sni,
        'tlsVersion': tlsVersion,
        'path': path,
        'hostHeader': hostHeader,
        'alpn': alpn,
        'fingerprint': fingerprint,
        'flow': flow,
        'realityPublicKey': realityPublicKey,
        'realityShortId': realityShortId,
        'realitySpiderX': realitySpiderX,
        'echConfig': echConfig,
        'allowInsecure': allowInsecure,
        'enableMux': enableMux,
        'muxConcurrency': muxConcurrency,
        'ssMethod': ssMethod,
        'wgPublicKey': wgPublicKey,
        'wgSecretKey': wgSecretKey,
        'wgPresharedKey': wgPresharedKey,
        'wgAddress': wgAddress,
        'wgMtu': wgMtu,
        'hy2Obfs': hy2Obfs,
        'hy2ObfsPassword': hy2ObfsPassword,
        'hy2PortRange': hy2PortRange,
        'hy2UpMbps': hy2UpMbps,
        'hy2DownMbps': hy2DownMbps,
        'payload': payload,
        'remoteProxy': remoteProxy,
        'payloadMethod': payloadMethod,
        'slowDnsServer': slowDnsServer,
        'slowDnsNs': slowDnsNs,
        'slowDnsPubKey': slowDnsPubKey,
        'rawConfig': rawConfig,
        'subscriptionId': subscriptionId,
        'protection': protection.toJson(),
        'lastPingMs': lastPingMs,
        'totalRxBytes': totalRxBytes,
        'totalTxBytes': totalTxBytes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory VpnProfile.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return VpnProfile(
      id: json['id'] as String? ?? 'p_${now.microsecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Unnamed',
      protocol: VpnProtocol.fromName(json['protocol'] as String?),
      host: json['host'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? 443,
      username: json['username'] as String? ?? '',
      password: json['password'] as String? ?? '',
      uuid: json['uuid'] as String? ?? '',
      network: json['network'] as String? ?? 'tcp',
      security: json['security'] as String? ?? 'none',
      sni: json['sni'] as String? ?? '',
      tlsVersion: json['tlsVersion'] as String? ?? 'default',
      path: json['path'] as String? ?? '',
      hostHeader: json['hostHeader'] as String? ?? '',
      alpn: json['alpn'] as String? ?? '',
      fingerprint: json['fingerprint'] as String? ?? 'chrome',
      flow: json['flow'] as String? ?? '',
      realityPublicKey: json['realityPublicKey'] as String? ?? '',
      realityShortId: json['realityShortId'] as String? ?? '',
      realitySpiderX: json['realitySpiderX'] as String? ?? '',
      echConfig: json['echConfig'] as String? ?? '',
      allowInsecure: json['allowInsecure'] as bool? ?? false,
      enableMux: json['enableMux'] as bool? ?? false,
      muxConcurrency: (json['muxConcurrency'] as num?)?.toInt() ?? 8,
      ssMethod: json['ssMethod'] as String? ?? 'chacha20-ietf-poly1305',
      wgPublicKey: json['wgPublicKey'] as String? ?? '',
      wgSecretKey: json['wgSecretKey'] as String? ?? '',
      wgPresharedKey: json['wgPresharedKey'] as String? ?? '',
      wgAddress: json['wgAddress'] as String? ?? '10.0.0.2/32',
      wgMtu: (json['wgMtu'] as num?)?.toInt() ?? 1280,
      hy2Obfs: json['hy2Obfs'] as String? ?? '',
      hy2ObfsPassword: json['hy2ObfsPassword'] as String? ?? '',
      hy2PortRange: json['hy2PortRange'] as String? ?? '',
      hy2UpMbps: (json['hy2UpMbps'] as num?)?.toInt() ?? 50,
      hy2DownMbps: (json['hy2DownMbps'] as num?)?.toInt() ?? 100,
      payload: json['payload'] as String? ?? '',
      remoteProxy: json['remoteProxy'] as String? ?? '',
      payloadMethod: json['payloadMethod'] as String? ?? 'none',
      slowDnsServer: json['slowDnsServer'] as String? ?? '1.1.1.1:53',
      slowDnsNs: json['slowDnsNs'] as String? ?? '',
      slowDnsPubKey: json['slowDnsPubKey'] as String? ?? '',
      rawConfig: json['rawConfig'] as String? ?? '',
      subscriptionId: json['subscriptionId'] as String? ?? '',
      protection: ConfigProtection.fromJson(
          json['protection'] as Map<String, dynamic>?),
      lastPingMs: (json['lastPingMs'] as num?)?.toInt(),
      totalRxBytes: (json['totalRxBytes'] as num?)?.toInt() ?? 0,
      totalTxBytes: (json['totalTxBytes'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}

class SubscriptionItem {
  final String id;
  final String name;
  final String url;
  final DateTime? lastUpdated;
  final int nodeCount;
  final bool autoUpdate;

  const SubscriptionItem({
    required this.id,
    required this.name,
    required this.url,
    this.lastUpdated,
    this.nodeCount = 0,
    this.autoUpdate = true,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'url': url,
        'lastUpdated': lastUpdated?.toIso8601String(),
        'nodeCount': nodeCount,
        'autoUpdate': autoUpdate,
      };

  factory SubscriptionItem.fromJson(Map<String, dynamic> json) =>
      SubscriptionItem(
        id: json['id'] as String,
        name: json['name'] as String,
        url: json['url'] as String,
        lastUpdated: json['lastUpdated'] != null
            ? DateTime.tryParse(json['lastUpdated'] as String)
            : null,
        nodeCount: (json['nodeCount'] as num?)?.toInt() ?? 0,
        autoUpdate: json['autoUpdate'] as bool? ?? true,
      );
}
