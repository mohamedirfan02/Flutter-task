import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/market.dart';
import '../widgets/common.dart';
import '../widgets/price_chart.dart';
import 'market_state.dart';

class CoinDetailScreen extends StatelessWidget {
  const CoinDetailScreen({super.key, required this.initialCoin});
  final Coin initialCoin;

  @override
  Widget build(BuildContext context) {
    final coin =
        context.select<MarketState, Coin?>(
          (state) => state.byId(initialCoin.id),
        ) ??
        initialCoin;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final local = coin.ticker.time.toLocal();
    final time = TimeOfDay.fromDateTime(local).format(context);
    return Scaffold(
      appBar: AppBar(title: Text(coin.name), actions: [SaveButton(coin.id)]),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 770),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(17, 8, 17, 25),
              children: [
                Row(
                  children: [
                    CoinIcon(coin, size: 51),
                    const SizedBox(width: 11),
                    Flexible(
                      child: Text(
                        '${coin.pair} · Binance Spot',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${priceLabel(coin.price, currency: false)} USDT',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 5),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    ChangeLabel(coin.change, badge: true),
                    Text(
                      '24h · Last quote at $time',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                const _HistoryPanel(),
                const SizedBox(height: 18),
                _Metrics(
                  title: 'Trading activity',
                  source: 'Binance Spot',
                  rows: [
                    ('24h high', _usdt(coin.ticker.high)),
                    ('24h low', _usdt(coin.ticker.low)),
                    (
                      '24h trading volume',
                      coin.volume == null
                          ? '—'
                          : '${compactLabel(coin.volume, currency: false)} USDT',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Metrics(
                  title: 'Market fundamentals',
                  source: 'CoinLore',
                  rows: [
                    (
                      'Market cap',
                      coin.cap == null ? '—' : '${compactLabel(coin.cap)} USD',
                    ),
                    (
                      'Circulating supply',
                      coin.supply == null
                          ? '—'
                          : '${compactLabel(coin.supply, currency: false)} ${coin.symbol}',
                    ),
                    (
                      'Market cap rank',
                      coin.rank == null ? '—' : '#${coin.rank}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _usdt(double? value) =>
      value == null ? '—' : '${priceLabel(value, currency: false)} USDT';
}

class _Metrics extends StatelessWidget {
  const _Metrics({
    required this.title,
    required this.source,
    required this.rows,
  });
  final String title, source;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 3),
          Text(source, style: TextStyle(color: secondary, fontSize: 12)),
          const SizedBox(height: 11),
          for (final (name, value) in rows) ...[
            const Divider(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(name, style: TextStyle(color: secondary)),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryPanel extends StatelessWidget {
  const _HistoryPanel();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HistoryState>();
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Price history', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 3),
          const Text(
            'Candle close in USDT · Time shown is candle start',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final range in ChartRange.values)
                ChoiceChip(
                  label: Text(range.label),
                  selected: state.range == range,
                  onSelected: (_) {
                    if (state.range != range) state.load(range);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (state.loading)
            const SizedBox(
              height: 188,
              child: Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading price history',
                ),
              ),
            )
          else if (state.error case final message?)
            MessagePanel(
              icon: LucideIcons.cloudOff,
              title: 'Chart unavailable',
              message: message,
              action: () => state.load(state.range),
            )
          else if (state.points.length < 2)
            const MessagePanel(
              icon: LucideIcons.chartNoAxesCombined,
              title: 'No chart data',
              message: 'Try another time range.',
            )
          else
            PriceChart(points: state.points),
        ],
      ),
    );
  }
}
