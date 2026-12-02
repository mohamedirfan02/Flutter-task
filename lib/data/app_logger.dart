import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

class AppLogger {
  AppLogger._();
  static final _logger = Logger(
    level: kDebugMode ? Level.debug : Level.off,
    printer: SimplePrinter(printTime: true),
  );

  static void debug(String event) => _logger.d(event);
  static void warning(String event) => _logger.w(event);
}
