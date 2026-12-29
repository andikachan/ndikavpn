enum LogLevel {
  essential,
  normal,
  detailed,
  debug;

  String get label => name[0].toUpperCase() + name.substring(1);

  static LogLevel fromName(String? value) {
    for (final l in LogLevel.values) {
      if (l.name == value) return l;
    }
    return LogLevel.normal;
  }
}

class LogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final String tag;
  final String message;

  const LogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
  });

  String get timeText {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String toLine() => '[$timeText] [${tag.toUpperCase()}] $message';
}
