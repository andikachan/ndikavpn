import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ndikavpn/core/models/vpn_protocol.dart';
import 'package:ndikavpn/core/services/uri_parser.dart';

void main() {
  test('parses VLESS URI with REALITY params', () {
    const uri =
        'vless://11111111-1111-1111-1111-111111111111@example.com:443?type=tcp&security=reality&sni=cdn.example.com&pbk=PUBKEY&sid=abcd&fp=chrome#SG-Reality';
    final p = UriParser.parse(uri);
    expect(p, isNotNull);
    expect(p!.protocol, VpnProtocol.vless);
    expect(p.host, 'example.com');
    expect(p.port, 443);
    expect(p.security, 'reality');
    expect(p.realityPublicKey, 'PUBKEY');
    expect(p.realityShortId, 'abcd');
    expect(p.name, 'SG-Reality');
  });

  test('parses VMess Base64 URI', () {
    final json = jsonEncode(<String, dynamic>{
      'v': '2',
      'ps': 'ID-WS',
      'add': 'vmess.example.com',
      'port': '443',
      'id': '22222222-2222-2222-2222-222222222222',
      'net': 'ws',
      'tls': 'tls',
      'sni': 'vmess.example.com',
      'path': '/ws',
    });
    final uri = 'vmess://${base64Encode(utf8.encode(json))}';
    final p = UriParser.parse(uri);
    expect(p, isNotNull);
    expect(p!.protocol, VpnProtocol.vmess);
    expect(p.name, 'ID-WS');
    expect(p.network, 'ws');
    expect(p.security, 'tls');
  });

  test('parses Trojan, SS, Hysteria2, and WireGuard URIs', () {
    expect(
      UriParser.parse('trojan://pass@tr.example.com:443?sni=tr.example.com#TR')?.protocol,
      VpnProtocol.trojan,
    );
    final ssCreds = base64Encode(utf8.encode('aes-256-gcm:secret'));
    expect(
      UriParser.parse('ss://$ssCreds@ss.example.com:8388#SS')?.protocol,
      VpnProtocol.shadowsocks,
    );
    expect(
      UriParser.parse('hysteria2://pw@hy.example.com:443?sni=hy.example.com#HY2')?.protocol,
      VpnProtocol.hysteria2,
    );
    expect(
      UriParser.parse('wg://priv@wg.example.com:51820?publickey=pub#WG')?.protocol,
      VpnProtocol.wireguard,
    );
  });
}
