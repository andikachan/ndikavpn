import 'vpn_protocol.dart';

class ConfigProtection {
  final ConfigAccessMode accessMode;
  final bool requirePassword;
  final DateTime? expiresAt;
  final List<String> allowedHwids;
  final bool loginHwid;
  final List<String> allowedProviderCodes; // MCC+MNC e.g. "51010"
  final bool blockRoot;
  final bool mobileDataOnly;
  final List<String> blockedPackages;
  final String noteHtml;
  final String updateUrl;
  final String updateMode; // none | killswitch | push

  const ConfigProtection({
    this.accessMode = ConfigAccessMode.unlocked,
    this.requirePassword = false,
    this.expiresAt,
    this.allowedHwids = const <String>[],
    this.loginHwid = false,
    this.allowedProviderCodes = const <String>[],
    this.blockRoot = false,
    this.mobileDataOnly = false,
    this.blockedPackages = const <String>[],
    this.noteHtml = '',
    this.updateUrl = '',
    this.updateMode = 'none',
  });

  bool get isLocked => accessMode != ConfigAccessMode.unlocked;

  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  bool get hasAnyRule =>
      isLocked ||
      requirePassword ||
      expiresAt != null ||
      allowedHwids.isNotEmpty ||
      loginHwid ||
      allowedProviderCodes.isNotEmpty ||
      blockRoot ||
      mobileDataOnly ||
      blockedPackages.isNotEmpty ||
      updateUrl.isNotEmpty;

  ConfigProtection copyWith({
    ConfigAccessMode? accessMode,
    bool? requirePassword,
    DateTime? expiresAt,
    bool clearExpiry = false,
    List<String>? allowedHwids,
    bool? loginHwid,
    List<String>? allowedProviderCodes,
    bool? blockRoot,
    bool? mobileDataOnly,
    List<String>? blockedPackages,
    String? noteHtml,
    String? updateUrl,
    String? updateMode,
  }) {
    return ConfigProtection(
      accessMode: accessMode ?? this.accessMode,
      requirePassword: requirePassword ?? this.requirePassword,
      expiresAt: clearExpiry ? null : (expiresAt ?? this.expiresAt),
      allowedHwids: allowedHwids ?? this.allowedHwids,
      loginHwid: loginHwid ?? this.loginHwid,
      allowedProviderCodes: allowedProviderCodes ?? this.allowedProviderCodes,
      blockRoot: blockRoot ?? this.blockRoot,
      mobileDataOnly: mobileDataOnly ?? this.mobileDataOnly,
      blockedPackages: blockedPackages ?? this.blockedPackages,
      noteHtml: noteHtml ?? this.noteHtml,
      updateUrl: updateUrl ?? this.updateUrl,
      updateMode: updateMode ?? this.updateMode,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'accessMode': accessMode.name,
        'requirePassword': requirePassword,
        'expiresAt': expiresAt?.toIso8601String(),
        'allowedHwids': allowedHwids,
        'loginHwid': loginHwid,
        'allowedProviderCodes': allowedProviderCodes,
        'blockRoot': blockRoot,
        'mobileDataOnly': mobileDataOnly,
        'blockedPackages': blockedPackages,
        'noteHtml': noteHtml,
        'updateUrl': updateUrl,
        'updateMode': updateMode,
      };

  factory ConfigProtection.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ConfigProtection();
    return ConfigProtection(
      accessMode: ConfigAccessMode.fromName(json['accessMode'] as String?),
      requirePassword: json['requirePassword'] as bool? ?? false,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
      allowedHwids: List<String>.from(json['allowedHwids'] as List? ?? const <String>[]),
      loginHwid: json['loginHwid'] as bool? ?? false,
      allowedProviderCodes: List<String>.from(
          json['allowedProviderCodes'] as List? ?? const <String>[]),
      blockRoot: json['blockRoot'] as bool? ?? false,
      mobileDataOnly: json['mobileDataOnly'] as bool? ?? false,
      blockedPackages: List<String>.from(
          json['blockedPackages'] as List? ?? const <String>[]),
      noteHtml: json['noteHtml'] as String? ?? '',
      updateUrl: json['updateUrl'] as String? ?? '',
      updateMode: json['updateMode'] as String? ?? 'none',
    );
  }
}
