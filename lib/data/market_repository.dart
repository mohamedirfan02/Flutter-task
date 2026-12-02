import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/network/app_api_endpoint_constants.dart';
import '../domain/market.dart';
import 'app_logger.dart';

class BinanceMarketRepository implements MarketRepository {
  BinanceMarketRepository({Dio? dio, WebSocketChannel Function(Uri)? connect})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 9),
              receiveTimeout: const Duration(seconds: 14),
              followRedirects: false,
            ),
          ),
      _connect = connect ?? WebSocketChannel.connect;

  final Dio _dio;
  final WebSocketChannel Function(Uri) _connect;
  static final _byPair = {for (final item in instruments) item.pair: item};
  Map<String, Fundamentals>? _fundamentalsCache;
  DateTime? _fundamentalsAt;

  Future<Object?> _get(String endpoint, [Map<String, String>? query]) async {
    final uri = Uri.parse(endpoint).replace(queryParameters: query);
    final route = '${uri.host}${uri.path}';
    try {
      final response = await _dio.getUri<Object?>(uri);
      AppLogger.debug('GET $route → ${response.statusCode}');
      return response.data;
    } on DioException catch (failure) {
      final status = failure.response?.statusCode;
      AppLogger.warning('GET $route failed (${status ?? failure.type.name})');
      throw MarketRequestException(switch (status) {
        418 || 429 => 'Request limit reached. Wait a moment and retry.',
        403 || 451 => 'This market feed is unavailable from this network.',
        _ =>
          'Market data could not be reached. Check your connection and retry.',
      });
    }
  }

  @override
  Future<List<Coin>> fetchCoins() async {
    final exchange = await _get(AppApiEndpointConstants.exchangeInfo, {
      'symbols': jsonEncode(_byPair.keys.toList()),
    });
    final exchangeRows = (exchange as Map)['symbols'] as List;
    final active = <String>{
      for (final row in exchangeRows.whereType<Map>())
        if (row['status'] == 'TRADING' &&
            row['isSpotTradingAllowed'] == true &&
            _byPair.containsKey(row['symbol']))
          row['symbol'] as String,
    };
    if (active.isEmpty) return [];
    final rows = await _get(AppApiEndpointConstants.ticker24h, {
      'symbols': jsonEncode(active.toList()),
    }) as List;
    final result = <Coin>[];
    for (final row in rows.whereType<Map>()) {
      final ticker = parseTicker(row);
      if (ticker != null && active.contains(ticker.pair)) {
        result.add(Coin(_byPair[ticker.pair]!, ticker));
      }
    }
    return result;
  }

  @override
  Future<Map<String, Fundamentals>> fetchFundamentals() async {
    final cache = _fundamentalsCache;
    final cachedAt = _fundamentalsAt;
    if (cache != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < const Duration(minutes: 5)) {
      return cache;
    }
    final payload = await _get(AppApiEndpointConstants.fundamentals, {
      'start': '0',
      'limit': '100',
    });
    final rows = (payload as Map)['data'] as List;
    final byKey = {
      for (final item in instruments) (item.symbol, item.coinLoreSlug): item.id,
    };
    final result = <String, Fundamentals>{};
    for (final row in rows.whereType<Map>()) {
      final id = byKey[(row['symbol'], row['nameid'])];
      if (id == null) continue;
      result[id] = Fundamentals(
        rank: number(row['rank'])?.toInt(),
        cap: positive(row['market_cap_usd']),
        supply: positive(row['csupply']),
      );
    }
    _fundamentalsCache = Map.unmodifiable(result);
    _fundamentalsAt = DateTime.now();
    return _fundamentalsCache!;
  }

  @override
  Future<List<PricePoint>> fetchHistory(Coin coin, ChartRange range) async {
    if (!_byPair.containsKey(coin.pair)) return [];
    final rows = await _get(AppApiEndpointConstants.klines, {
      'symbol': coin.pair,
      'interval': range.interval,
      'limit': '${range.points}',
    }) as List;
    final points = <PricePoint>[];
    for (final row in rows.whereType<List>()) {
      if (row.length < 7) continue;
      final close = positive(row[4]);
      final time = timestamp(row[0]);
      if (close != null && time != null) points.add(PricePoint(time, close));
    }
    return points..sort((a, b) => a.time.compareTo(b.time));
  }

  @override
  Stream<Ticker> watch(Set<String> pairs) {
    final selected = pairs.where(_byPair.containsKey).toSet();
    if (selected.isEmpty) return const Stream.empty();
    final streams = selected
        .map((pair) => '${pair.toLowerCase()}@ticker')
        .join('/');
    final uri = Uri.parse(AppApiEndpointConstants.marketStream)
        .replace(queryParameters: {'streams': streams});
    return _readSocket(uri, selected);
  }

  Stream<Ticker> _readSocket(Uri uri, Set<String> pairs) {
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? sub;
    late StreamController<Ticker> controller;
    void close() {
      unawaited(sub?.cancel());
      unawaited(channel?.sink.close());
      if (!controller.isClosed) unawaited(controller.close());
    }

    controller = StreamController<Ticker>(
      onListen: () {
        try {
          channel = _connect(uri);
          // The channel exposes both readiness and a stream error on failure.
          unawaited(channel!.ready.then<void>((_) {}, onError: (Object _) {}));
          sub = channel!.stream
              .timeout(const Duration(seconds: 18))
              .listen(
                (message) {
                  if (message is! String || message.length > 65536) return;
                  try {
                    final envelope = jsonDecode(message);
                    final data = envelope is Map ? envelope['data'] : null;
                    if (data is! Map || data['e'] != '24hrTicker') return;
                    final ticker = parseTicker(data, streaming: true);
                    if (ticker != null && pairs.contains(ticker.pair)) {
                      controller.add(ticker);
                    }
                  } on FormatException {
                    AppLogger.warning('Ignored invalid ticker JSON');
                  }
                },
                onError: (Object error) {
                  AppLogger.warning('Binance ticker stream interrupted');
                  if (!controller.isClosed) controller.addError(error);
                  close();
                },
                onDone: close,
                cancelOnError: true,
              );
        } catch (error) {
          if (!controller.isClosed) controller.addError(error);
          close();
        }
      },
      onCancel: () async {
        await sub?.cancel();
        await channel?.sink.close();
      },
    );
    return controller.stream;
  }
}

Ticker? parseTicker(Map row, {bool streaming = false}) {
  final pair = row[streaming ? 's' : 'symbol'];
  final price = positive(row[streaming ? 'c' : 'lastPrice']);
  final time = timestamp(row[streaming ? 'C' : 'closeTime']);
  if (pair is! String || price == null || time == null) return null;
  return Ticker(
    pair: pair,
    price: price,
    time: time,
    change: number(row[streaming ? 'P' : 'priceChangePercent']),
    volume: positive(row[streaming ? 'q' : 'quoteVolume'], allowZero: true),
    high: positive(row[streaming ? 'h' : 'highPrice']),
    low: positive(row[streaming ? 'l' : 'lowPrice']),
  );
}

double? number(Object? raw) {
  final value = raw is num
      ? raw.toDouble()
      : raw is String
      ? double.tryParse(raw)
      : null;
  return value != null && value.isFinite ? value : null;
}

double? positive(Object? raw, {bool allowZero = false}) {
  final value = number(raw);
  return value != null && (value > 0 || (allowZero && value == 0))
      ? value
      : null;
}

DateTime? timestamp(Object? raw) {
  final value = raw is int ? raw : null;
  if (value == null || value < 0 || value > 4102444800000) return null;
  return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
}
