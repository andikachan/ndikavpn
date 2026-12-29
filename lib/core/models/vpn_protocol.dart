import 'package:flutter/cupertino.dart';
import '../theme/app_tokens.dart';

enum VpnProtocol {
  vless,
  vmess,
  trojan,
  shadowsocks,
  hysteria2,
  wireguard,
  ssh,
  openvpn,
  psiphon,
  udpCustom,
  socks5,
  http;

  String get displayName {
    switch (this) {
      case VpnProtocol.vless:
        return 'VLESS';
      case VpnProtocol.vmess:
        return 'VMess';
      case VpnProtocol.trojan:
        return 'Trojan';
      case VpnProtocol.shadowsocks:
        return 'Shadowsocks';
      case VpnProtocol.hysteria2:
        return 'Hysteria2';
      case VpnProtocol.wireguard:
        return 'WireGuard';
      case VpnProtocol.ssh:
        return 'SSH';
      case VpnProtocol.openvpn:
        return 'OpenVPN';
      case VpnProtocol.psiphon:
        return 'Psiphon';
      case VpnProtocol.udpCustom:
        return 'UDP Custom';
      case VpnProtocol.socks5:
        return 'SOCKS5';
      case VpnProtocol.http:
        return 'HTTP';
    }
  }

  String get shortTag {
    switch (this) {
      case VpnProtocol.shadowsocks:
        return 'SS';
      case VpnProtocol.hysteria2:
        return 'HY2';
      case VpnProtocol.wireguard:
        return 'WG';
      case VpnProtocol.openvpn:
        return 'OVPN';
      case VpnProtocol.psiphon:
        return 'PSI';
      case VpnProtocol.udpCustom:
        return 'UDP';
      default:
        return displayName.toUpperCase();
    }
  }

  Color get accentColor {
    switch (this) {
      case VpnProtocol.vless:
      case VpnProtocol.vmess:
        return AppTokens.connecting;
      case VpnProtocol.trojan:
      case VpnProtocol.hysteria2:
        return AppTokens.purple;
      case VpnProtocol.shadowsocks:
      case VpnProtocol.wireguard:
        return AppTokens.connected;
      case VpnProtocol.ssh:
      case VpnProtocol.udpCustom:
        return AppTokens.brandGold;
      case VpnProtocol.openvpn:
      case VpnProtocol.psiphon:
        return AppTokens.teal;
      case VpnProtocol.socks5:
      case VpnProtocol.http:
        return AppTokens.warning;
    }
  }

  bool get isV2RayFamily =>
      this == vless ||
      this == vmess ||
      this == trojan ||
      this == shadowsocks ||
      this == hysteria2 ||
      this == wireguard ||
      this == socks5 ||
      this == http;

  static VpnProtocol fromName(String? value) {
    for (final p in VpnProtocol.values) {
      if (p.name.toLowerCase() == (value ?? '').toLowerCase()) {
        return p;
      }
    }
    return VpnProtocol.vless;
  }
}

enum ConfigAccessMode {
  unlocked,
  lockPayload,
  lockAll,
  unlockUserPassOnly;

  String get label {
    switch (this) {
      case ConfigAccessMode.unlocked:
        return 'Unlocked';
      case ConfigAccessMode.lockPayload:
        return 'Lock Payload';
      case ConfigAccessMode.lockAll:
        return 'Lock All';
      case ConfigAccessMode.unlockUserPassOnly:
        return 'Unlock User/Pass';
    }
  }

  static ConfigAccessMode fromName(String? value) {
    for (final m in ConfigAccessMode.values) {
      if (m.name == value) return m;
    }
    return ConfigAccessMode.unlocked;
  }
}

enum UpstreamStrategy {
  fastest,
  preferPrimary,
  roundRobin,
  sticky;

  static UpstreamStrategy fromName(String? value) {
    for (final s in UpstreamStrategy.values) {
      if (s.name == value) return s;
    }
    return UpstreamStrategy.fastest;
  }
}

enum SocksEngineType {
  hevSocks5Tunnel,
  tun2socks;

  String get label => this == hevSocks5Tunnel ? 'hev-socks5-tunnel' : 'badvpn tun2socks';

  static SocksEngineType fromName(String? value) =>
      value == 'tun2socks' ? SocksEngineType.tun2socks : SocksEngineType.hevSocks5Tunnel;
}
