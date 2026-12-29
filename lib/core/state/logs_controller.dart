import 'package:flutter/foundation.dart';
import '../models/log_entry.dart';

class LogsController extends ChangeNotifier {
  static const int _maxEntries = 500;
  final List<LogEntry> _entries = <LogEntry>[];
  LogLevel _filterLevel = LogLevel.normal;
  String _query = '';

  List<LogEntry> get allEntries => List<LogEntry>.unmodifiable(_entries);
  LogLevel get filterLevel => _filterLevel;
  String get query => _query;

  List<LogEntry> get filteredEntries {
    final q = _query.trim().toLowerCase();
    return _entries.where((e) {
      if (e.level.index > _filterLevel.index) return false;
      if (q.isEmpty) return true;
      return e.message.toLowerCase().contains(q) ||
          e.tag.toLowerCase().contains(q);
    }).toList();
  }

  void add(LogEntry entry) {
    _entries.add(entry);
    if (_entries.length > _maxEntries) {
      _entries.removeRange(0, _entries.length - _maxEntries);
    }
    notifyListeners();
  }

  void info(String tag, String message, {LogLevel level = LogLevel.normal}) {
    add(LogEntry(
      timestamp: DateTime.now(),
      level: level,
      tag: tag,
      message: message,
    ));
  }

  void setFilter(LogLevel level) {
    _filterLevel = level;
    notifyListeners();
  }

  void setQuery(String q) {
    _query = q;
    notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  String exportText() => filteredEntries.map((e) => e.toLine()).join('\n');
}
