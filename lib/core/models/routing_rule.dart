class RoutingRule {
  final String id;
  final String name;
  final bool enabled;
  final String outboundTag; // direct | proxy | block
  final List<String> domains;
  final List<String> ips;
  final String port;
  final String network; // tcp | udp | tcp,udp

  const RoutingRule({
    required this.id,
    required this.name,
    this.enabled = true,
    this.outboundTag = 'direct',
    this.domains = const <String>[],
    this.ips = const <String>[],
    this.port = '',
    this.network = '',
  });

  RoutingRule copyWith({
    String? name,
    bool? enabled,
    String? outboundTag,
    List<String>? domains,
    List<String>? ips,
    String? port,
    String? network,
  }) =>
      RoutingRule(
        id: id,
        name: name ?? this.name,
        enabled: enabled ?? this.enabled,
        outboundTag: outboundTag ?? this.outboundTag,
        domains: domains ?? this.domains,
        ips: ips ?? this.ips,
        port: port ?? this.port,
        network: network ?? this.network,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'enabled': enabled,
        'outboundTag': outboundTag,
        'domains': domains,
        'ips': ips,
        'port': port,
        'network': network,
      };

  factory RoutingRule.fromJson(Map<String, dynamic> json) => RoutingRule(
        id: json['id'] as String? ?? 'r_${DateTime.now().microsecondsSinceEpoch}',
        name: json['name'] as String? ?? 'Rule',
        enabled: json['enabled'] as bool? ?? true,
        outboundTag: json['outboundTag'] as String? ?? 'direct',
        domains: List<String>.from(json['domains'] as List? ?? const <String>[]),
        ips: List<String>.from(json['ips'] as List? ?? const <String>[]),
        port: json['port'] as String? ?? '',
        network: json['network'] as String? ?? '',
      );

  static RoutingRule presetBypassLan() => const RoutingRule(
        id: 'preset_lan',
        name: 'Bypass LAN & Private IP',
        outboundTag: 'direct',
        ips: <String>['geoip:private', '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16'],
      );

  static RoutingRule presetBlockBitTorrent() => const RoutingRule(
        id: 'preset_bt',
        name: 'Block BitTorrent',
        outboundTag: 'block',
        domains: <String>['geosite:category-bittorrent'],
      );

  static RoutingRule presetDirectIndonesia() => const RoutingRule(
        id: 'preset_id',
        name: 'Direct Indonesia',
        outboundTag: 'direct',
        domains: <String>['domain:.id', 'geosite:category-gov-id'],
        ips: <String>['geoip:id'],
      );
}
