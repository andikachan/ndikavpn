import 'dart:convert';
import '../models/vpn_profile.dart';
import '../models/vpn_protocol.dart';

/// Parses and exports standard VPN share URIs:
/// vless://, vmess://, trojan://, ss://, hysteria2://, hy2://, wg://,
/// socks://, socks5://, http://
class UriParser {
  static String _newId() =>
      'p_${DateTime.now().microsecondsSinceEpoch}_${Object().hashCode.abs()}';

  static String _decodeBase64Flex(String input) {
    var clean = input.trim().replaceAll('\n', '').replaceAll('\r', '');
    final rem = clean.length % 4;
    if (rem > 0) clean += '=' * (4 - rem);
    return utf8.decode(base64Decode(clean), allowMalformed: true);
  }

  /// Parses a single URI line into a [VpnProfile], or returns null if invalid.
  static VpnProfile? parse(String raw, {String subscriptionId = ''}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('vless://')) {
      return _parseVless(trimmed, subscriptionId);
    }
    if (trimmed.startsWith('vmess://')) {
      return _parseVmess(trimmed, subscriptionId);
    }
    if (trimmed.startsWith('trojan://')) {
      return _parseTrojan(trimmed, subscriptionId);
    }
    if (trimmed.startsWith('ss://')) {
      return _parseShadowsocks(trimmed, subscriptionId);
    }
    if (trimmed.startsWith('hysteria2://') || trimmed.startsWith('hy2://')) {
      return _parseHysteria2(trimmed, subscriptionId);
    }
    if (trimmed.startsWith('wg://')) {
      return _parseWireGuard(trimmed, subscriptionId);
    }
    if (trimmed.startsWith('socks5://') || trimmed.startsWith('socks://')) {
      return _parseSocksOrHttp(trimmed, VpnProtocol.socks5, 10808, subscriptionId);
    }
    if (trimmed.startsWith('http://')) {
      return _parseSocksOrHttp(trimmed, VpnProtocol.http, 10809, subscriptionId);
    }
    return null;
  }

  /// Parses multi-line text or Base64 subscription payload.
  static List<VpnProfile> parseBatch(
    String content, {
    String subscriptionId = '',
  }) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return const <VpnProfile>[];

    String text = trimmed;
    if (!text.contains('://')) {
      try {
        text = _decodeBase64Flex(trimmed);
      } catch (_) {
        return const <VpnProfile>[];
      }
    }

    final results = <VpnProfile>[];
    for (final line in text.split(RegExp(r'\r?\n'))) {
      final p = parse(line, subscriptionId: subscriptionId);
      if (p != null) results.add(p);
    }
    return results;
  }

  static VpnProfile? _parseVless(String raw, String subId) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final now = DateTime.now();
    return VpnProfile(
      id: _newId(),
      name: uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '${uri.host}:${uri.port > 0 ? uri.port : 443}',
      protocol: VpnProtocol.vless,
      host: uri.host,
      port: uri.port > 0 ? uri.port : 443,
      uuid: uri.userInfo,
      network: q['type'] ?? 'tcp',
      security: q['security'] ?? 'none',
      sni: q['sni'] ?? q['peer'] ?? '',
      hostHeader: q['host'] ?? '',
      path: q['path'] ?? q['serviceName'] ?? '',
      alpn: q['alpn'] ?? '',
      fingerprint: q['fp'] ?? 'chrome',
      flow: q['flow'] ?? '',
      realityPublicKey: q['pbk'] ?? '',
      realityShortId: q['sid'] ?? '',
      realitySpiderX: q['spx'] ?? '',
      allowInsecure: q['allowInsecure'] == '1' || q['insecure'] == '1',
      subscriptionId: subId,
      createdAt: now,
      updatedAt: now,
    );
  }

  static VpnProfile? _parseVmess(String raw, String subId) {
    try {
      final body = raw.substring('vmess://'.length);
      final jsonStr = _decodeBase64Flex(body);
      final m = jsonDecode(jsonStr) as Map<String, dynamic>;
      final host = (m['add'] ?? '').toString();
      if (host.isEmpty) return null;
      final port = int.tryParse((m['port'] ?? '443').toString()) ?? 443;
      final now = DateTime.now();
      return VpnProfile(
        id: _newId(),
        name: (m['ps'] ?? '$host:$port').toString(),
        protocol: VpnProtocol.vmess,
        host: host,
        port: port,
        uuid: (m['id'] ?? '').toString(),
        network: (m['net'] ?? 'tcp').toString(),
        security: (m['tls'] ?? '').toString() == 'tls' ? 'tls' : 'none',
        sni: (m['sni'] ?? '').toString(),
        hostHeader: (m['host'] ?? '').toString(),
        path: (m['path'] ?? '').toString(),
        alpn: (m['alpn'] ?? '').toString(),
        fingerprint: (m['fp'] ?? 'chrome').toString(),
        subscriptionId: subId,
        createdAt: now,
        updatedAt: now,
      );
    } catch (_) {
      return null;
    }
  }

  static VpnProfile? _parseTrojan(String raw, String subId) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final now = DateTime.now();
    return VpnProfile(
      id: _newId(),
      name: uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '${uri.host}:${uri.port > 0 ? uri.port : 443}',
      protocol: VpnProtocol.trojan,
      host: uri.host,
      port: uri.port > 0 ? uri.port : 443,
      password: Uri.decodeComponent(uri.userInfo),
      network: q['type'] ?? 'tcp',
      security: q['security'] ?? 'tls',
      sni: q['sni'] ?? '',
      hostHeader: q['host'] ?? '',
      path: q['path'] ?? q['serviceName'] ?? '',
      alpn: q['alpn'] ?? '',
      fingerprint: q['fp'] ?? 'chrome',
      allowInsecure: q['allowInsecure'] == '1' || q['insecure'] == '1',
      subscriptionId: subId,
      createdAt: now,
      updatedAt: now,
    );
  }

  static VpnProfile? _parseShadowsocks(String raw, String subId) {
    try {
      var body = raw.substring('ss://'.length);
      var name = '';
      final hashIdx = body.indexOf('#');
      if (hashIdx != -1) {
        name = Uri.decodeComponent(body.substring(hashIdx + 1));
        body = body.substring(0, hashIdx);
      }
      final qIdx = body.indexOf('?');
      if (qIdx != -1) body = body.substring(0, qIdx);

      String method = 'chacha20-ietf-poly1305';
      String pass = '';
      String host = '';
      int port = 8388;

      if (body.contains('@')) {
        final parts = body.split('@');
        final credsRaw = parts[0].contains(':')
            ? parts[0]
            : _decodeBase64Flex(parts[0]);
        final cIdx = credsRaw.indexOf(':');
        if (cIdx > 0) {
          method = credsRaw.substring(0, cIdx);
          pass = credsRaw.substring(cIdx + 1);
        }
        final hp = parts[1];
        final hpIdx = hp.lastIndexOf(':');
        host = hp.substring(0, hpIdx);
        port = int.tryParse(hp.substring(hpIdx + 1)) ?? 8388;
      } else {
        final decoded = _decodeBase64Flex(body);
        final atIdx = decoded.lastIndexOf('@');
        if (atIdx < 0) return null;
        final creds = decoded.substring(0, atIdx);
        final cIdx = creds.indexOf(':');
        method = creds.substring(0, cIdx);
        pass = creds.substring(cIdx + 1);
        final hp = decoded.substring(atIdx + 1);
        final hpIdx = hp.lastIndexOf(':');
        host = hp.substring(0, hpIdx);
        port = int.tryParse(hp.substring(hpIdx + 1)) ?? 8388;
      }
      if (host.isEmpty) return null;
      final now = DateTime.now();
      return VpnProfile(
        id: _newId(),
        name: name.isNotEmpty ? name : '$host:$port',
        protocol: VpnProtocol.shadowsocks,
        host: host,
        port: port,
        ssMethod: method,
        password: pass,
        subscriptionId: subId,
        createdAt: now,
        updatedAt: now,
      );
    } catch (_) {
      return null;
    }
  }

  static VpnProfile? _parseHysteria2(String raw, String subId) {
    final normalized = raw.replaceFirst('hy2://', 'hysteria2://');
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final now = DateTime.now();
    return VpnProfile(
      id: _newId(),
      name: uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '${uri.host}:${uri.port > 0 ? uri.port : 443}',
      protocol: VpnProtocol.hysteria2,
      host: uri.host,
      port: uri.port > 0 ? uri.port : 443,
      password: Uri.decodeComponent(uri.userInfo),
      security: 'tls',
      sni: q['sni'] ?? '',
      hy2Obfs: q['obfs'] ?? '',
      hy2ObfsPassword: q['obfs-password'] ?? '',
      allowInsecure: q['insecure'] == '1',
      subscriptionId: subId,
      createdAt: now,
      updatedAt: now,
    );
  }

  static VpnProfile? _parseWireGuard(String raw, String subId) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final now = DateTime.now();
    return VpnProfile(
      id: _newId(),
      name: uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '${uri.host}:${uri.port > 0 ? uri.port : 51820}',
      protocol: VpnProtocol.wireguard,
      host: uri.host,
      port: uri.port > 0 ? uri.port : 51820,
      wgSecretKey: Uri.decodeComponent(uri.userInfo),
      wgPublicKey: q['publickey'] ?? '',
      wgPresharedKey: q['presharedkey'] ?? '',
      wgAddress: q['address'] ?? '10.0.0.2/32',
      wgMtu: int.tryParse(q['mtu'] ?? '1280') ?? 1280,
      subscriptionId: subId,
      createdAt: now,
      updatedAt: now,
    );
  }

  static VpnProfile? _parseSocksOrHttp(
    String raw,
    VpnProtocol proto,
    int defaultPort,
    String subId,
  ) {
    final normalized = raw.startsWith('socks://')
        ? raw.replaceFirst('socks://', 'socks5://')
        : raw;
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return null;

    var user = '';
    var pass = '';
    if (uri.userInfo.isNotEmpty) {
      final decodedInfo = uri.userInfo.contains(':')
          ? Uri.decodeComponent(uri.userInfo)
          : (() {
              try {
                final b = _decodeBase64Flex(uri.userInfo);
                return b.contains(':') ? b : Uri.decodeComponent(uri.userInfo);
              } catch (_) {
                return Uri.decodeComponent(uri.userInfo);
              }
            })();
      final sep = decodedInfo.indexOf(':');
      if (sep >= 0) {
        user = decodedInfo.substring(0, sep);
        pass = decodedInfo.substring(sep + 1);
      } else {
        user = decodedInfo;
      }
    }

    final port = uri.port > 0 ? uri.port : defaultPort;
    final now = DateTime.now();
    return VpnProfile(
      id: _newId(),
      name: uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '${proto.displayName} ${uri.host}:$port',
      protocol: proto,
      host: uri.host,
      port: port,
      username: user,
      password: pass,
      subscriptionId: subId,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Exports a profile to a shareable URI when supported.
  static String? export(VpnProfile p) {
    final tag = Uri.encodeComponent(p.name);
    switch (p.protocol) {
      case VpnProtocol.vless:
        final params = <String, String>{
          'type': p.network,
          'security': p.security,
          if (p.sni.isNotEmpty) 'sni': p.sni,
          if (p.hostHeader.isNotEmpty) 'host': p.hostHeader,
          if (p.path.isNotEmpty) 'path': p.path,
          if (p.alpn.isNotEmpty) 'alpn': p.alpn,
          if (p.fingerprint.isNotEmpty) 'fp': p.fingerprint,
          if (p.flow.isNotEmpty) 'flow': p.flow,
          if (p.realityPublicKey.isNotEmpty) 'pbk': p.realityPublicKey,
          if (p.realityShortId.isNotEmpty) 'sid': p.realityShortId,
          if (p.allowInsecure) 'allowInsecure': '1',
        };
        return Uri(
          scheme: 'vless',
          userInfo: p.uuid,
          host: p.host,
          port: p.port,
          queryParameters: params,
          fragment: tag,
        ).toString();
      case VpnProtocol.vmess:
        final map = <String, dynamic>{
          'v': '2',
          'ps': p.name,
          'add': p.host,
          'port': '${p.port}',
          'id': p.uuid,
          'aid': '0',
          'net': p.network,
          'type': 'none',
          'host': p.hostHeader,
          'path': p.path,
          'tls': p.security == 'tls' ? 'tls' : '',
          'sni': p.sni,
          'alpn': p.alpn,
          'fp': p.fingerprint,
        };
        return 'vmess://${base64Encode(utf8.encode(jsonEncode(map)))}';
      case VpnProtocol.trojan:
        final params = <String, String>{
          'type': p.network,
          'security': p.security,
          if (p.sni.isNotEmpty) 'sni': p.sni,
          if (p.hostHeader.isNotEmpty) 'host': p.hostHeader,
          if (p.path.isNotEmpty) 'path': p.path,
          if (p.allowInsecure) 'allowInsecure': '1',
        };
        return Uri(
          scheme: 'trojan',
          userInfo: p.password,
          host: p.host,
          port: p.port,
          queryParameters: params,
          fragment: tag,
        ).toString();
      case VpnProtocol.shadowsocks:
        final creds = base64Encode(utf8.encode('${p.ssMethod}:${p.password}'));
        return 'ss://$creds@${p.host}:${p.port}#$tag';
      case VpnProtocol.hysteria2:
        final params = <String, String>{
          if (p.sni.isNotEmpty) 'sni': p.sni,
          if (p.hy2Obfs.isNotEmpty) 'obfs': p.hy2Obfs,
          if (p.hy2ObfsPassword.isNotEmpty) 'obfs-password': p.hy2ObfsPassword,
          if (p.allowInsecure) 'insecure': '1',
        };
        return Uri(
          scheme: 'hysteria2',
          userInfo: p.password,
          host: p.host,
          port: p.port,
          queryParameters: params.isEmpty ? null : params,
          fragment: tag,
        ).toString();
      case VpnProtocol.wireguard:
        final params = <String, String>{
          'publickey': p.wgPublicKey,
          if (p.wgPresharedKey.isNotEmpty) 'presharedkey': p.wgPresharedKey,
          'address': p.wgAddress,
          'mtu': '${p.wgMtu}',
        };
        return Uri(
          scheme: 'wg',
          userInfo: p.wgSecretKey,
          host: p.host,
          port: p.port,
          queryParameters: params,
          fragment: tag,
        ).toString();
      case VpnProtocol.socks5:
        final hasCreds = p.username.isNotEmpty || p.password.isNotEmpty;
        return Uri(
          scheme: 'socks5',
          userInfo: hasCreds ? '${p.username}:${p.password}' : '',
          host: p.host,
          port: p.port,
          fragment: tag,
        ).toString();
      case VpnProtocol.http:
        final hasCreds = p.username.isNotEmpty || p.password.isNotEmpty;
        return Uri(
          scheme: 'http',
          userInfo: hasCreds ? '${p.username}:${p.password}' : '',
          host: p.host,
          port: p.port,
          fragment: tag,
        ).toString();
      default:
        return null;
    }
  }
}
