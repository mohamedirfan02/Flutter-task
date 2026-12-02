import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:market_lens/data/market_repository.dart';
import 'package:market_lens/data/watchlist_store.dart';
import 'package:market_lens/domain/market.dart';
import 'package:market_lens/main.dart';
import 'package:market_lens/presentation/market_state.dart';
import 'package:market_lens/widgets/price_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _when = DateTime.utc(2026, 11, 30, 12);

Ticker _ticker(
  Instrument item,
  double price,
  double change, [
  DateTime? time,
]) => Ticker(
  pair: item.pair,
  time: time ?? _when,
  price: price,
  change: change,
  volume: 80000,
  high: price + 2,
  low: price - 2,
);

class FixtureRepository implements MarketRepository {
  final ticks = StreamController<Ticker>.broadcast(sync: true);
  bool fail = false;
  ChartRange? selected;

  @override
  Future<List<Coin>> fetchCoins() async {
    if (fail) throw const MarketRequestException('Feed unavailable.');
    return [
      Coin(instruments[0], _ticker(instruments[0], 60000, 1.23)),
      Coin(instruments[1], _ticker(instruments[1], 1800, -1.45)),
    ];
  }

  @override
  Future<Map<String, Fundamentals>> fetchFundamentals() async => {
    'bitcoin': const Fundamentals(rank: 1, cap: 1000000, supply: 5000),
  };

  @override
  Future<List<PricePoint>> fetchHistory(Coin coin, ChartRange range) async {
    selected = range;
    return List.generate(
      8,
      (i) => PricePoint(_when.add(Duration(hours: i)), coin.price - 3 + i),
    );
  }

  @override
  Stream<Ticker> watch(Set<String> pairs) => ticks.stream;
}

Future<LocalMarketStore> storage([String? theme]) async {
  final store = LocalMarketStore(null);
  await store.write({});
  if (theme != null) await store.saveTheme(theme);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch offers light and dark and saves selection', (
    tester,
  ) async {
    final store = await storage();
    final repo = FixtureRepository();
    await tester.pumpWidget(
      MarketLens(
        repository: repo,
        storage: Future.value(store),
        splashDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Choose your appearance'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(store.theme, 'dark');
    expect(find.text('Binance Spot · USDT'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Binance Spot · USDT'))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.byTooltip('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light mode'));
    await tester.pumpAndSettle();
    expect(store.theme, 'light');
    expect(find.text('Choose your appearance'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await repo.ticks.close();
  });

  testWidgets('market search, details, chart and saved watchlist work', (
    tester,
  ) async {
    final repo = FixtureRepository();
    final store = await storage('light');
    await tester.pumpWidget(
      MarketLens(
        repository: repo,
        storage: Future.value(store),
        splashDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Choose your appearance'), findsNothing);
    await tester.enterText(find.byType(TextField), 'ETH');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Ethereum'),
      110,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Ethereum'));
    await tester.pumpAndSettle();
    expect(find.byType(PriceChart), findsOneWidget);
    await tester.ensureVisible(find.text('90D'));
    await tester.tap(find.text('90D'));
    await tester.pumpAndSettle();
    expect(repo.selected, ChartRange.quarter);
    await tester.tap(find.byTooltip('Add to watchlist'));
    await tester.pumpAndSettle();
    expect(await store.read(), {'ethereum'});
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    expect(find.text('Ethereum'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await repo.ticks.close();
  });

  testWidgets('error and retry work at a mobile viewport', (tester) async {
    final repo = FixtureRepository()..fail = true;
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MarketLens(
        repository: repo,
        storage: storage('light'),
        splashDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Feed unavailable.'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Tracked market cap'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await repo.ticks.close();
  });

  test('live updates reject older ticks and survive REST refresh', () async {
    final repo = FixtureRepository();
    final state = MarketState(repo, await storage());
    await state.initialize();
    repo.ticks.add(
      _ticker(
        instruments[0],
        59999,
        1.1,
        _when.subtract(const Duration(seconds: 1)),
      ),
    );
    expect(state.byId('bitcoin')?.price, 60000);
    repo.ticks.add(
      _ticker(
        instruments[0],
        60010,
        1.4,
        _when.add(const Duration(seconds: 1)),
      ),
    );
    expect(state.byId('bitcoin')?.price, 60010);
    expect(state.feed, FeedStatus.live);
    await state.reload();
    expect(state.byId('bitcoin')?.price, 60010);
    state.setFilter(MarketFilter.losers);
    expect(state.visible.single.id, 'ethereum');
    state.dispose();
    await repo.ticks.close();
  });

  test(
    'Dio uses public REST hosts and parses exchange, fundamentals and candles',
    () async {
      final requests = <Uri>[];
      final dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options.uri);
            expect(options.headers.containsKey('Authorization'), isFalse);
            final Object payload = switch (options.uri.path) {
              '/api/v3/exchangeInfo' => {
                'symbols': [
                  {
                    'symbol': 'BTCUSDT',
                    'status': 'TRADING',
                    'isSpotTradingAllowed': true,
                  },
                ],
              },
              '/api/v3/ticker/24hr' => [
                {
                  'symbol': 'BTCUSDT',
                  'lastPrice': '60010.23',
                  'priceChangePercent': '1.2',
                  'quoteVolume': '42000.50',
                  'closeTime': _when.millisecondsSinceEpoch,
                },
              ],
              '/api/v3/klines' => [
                [0, '1', '2', '1', '2', '4', _when.millisecondsSinceEpoch],
              ],
              _ => {
                'data': [
                  {'symbol': 'BTC', 'nameid': 'other', 'csupply': '22'},
                  {
                    'symbol': 'BTC',
                    'nameid': 'bitcoin',
                    'csupply': '19000000',
                    'market_cap_usd': '1300000000000',
                    'rank': 1,
                  },
                ],
              },
            };
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: payload),
            );
          },
        ),
      );
      final repo = BinanceMarketRepository(dio: dio);
      final coin = (await repo.fetchCoins()).single;
      expect(coin.price, 60010.23);
      expect(coin.volume, 42000.50);
      final data = await repo.fetchFundamentals();
      expect(data['bitcoin']?.supply, 19000000);
      expect((await repo.fetchHistory(coin, ChartRange.day)).single.price, 2);
      expect(requests.map((r) => r.host).toSet(), {
        'data-api.binance.vision',
        'api.coinlore.net',
      });
      expect(requests.every((r) => r.scheme == 'https'), isTrue);
      expect(requests.last.queryParameters['interval'], '1h');
    },
  );

  test('stream fields parse and malformed prices are discarded', () {
    final data = {
      's': 'BTCUSDT',
      'c': '125.5',
      'P': '-1.2',
      'q': '80123',
      'C': _when.millisecondsSinceEpoch,
      'h': '128',
      'l': '123',
    };
    final tick = parseTicker(data, streaming: true)!;
    expect(tick.price, 125.5);
    expect(tick.change, -1.2);
    expect(tick.volume, 80123);
    expect(parseTicker({...data, 'c': 'NaN'}, streaming: true), isNull);
  });

  test(
    'Hive persists both theme and migrated bookmarks across reopening',
    () async {
      SharedPreferences.setMockInitialValues({
        'market_lens_watchlist': ['bitcoin'],
      });
      final directory = await Directory.systemTemp.createTemp(
        'market-lens-test',
      );
      Hive.init(directory.path);
      addTearDown(() async {
        await Hive.close();
        await directory.delete(recursive: true);
      });
      final box = await Hive.openBox<dynamic>('market_lens_test');
      final old = LocalMarketStore(box);
      expect(await old.read(), {'bitcoin'});
      await old.write({'ethereum'});
      await old.saveTheme('dark');
      await box.close();
      final reopened = LocalMarketStore(
        await Hive.openBox<dynamic>('market_lens_test'),
      );
      expect(await reopened.read(), {'ethereum'});
      expect(reopened.theme, 'dark');
    },
  );
}
