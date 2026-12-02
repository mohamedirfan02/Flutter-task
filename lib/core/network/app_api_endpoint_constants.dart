import 'app_environment.dart';

abstract final class AppApiEndpointConstants {
  static String get baseUrl => AppEnvironment.baseUrl;
  static String get exchangeInfo => '$baseUrl/api/v3/exchangeInfo';
  static String get ticker24h => '$baseUrl/api/v3/ticker/24hr';
  static String get klines => '$baseUrl/api/v3/klines';
  static String get marketStream => '${AppEnvironment.marketStreamUrl}/stream';
  static String get fundamentals =>
      '${AppEnvironment.fundamentalsUrl}/api/tickers/';
}
