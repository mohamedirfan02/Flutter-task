import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/app_logger.dart';
import '../data/watchlist_store.dart';
import '../domain/market.dart';

enum MarketFilter { all, gainers, losers }

enum MarketSort { volume, price, change, rank }

enum FeedStatus { connecting, live, reconnecting, paused, unavailable }

class MarketState extends ChangeNotifier {
  MarketState(this.repository, this.store);
  final MarketRepository repository;
  final WatchlistStore store;

  Map<String, Coin> _coins = {};
  Map<String, Fundamentals> _fundamentals = {};
  Set<String> _saved = {};
  StreamSubscription<Ticker>? _subscription;
  Timer? _reconnect, _render;
  Set<String> _pairs = {};
  int _generation = 0, _attempt = 0;
  bool _disposed = false, _fetching = false, _paused = false;
  bool loading = true, saving = true;
  String? error;
  FeedStatus feed = FeedStatus.connecting;
  DateTime? updatedAt;
  String query = '';
  MarketFilter filter = MarketFilter.all;
  MarketSort sort = MarketSort.volume;

  List<Coin> get coins => _coins.values.toList(growable: false);
  Coin? byId(String id) => _coins[id];
  List<Coin> get watchlist =>
      coins.where((coin) => _saved.contains(coin.id)).toList();
  bool isSaved(String id) => _saved.contains(id);

  List<Coin> get visible {
    final term = query.trim().toLowerCase();
    final result = _coins.values.where((coin) {
      final match =
          coin.name.toLowerCase().contains(term) ||
          coin.symbol.toLowerCase().contains(term) ||
          coin.pair.toLowerCase().contains(term);
      return match &&
          switch (filter) {
            MarketFilter.all => true,
            MarketFilter.gainers => (coin.change ?? 0) > 0,
            MarketFilter.losers => (coin.change ?? 0) < 0,
          };
    }).toList();
    result.sort((a, b) {
      final order = switch (sort) {
        MarketSort.rank => (a.rank ?? 100000).compareTo(b.rank ?? 100000),
        MarketSort.price => _descending(a.price, b.price),
        MarketSort.change => _descending(a.change, b.change),
        MarketSort.volume => _descending(a.volume, b.volume),
      };
      return order == 0 ? a.name.compareTo(b.name) : order;
    });
    return result;
  }

  int _descending(double? a, double? b) =>
      (b ?? double.negativeInfinity).compareTo(a ?? double.negativeInfinity);

  Future<void> initialize() async {
    await Future.wait([reload(), _loadWatchlist()]);
  }

  Future<void> _loadWatchlist() async {
    try {
      _saved = await store.read();
    } catch (_) {
      AppLogger.warning('Watchlist could not be read');
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<void> reload() async {
    if (_fetching || _disposed) return;
    _fetching = true;
    loading = true;
    error = null;
    _publish();
    try {
      final result = await repository.fetchCoins();
      if (_disposed) return;
      final next = <String, Coin>{};
      for (final coin in result) {
        final current = _coins[coin.id];
        final ticker =
            current != null && current.ticker.time.isAfter(coin.ticker.time)
            ? current.ticker
            : coin.ticker;
        next[coin.id] = Coin(coin.instrument, ticker, _fundamentals[coin.id]);
      }
      _coins = next;
      if (next.isEmpty && !_paused) feed = FeedStatus.unavailable;
      for (final coin in _coins.values) {
        if (updatedAt == null || coin.ticker.time.isAfter(updatedAt!)) {
          updatedAt = coin.ticker.time;
        }
      }
      final pairs = next.values.map((coin) => coin.pair).toSet();
      if (!setEquals(pairs, _pairs) ||
          (_subscription == null && _reconnect == null)) {
        _pairs = pairs;
        if (!_paused) _connect();
      }
      unawaited(_loadFundamentals());
    } on MarketRequestException catch (failure) {
      error = failure.message;
      if (_coins.isEmpty && !_paused) feed = FeedStatus.unavailable;
    } catch (_) {
      error = 'Market data could not be loaded. Please retry.';
      if (_coins.isEmpty && !_paused) feed = FeedStatus.unavailable;
    } finally {
      loading = false;
      _fetching = false;
      _publish();
    }
  }

  Future<void> _loadFundamentals() async {
    try {
      final result = await repository.fetchFundamentals();
      if (_disposed) return;
      _fundamentals = result;
      _coins.updateAll(
        (id, coin) => Coin(coin.instrument, coin.ticker, result[id]),
      );
      _publish();
    } catch (_) {
      AppLogger.warning('Coin fundamentals unavailable');
    }
  }

  void setPaused(bool paused) {
    if (_paused == paused || _disposed) return;
    _paused = paused;
    if (paused) {
      _stopConnection();
      feed = FeedStatus.paused;
    } else {
      _connect();
      if (_coins.isEmpty) unawaited(reload());
    }
    _publish();
  }

  void _stopConnection() {
    _generation++;
    _reconnect?.cancel();
    _reconnect = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  void _connect() {
    _stopConnection();
    if (_disposed || _paused || _pairs.isEmpty) return;
    final generation = _generation;
    feed = _attempt == 0 ? FeedStatus.connecting : FeedStatus.reconnecting;
    _subscription = repository
        .watch(_pairs)
        .listen(
          (ticker) {
            if (_disposed || generation != _generation) return;
            final id = byPair[ticker.pair];
            final coin = _coins[id];
            if (coin == null || ticker.time.isBefore(coin.ticker.time)) return;
            _coins[coin.id] = Coin(coin.instrument, ticker, coin.fundamentals);
            if (updatedAt == null || ticker.time.isAfter(updatedAt!))
              updatedAt = ticker.time;
            feed = FeedStatus.live;
            _attempt = 0;
            _render ??= Timer(const Duration(milliseconds: 300), () {
              _render = null;
              _publish();
            });
          },
          onError: (Object _) => _scheduleReconnect(generation),
          onDone: () => _scheduleReconnect(generation),
        );
  }

  static final byPair = {for (final item in instruments) item.pair: item.id};

  void _scheduleReconnect(int generation) {
    if (_disposed || _paused || generation != _generation || _reconnect != null)
      return;
    feed = FeedStatus.reconnecting;
    final delay = [2, 4, 8, 16, 30][_attempt.clamp(0, 4)];
    _attempt++;
    _reconnect = Timer(Duration(seconds: delay), () {
      _reconnect = null;
      _connect();
      _publish();
    });
    _publish();
  }

  Future<bool> toggle(String id) async {
    if (saving) return false;
    final next = {..._saved};
    if (!next.remove(id)) next.add(id);
    saving = true;
    _publish();
    try {
      await store.write(next);
      _saved = next;
      return true;
    } catch (_) {
      return false;
    } finally {
      saving = false;
      _publish();
    }
  }

  void search(String value) {
    query = value;
    _publish();
  }

  void setFilter(MarketFilter value) {
    filter = value;
    _publish();
  }

  void setSort(MarketSort value) {
    sort = value;
    _publish();
  }

  void _publish() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopConnection();
    _render?.cancel();
    super.dispose();
  }
}

class HistoryState extends ChangeNotifier {
  HistoryState(this.repository, this.coin);
  final MarketRepository repository;
  final Coin coin;
  ChartRange range = ChartRange.week;
  List<PricePoint> points = [];
  bool loading = true, _disposed = false;
  String? error;
  int _request = 0;

  Future<void> load(ChartRange selected) async {
    final request = ++_request;
    range = selected;
    loading = true;
    points = [];
    error = null;
    notifyListeners();
    try {
      final result = await repository.fetchHistory(coin, selected);
      if (_disposed || request != _request) return;
      points = result;
    } catch (failure) {
      if (_disposed || request != _request) return;
      error = failure is MarketRequestException
          ? failure.message
          : 'Price history could not be loaded.';
    }
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
