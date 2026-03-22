import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';

/// Author:       VinceChen
/// Date:         1/7/21 1:50 PM
/// Description:

class MyLogUtil {
  static logError(
    String message, {
    DateTime? time,
    int? sequenceNumber,
    int level = 0,
    String name = '',
    Zone? zone,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (kDebugMode) {
      log(
        message,
        time: time,
        sequenceNumber: sequenceNumber,
        level: level,
        name: name,
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
