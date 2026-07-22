import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

const int _maxLogFileBytes = 2 * 1024 * 1024;
const int _backupCount = 2;

final RegExp _sensitiveKey = RegExp(
  r'api.?key|authorization|token|secret|password|request_body|response_body|messages|(^|_)content$|(^|_)jd($|_)|resume_text|prompt_text|result_text|image_path|file_path',
  caseSensitive: false,
);

String _redactText(String value) {
  var sanitized = value
      .replaceAll(
        RegExp(r'Bearer\s+[^\s,;]+', caseSensitive: false),
        'Bearer ***',
      )
      .replaceAll(RegExp(r'\bsk-[A-Za-z0-9_-]{8,}\b'), 'sk-***');
  if (sanitized.length > 2000) sanitized = '${sanitized.substring(0, 2000)}…';
  return sanitized;
}

/// 统一脱敏，保证调用方即使误传敏感字段也不会直接落盘。
Object? sanitizeDiagnosticValue(Object? value, {String? key}) {
  if (key != null && _sensitiveKey.hasMatch(key)) {
    final length = value?.toString().length ?? 0;
    return '<redacted:$length>';
  }
  if (value is String) return _redactText(value);
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): sanitizeDiagnosticValue(
          entry.value,
          key: entry.key.toString(),
        ),
    };
  }
  if (value is Iterable) {
    return value.map((item) => sanitizeDiagnosticValue(item)).toList();
  }
  if (value is num || value is bool || value == null) return value;
  return _redactText(value.toString());
}

/// 持久化诊断日志：JSON Lines、自动轮转，并同步输出到 Android Logcat。
class DiagnosticLogger {
  DiagnosticLogger._();
  static final DiagnosticLogger instance = DiagnosticLogger._();

  final String sessionId = DateTime.now().microsecondsSinceEpoch.toRadixString(
    36,
  );
  int _sequence = 0;
  File? _file;
  Future<void> _writeChain = Future.value();
  final List<String> _beforeInit = [];

  String nextId(String prefix) {
    _sequence += 1;
    return '$prefix-$sessionId-$_sequence';
  }

  String? get logPath => _file?.path;

  Future<void> initialize({required String appVersion}) async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory('${root.path}/diagnostics');
    await directory.create(recursive: true);
    _file = File('${directory.path}/app.log');
    for (final line in _beforeInit) {
      await _append(line);
    }
    _beforeInit.clear();
    info('app.session.start', {
      'app_version': appVersion,
      'session_id': sessionId,
      'os': Platform.operatingSystem,
      'os_version': Platform.operatingSystemVersion,
      'log_path': _file!.path,
      'max_file_bytes': _maxLogFileBytes,
      'backup_count': _backupCount,
    });
  }

  void debug(String event, [Map<String, Object?> fields = const {}]) =>
      _record('DEBUG', event, fields);

  void info(String event, [Map<String, Object?> fields = const {}]) =>
      _record('INFO', event, fields);

  void warning(String event, [Map<String, Object?> fields = const {}]) =>
      _record('WARN', event, fields);

  void error(
    String event, {
    Map<String, Object?> fields = const {},
    Object? error,
    StackTrace? stackTrace,
  }) => _record('ERROR', event, {
    ...fields,
    if (error != null) 'error': error.toString(),
    if (stackTrace != null) 'stack_trace': stackTrace.toString(),
  });

  void _record(String level, String event, Map<String, Object?> fields) {
    final payload = <String, Object?>{
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'level': level,
      'event': event,
      'session_id': sessionId,
      'fields': sanitizeDiagnosticValue(fields),
    };
    final line = jsonEncode(payload);
    developer.log(
      line,
      name: 'GreetingAssistant',
      level: level == 'ERROR' ? 1000 : (level == 'WARN' ? 900 : 800),
    );
    if (kDebugMode) debugPrint('GA_LOG $line');
    if (_file == null) {
      if (_beforeInit.length >= 100) _beforeInit.removeAt(0);
      _beforeInit.add(line);
      return;
    }
    _writeChain = _writeChain.then((_) => _append(line)).catchError((_) {});
  }

  Future<void> flush() => _writeChain;

  Future<void> _append(String line) async {
    final file = _file;
    if (file == null) return;
    if (await file.exists() && await file.length() >= _maxLogFileBytes) {
      await _rotate(file);
    }
    await file.writeAsString('$line\n', mode: FileMode.append, flush: true);
  }

  Future<void> _rotate(File file) async {
    final oldest = File('${file.path}.$_backupCount');
    if (await oldest.exists()) await oldest.delete();
    for (var index = _backupCount - 1; index >= 1; index--) {
      final source = File('${file.path}.$index');
      if (await source.exists()) {
        await source.rename('${file.path}.${index + 1}');
      }
    }
    if (await file.exists()) await file.rename('${file.path}.1');
  }
}
