import 'package:flutter/cupertino.dart';

/// Bilingual (Indonesian default & English) string table for ndikavpn.
/// Keeps localization zero-codegen so builds work immediately without gen-l10n.
class AppStrings {
  final String languageCode; // 'id' | 'en'

  const AppStrings(this.languageCode);

  bool get isId => languageCode != 'en';

  static AppStrings of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    return AppStrings(locale?.languageCode ?? 'id');
  }

  String t(String id, String en) => isId ? id : en;

  // Navigation
  String get tabHome => t('Beranda', 'Home');
  String get tabProfiles => t('Profil', 'Profiles');
  String get tabTools => t('Alat', 'Tools');
  String get tabLogs => t('Log', 'Logs');
  String get tabSettings => t('Setelan', 'Settings');

  // Home
  String get statusIdle => t('Terputus', 'Disconnected');
  String get statusConnecting => t('Menghubungkan', 'Connecting');
  String get statusConnected => t('Terhubung', 'Connected');
  String get statusReconnecting => t('Menyambung ulang', 'Reconnecting');
  String get statusDisconnecting => t('Memutuskan', 'Disconnecting');
  String get statusFailed => t('Gagal', 'Failed');
  String get connect => t('Hubungkan', 'Connect');
  String get disconnect => t('Putuskan', 'Disconnect');
  String get cancel => t('Batal', 'Cancel');
  String get download => t('Unduh', 'Download');
  String get upload => t('Unggah', 'Upload');
  String get duration => t('Durasi', 'Duration');
  String get latency => t('Ping', 'Latency');
  String get peak => t('Puncak', 'Peak');
  String get publicIp => t('IP Publik', 'Public IP');
  String get openConfig => t('Buka Config', 'Open Config');
  String get saveConfig => t('Simpan Config', 'Save Config');
  String get cloudConfig => t('Cloud URL', 'Cloud URL');
  String get scanQr => t('Pindai QR', 'Scan QR');
  String get resetConfig => t('Reset', 'Reset');
  String get noActiveProfile => t('Belum ada profil aktif', 'No active profile');
  String get selectProfileHint => t(
        'Pilih atau impor profil VLESS, VMess, Trojan, SSH, OpenVPN, Psiphon, atau UDP Custom.',
        'Select or import a VLESS, VMess, Trojan, SSH, OpenVPN, Psiphon, or UDP Custom profile.',
      );
  String get engineNoticeTitle =>
      t('Native Engine Belum Terpasang', 'Native Engine Not Attached');
  String get engineNoticeBody => t(
        'UI, parser, config .nvpn, dan diagnostik siap digunakan. Untuk tunnel VPN sungguhan, hubungkan binary native (Xray-core / OpenVPN3 / Psiphon / tun2socks) sesuai README.',
        'UI, parsers, .nvpn configs, and diagnostics are ready. Attach native binaries (Xray-core / OpenVPN3 / Psiphon / tun2socks) per README for live tunneling.',
      );
}
