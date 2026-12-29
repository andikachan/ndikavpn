import 'package:flutter_test/flutter_test.dart';
import 'package:ndikavpn/core/models/config_protection.dart';
import 'package:ndikavpn/core/models/vpn_profile.dart';
import 'package:ndikavpn/core/models/vpn_protocol.dart';
import 'package:ndikavpn/core/services/nvpn_codec.dart';

void main() {
  final sample = VpnProfile(
    id: 'p1',
    name: 'Test Node',
    protocol: VpnProtocol.vless,
    host: 'example.com',
    port: 443,
    uuid: '1234',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );

  test('round-trips unlocked .nvpn config', () {
    final encoded = NvpnCodec.encode(
      profile: sample,
      protection: const ConfigProtection(accessMode: ConfigAccessMode.unlocked),
    );
    final res = NvpnCodec.decode(content: encoded);
    expect(res.success, isTrue);
    expect(res.profile?.name, 'Test Node');
  });

  test('enforces password, HWID, and expiry rules', () {
    final encoded = NvpnCodec.encode(
      profile: sample,
      protection: ConfigProtection(
        accessMode: ConfigAccessMode.lockAll,
        requirePassword: true,
        allowedHwids: const <String>['AABBCC'],
        expiresAt: DateTime.now().add(const Duration(days: 2)),
      ),
      password: 'rahasia',
    );
    expect(NvpnCodec.decode(content: encoded).errorCode, 'PASSWORD_REQUIRED');
    expect(
      NvpnCodec.decode(content: encoded, password: 'salah').errorCode,
      'WRONG_PASSWORD',
    );
    expect(
      NvpnCodec.decode(
        content: encoded,
        password: 'rahasia',
        currentHwid: 'OTHER',
      ).errorCode,
      'HWID_BLOCKED',
    );
    final ok = NvpnCodec.decode(
      content: encoded,
      password: 'rahasia',
      currentHwid: 'AABBCC',
    );
    expect(ok.success, isTrue);
  });
}
