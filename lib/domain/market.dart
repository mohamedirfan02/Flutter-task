class Instrument {
  const Instrument(this.id, this.symbol, this.name, this.coinLoreSlug);
  final String id, symbol, name, coinLoreSlug;
  String get pair => '${symbol}USDT';
}

const instruments = [
  Instrument('bitcoin', 'BTC', 'Bitcoin', 'bitcoin'),
  Instrument('ethereum', 'ETH', 'Ethereum', 'ethereum'),
  Instrument('binancecoin', 'BNB', 'BNB', 'binance-coin'),
  Instrument('ripple', 'XRP', 'XRP', 'ripple'),
  Instrument('solana', 'SOL', 'Solana', 'solana'),
  Instrument('dogecoin', 'DOGE', 'Dogecoin', 'dogecoin'),
  Instrument('cardano', 'ADA', 'Cardano', 'cardano'),
  Instrument('avalanche-2', 'AVAX', 'Avalanche', 'avalanche'),
  Instrument('chainlink', 'LINK', 'Chainlink', 'chainlink'),
  Instrument('polkadot', 'DOT', 'Polkadot', 'polkadot'),
  Instrument('uniswap', 'UNI', 'Uniswap', 'uniswap'),
  Instrument('litecoin', 'LTC', 'Litecoin', 'litecoin'),
];

class Ticker {
  const Ticker({
    required this.pair,
    required this.time,
    required this.price,
    this.change,
    this.volume,
    this.high,
    this.low,
  });
  final String pair;
  final DateTime time;
  final double price;
  final double? change, volume, high, low;
}

class Fundamentals {
  const Fundamentals({this.rank, this.cap, this.supply});
  final int? rank;
  final double? cap, supply;
}

class Coin {
  const Coin(this.instrument, this.ticker, [this.fundamentals]);
  final Instrument instrument;
  final Ticker ticker;
  final Fundamentals? fundamentals;

  String get id => instrument.id;
  String get name => instrument.name;
  String get symbol => instrument.symbol;
  String get pair => instrument.pair;
  int? get rank => fundamentals?.rank;
  double get price => ticker.price;
  double? get change => ticker.change;
  double? get volume => ticker.volume;
  double? get cap => fundamentals?.cap;
  double? get supply => fundamentals?.supply;
}

class PricePoint {
  const PricePoint(this.time, this.price);
  final DateTime time;
  final double price;
}

enum ChartRange {
  day('24H', '1h', 24),
  week('7D', '4h', 42),
  month('30D', '1d', 30),
  quarter('90D', '1d', 90);

  const ChartRange(this.label, this.interval, this.points);
  final String label, interval;
  final int points;
}

abstract interface class MarketRepository {
  Future<List<Coin>> fetchCoins();
  Future<Map<String, Fundamentals>> fetchFundamentals();
  Future<List<PricePoint>> fetchHistory(Coin coin, ChartRange range);
  Stream<Ticker> watch(Set<String> pairs);
}

class MarketRequestException implements Exception {
  const MarketRequestException(this.message);
  final String message;
}
