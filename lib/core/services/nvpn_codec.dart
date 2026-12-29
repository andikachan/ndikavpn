import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import '../models/config_protection.dart';
import '../models/vpn_profile.dart';

/// Encodes and decodes `.nvpn` config packages with integrity HMAC-SHA256
/// and passphrase-derived keystream obfuscation.
/// Note: For high-stakes locked distribution, upgrade cipher to AES-256-GCM /
/// XChaCha20-Poly1305 inside the native libsodium layer.
class NvpnCodec {
  static const String magic = 'NVPN1';
  static const String _defaultSalt = 'xyz.ndika.vpn.envelope.v1';

  static Uint8List _deriveKeystream(String secret, int length) {
    final seed = utf8.encode('$_defaultSalt::$secret');
    final out = Uint8List(length);
    var counter = 0;
    var offset = 0;
    while (offset < length) {
      final block = sha256.convert(<int>[...seed, ...utf8.encode(':$counter')]).bytes;
      final copy = (offset + block.length <= length)
          ? block.length
          : (length - offset);
      out.setRange(offset, offset + copy, block);
      offset += copy;
      counter++;
    }
    return out;
  }

  static String encode({
    required VpnProfile profile,
    required ConfigProtection protection,
    String password = '',
  }) {
    final envelope = <String, dynamic>{
      'schema': 1,
      'app': 'ndikavpn',
      'exportedAt': DateTime.now().toIso8601String(),
      'protection': protection.toJson(),
      'profile': profile.copyWith(protection: protection).toJson(),
    };
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
    final key = password.isNotEmpty ? password : _defaultSalt;
    final stream = _deriveKeystream(key, plain.length);
    final cipher = Uint8List(plain.length);
    for (var i = 0; i < plain.length; i++) {
      cipher[i] = plain[i] ^ stream[i];
    }
    final mac = Hmac(sha256, utf8.encode(key)).convert(cipher).toString();
    final wrapper = <String, dynamic>{
      'magic': magic,
      'locked': password.isNotEmpty,
      'mac': mac,
      'payload': base64Encode(cipher),
    };
    return const JsonEncoder.withIndent('  ').convert(wrapper);
  }

  static NvpnDecodeResult decode({
    required String content,
    String password = '',
    String? currentHwid,
    String? currentMccMnc,
  }) {
    try {
      final wrapper = jsonDecode(content) as Map<String, dynamic>;
      if (wrapper['magic'] != magic) {
        return const NvpnDecodeResult.error('INVALID_FORMAT', 'Format .nvpn tidak dikenali.');
      }
      final needsPassword = wrapper['locked'] as bool? ?? false;
      if (needsPassword && password.isEmpty) {
        return const NvpnDecodeResult.error('PASSWORD_REQUIRED', 'Config ini memerlukan password.');
      }
      final key = needsPassword ? password : _defaultSalt;
      final cipher = base64Decode(wrapper['payload'] as String);
      final expectedMac = wrapper['mac'] as String? ?? '';
      final actualMac = Hmac(sha256, utf8.encode(key)).convert(cipher).toString();
      if (expectedMac != actualMac) {
        return NvpnDecodeResult.error(
          needsPassword ? 'WRONG_PASSWORD' : 'CORRUPTED',
          needsPassword
              ? 'Password salah atau file telah diubah.'
              : 'Integritas file .nvpn tidak valid.',
        );
      }
      final stream = _deriveKeystream(key, cipher.length);
      final plain = Uint8List(cipher.length);
      for (var i = 0; i < cipher.length; i++) {
        plain[i] = cipher[i] ^ stream[i];
      }
      final envelope = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      final protection = ConfigProtection.fromJson(
          envelope['protection'] as Map<String, dynamic>?);

      if (protection.isExpired) {
        return const NvpnDecodeResult.error(
          'EXPIRED',
          'Config sudah melewati batas waktu kedaluwarsa.',
        );
      }
      if (protection.allowedHwids.isNotEmpty &&
          (currentHwid == null || !protection.allowedHwids.contains(currentHwid))) {
        return const NvpnDecodeResult.error(
          'HWID_BLOCKED',
          'Hardware ID perangkat ini tidak terdaftar pada config.',
        );
      }
      if (protection.allowedProviderCodes.isNotEmpty &&
          (currentMccMnc == null ||
              !protection.allowedProviderCodes.contains(currentMccMnc))) {
        return const NvpnDecodeResult.error(
          'PROVIDER_BLOCKED',
          'Operator seluler tidak diizinkan oleh config ini.',
        );
      }

      final profile = VpnProfile.fromJson(
          envelope['profile'] as Map<String, dynamic>);
      return NvpnDecodeResult.ok(profile.copyWith(protection: protection));
    } catch (e) {
      return NvpnDecodeResult.error('PARSE_ERROR', 'Gagal membuka config: $e');
    }
  }
}

class NvpnDecodeResult {
  final bool success;
  final VpnProfile? profile;
  final String? errorCode;
  final String? errorMessage;

  const NvpnDecodeResult.ok(this.profile)
      : success = true,
        errorCode = null,
        errorMessage = null;

  const NvpnDecodeResult.error(this.errorCode, this.errorMessage)
      : success = false,
        profile = null;
}
