import 'dart:convert';

class JsonValidationResult {
  final bool isValid;
  final String message;
  final int? line;
  final int? column;
  final String? formatted;

  const JsonValidationResult({
    required this.isValid,
    required this.message,
    this.line,
    this.column,
    this.formatted,
  });
}

class JsonValidator {
  static JsonValidationResult validate(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const JsonValidationResult(
        isValid: false,
        message: 'JSON kosong.',
      );
    }
    try {
      final decoded = jsonDecode(trimmed);
      final pretty = const JsonEncoder.withIndent('  ').convert(decoded);
      return JsonValidationResult(
        isValid: true,
        message: 'JSON valid.',
        formatted: pretty,
      );
    } on FormatException catch (e) {
      int? line;
      int? col;
      if (e.offset != null && e.offset! >= 0 && e.offset! <= input.length) {
        final before = input.substring(0, e.offset!);
        final lines = before.split('\n');
        line = lines.length;
        col = lines.last.length + 1;
      }
      var hint = e.message;
      if (trimmed.contains(',}') || trimmed.contains(',]')) {
        hint += ' (terdeteksi trailing comma)';
      } else if ('{'.allMatches(trimmed).length > '}'.allMatches(trimmed).length) {
        hint += ' (kemungkinan kurung kurawal } kurang)';
      }
      return JsonValidationResult(
        isValid: false,
        message: hint,
        line: line,
        column: col,
      );
    }
  }
}
