import 'dart:convert';
import 'package:flutter/services.dart';

class CarrierOperator {
  final String mcc;
  final String mnc;
  final String brand;
  final String country;
  final String iso;

  const CarrierOperator({
    required this.mcc,
    required this.mnc,
    required this.brand,
    required this.country,
    required this.iso,
  });

  String get code => '$mcc$mnc';

  factory CarrierOperator.fromJson(Map<String, dynamic> json) => CarrierOperator(
        mcc: json['mcc'] as String? ?? '',
        mnc: json['mnc'] as String? ?? '',
        brand: json['brand'] as String? ?? '',
        country: json['country'] as String? ?? '',
        iso: json['iso'] as String? ?? '',
      );
}

class McodeService {
  static List<CarrierOperator>? _cache;

  static Future<List<CarrierOperator>> loadOperators() async {
    if (_cache != null) return _cache!;
    try {
      final raw = await rootBundle.loadString('assets/data/mcodes.json');
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final list = (map['operators'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map((e) => CarrierOperator.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      _cache = list;
      return list;
    } catch (_) {
      return const <CarrierOperator>[];
    }
  }
}
