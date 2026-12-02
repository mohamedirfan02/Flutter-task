import 'package:material_ui/material_ui.dart';

import '../domain/market.dart';
import '../widgets/common.dart';
import '../widgets/price_chart.dart';

class MarketTableLayout {
  const MarketTableLayout({
    required this.showRank,
    required this.stackChange,
    required this.watchlist,
  });

  factory MarketTableLayout.forWidth(
    double width,
    double scale,
    bool watchlist,
  ) => MarketTableLayout(
    showRank: width >= 410 && scale <= 1.25,
    stackChange: width < (watchlist ? 375 : 325) || scale > 1.25,
    watchlist: watchlist,
  );

  final bool showRank, stackChange, watchlist;
}

class MarketTableHeader extends StatelessWidget {
  const MarketTableHeader({super.key, required this.layout});
  final MarketTableLayout layout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(11),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
        child: DefaultTextStyle(
          style: theme.textTheme.labelSmall!.copyWith(
            color: colors.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          child: _Columns(
            layout: layout,
            header: true,
            rank: const Text('Rank'),
            asset: const Text('Asset'),
            price: Text(
              layout.stackChange ? 'Price / 24h' : 'Price',
              textAlign: TextAlign.end,
            ),
            change: const Text('24h', textAlign: TextAlign.end),
            cap: const Text('Mkt cap', textAlign: TextAlign.end),
          ),
        ),
      ),
    );
  }
}

class MarketTableRow extends StatelessWidget {
  const MarketTableRow({
    super.key,
    required this.coin,
    required this.layout,
    required this.onOpen,
  });
  final Coin coin;
  final MarketTableLayout layout;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final price = _Number(priceLabel(coin.price, currency: false));
    final cells = _Columns(
      layout: layout,
      rank: Text(
        coin.rank?.toString() ?? '—',
        style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
      ),
      asset: Row(
        children: [
          CoinIcon(coin, size: 28),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  coin.symbol,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  coin.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      price: layout.stackChange
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [price, ChangeLabel(coin.change, dense: true)],
            )
          : price,
      change: ChangeLabel(coin.change, dense: true),
      cap: _Number(compactLabel(coin.cap), color: colors.onSurfaceVariant),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: layout.watchlist
              ? Row(
                  children: [
                    Expanded(child: cells),
                    SizedBox(
                      width: _Columns.bookmarkWidth,
                      child: SaveButton(coin.id),
                    ),
                  ],
                )
              : cells,
        ),
      ),
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns({
    required this.layout,
    required this.rank,
    required this.asset,
    required this.price,
    required this.change,
    required this.cap,
    this.header = false,
  });
  static const double bookmarkWidth = 44;
  final MarketTableLayout layout;
  final Widget rank, asset, price, change, cap;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final headerBookmarkSpace = layout.watchlist && header;
    return Row(
      children: [
        if (layout.showRank) SizedBox(width: 39, child: rank),
        Expanded(flex: 5, child: asset),
        const SizedBox(width: 5),
        Expanded(flex: 4, child: price),
        if (!layout.stackChange) ...[
          const SizedBox(width: 5),
          Expanded(flex: 3, child: change),
        ],
        const SizedBox(width: 6),
        Expanded(flex: 4, child: cap),
        if (headerBookmarkSpace) const SizedBox(width: bookmarkWidth),
      ],
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.value, {this.color});
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => FittedBox(
    alignment: Alignment.centerRight,
    fit: BoxFit.scaleDown,
    child: Text(
      value,
      maxLines: 1,
      style: TextStyle(
        color: color,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
