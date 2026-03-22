import 'dart:convert';

import 'package:flutter/foundation.dart';

class AppLogger {
  static void info(
    String message, {
    String feature = 'general',
    String action = '',
    String? traceId,
    Map<String, dynamic> data = const {},
  }) {
    _log(
      level: 'INFO',
      message: message,
      feature: feature,
      action: action,
      traceId: traceId,
      data: data,
    );
  }

  static void warn(
    String message, {
    String feature = 'general',
    String action = '',
    String? traceId,
    Map<String, dynamic> data = const {},
  }) {
    _log(
      level: 'WARN',
      message: message,
      feature: feature,
      action: action,
      traceId: traceId,
      data: data,
    );
  }

  static void error(
    String message, {
    String feature = 'general',
    String action = '',
    String? traceId,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic> data = const {},
  }) {
    _log(
      level: 'ERROR',
      message: message,
      feature: feature,
      action: action,
      traceId: traceId,
      error: error,
      stackTrace: stackTrace,
      data: data,
    );
  }

  static void _log({
    required String level,
    required String message,
    required String feature,
    required String action,
    String? traceId,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic> data = const {},
  }) {
    final payload = <String, dynamic>{
      'ts': DateTime.now().toIso8601String(),
      'level': level,
      'feature': feature,
      'action': action,
      'traceId': traceId ?? '',
      'message': message,
      if (data.isNotEmpty) 'data': _normalizeData(data),
      if (error != null) 'error': error.toString(),
      if (stackTrace != null) 'stackTrace': stackTrace.toString(),
    };

    final content = '[AppLog] ${jsonEncode(payload)}';
    debugPrint(content);
  }

  static Map<String, dynamic> _normalizeData(Map<String, dynamic> source) {
    final normalized = <String, dynamic>{};
    source.forEach((key, value) {
      if (value == null || value is num || value is bool || value is String) {
        normalized[key] = value;
      } else if (value is Map || value is List) {
        normalized[key] = value.toString();
      } else {
        normalized[key] = '$value';
      }
    });
    return normalized;
  }
}
