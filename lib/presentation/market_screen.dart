import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:liquid_pull_to_refresh/liquid_pull_to_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/market.dart';
import '../widgets/common.dart';
import '../widgets/price_chart.dart';
import 'detail_screen.dart';
import 'market_state.dart';
import 'market_overview.dart';
import 'market_table.dart';

class MarketScreen extends StatefulWidget {
  const MarketScreen({
    super.key,
    required this.mode,
    required this.onThemeChanged,
    this.temporaryStorage = false,
  });
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final bool temporaryStorage;

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<MarketState>().setPaused(false);
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      context.read<MarketState>().setPaused(true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  void _open(Coin coin, MarketState state) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider(
          create: (_) =>
              HistoryState(state.repository, coin)..load(ChartRange.week),
          child: CoinDetailScreen(initialCoin: coin),
        ),
      ),
    );
  }

  void _pickTab(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  void _showSources() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(22, 0, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Data sources',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Text(
                'Binance Spot provides exchange prices, volume, 24-hour changes and price history in USDT.',
              ),
              SizedBox(height: 10),
              Text(
                'CoinLore provides market capitalization in USD, circulating supply and global market cap rank.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketState>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shown = _tab == 2 ? state.watchlist : state.visible;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            BrandMark(),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Market Lens',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Data sources',
            onPressed: _showSources,
            icon: const Icon(LucideIcons.info),
          ),
          Tooltip(
            message: 'Appearance',
            child: Switch(
              value: widget.mode == ThemeMode.dark,
              onChanged: (isDark) => widget.onThemeChanged(
                isDark ? ThemeMode.dark : ThemeMode.light,
              ),
              thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
                final isDark = states.contains(WidgetState.selected);
                return Icon(
                  isDark ? LucideIcons.moon : LucideIcons.sun,
                  size: 14,
                );
              }),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _pickTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(LucideIcons.chartCandlestick),
            label: 'Markets',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.chartNoAxesColumnIncreasing),
            label: 'Statistics',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.bookmark),
            label: 'Watchlist',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final table = MarketTableLayout.forWidth(
                  constraints.maxWidth - 28,
                  MediaQuery.textScalerOf(context).scale(1),
                  _tab == 2,
                );
                return LiquidPullToRefresh(
                  key: ValueKey(_tab),
                  onRefresh: state.reload,
                  color: colors.primary,
                  backgroundColor: colors.onPrimary,
                  height: 54,
                  showChildOpacityTransition: false,
                  child: CustomScrollView(
                    key: PageStorageKey(_tab),
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 3),
                        sliver: SliverList.list(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    [
                                      'Markets',
                                      'Market statistics',
                                      'Watchlist',
                                    ][_tab],
                                    style: theme.textTheme.headlineMedium,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _FeedBadge(state.feed),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              [
                                'Binance Spot · USDT',
                                'Tracked Binance Spot pairs',
                                'Follow the pairs you save.',
                              ][_tab],
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                            if (state.updatedAt case final updated?) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Last quote at ${TimeOfDay.fromDateTime(updated.toLocal()).format(context)}',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            if (widget.temporaryStorage) ...[
                              const Text(
                                'Settings and bookmarks are available for this session.',
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (_tab == 0 &&
                                state.coins.isNotEmpty &&
                                state.query.trim().isEmpty) ...[
                              MarketOverview(coins: state.coins),
                              const SizedBox(height: 13),
                            ],
                            if (state.loading) ...[
                              const LinearProgressIndicator(
                                semanticsLabel: 'Loading Binance market data',
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (state.error case final message?) ...[
                              MessagePanel(
                                icon: LucideIcons.cloudOff,
                                title: 'Could not refresh markets',
                                message: message,
                                action: state.reload,
                              ),
                              const SizedBox(height: 14),
                            ],
                            if (!state.loading &&
                                state.error == null &&
                                state.coins.isEmpty)
                              MessagePanel(
                                icon: LucideIcons.chartNoAxesCombined,
                                title: 'No market data',
                                message: 'No tracked pairs were returned.',
                                action: state.reload,
                              ),
                            if (_tab == 0 && state.coins.isNotEmpty) ...[
                              TextField(
                                controller: _search,
                                onChanged: state.search,
                                decoration: InputDecoration(
                                  hintText: 'Search coin or pair',
                                  prefixIcon: const Icon(LucideIcons.search),
                                  suffixIcon: state.query.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Clear search',
                                          icon: const Icon(LucideIcons.x),
                                          onPressed: () {
                                            _search.clear();
                                            state.search('');
                                          },
                                        ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              _Controls(state),
                              if (shown.isEmpty)
                                MessagePanel(
                                  icon: LucideIcons.searchX,
                                  title: 'No matching pairs',
                                  message:
                                      'Try a different name, symbol or filter.',
                                  actionLabel: 'Reset filters',
                                  action: () {
                                    _search.clear();
                                    state.search('');
                                    state.setFilter(MarketFilter.all);
                                  },
                                ),
                            ],
                            if (_tab == 1 && state.coins.isNotEmpty)
                              _Statistics(
                                coins: state.coins,
                                onOpen: (coin) => _open(coin, state),
                              ),
                            if (_tab == 2 &&
                                !state.loading &&
                                state.error == null &&
                                state.coins.isNotEmpty &&
                                shown.isEmpty)
                              MessagePanel(
                                icon: LucideIcons.bookmark,
                                title: 'Your watchlist is empty',
                                message: 'Bookmark a pair to follow its price and daily change.',
                                actionLabel: 'Browse markets',
                                action: () => _pickTab(0),
                              ),
                            if (_tab != 1 && shown.isNotEmpty) ...[
                              const SizedBox(height: 7),
                              MarketTableHeader(layout: table),
                            ],
                          ],
                        ),
                      ),
                      if (_tab != 1)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate((context, i) {
                              final coin = shown[i];
                              return Column(
                                children: [
                                  MarketTableRow(
                                    coin: coin,
                                    layout: table,
                                    onOpen: () => _open(coin, state),
                                  ),
                                  Divider(
                                    height: 1,
                                    color: colors.outlineVariant,
                                  ),
                                ],
                              );
                            }, childCount: shown.length),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedBadge extends StatelessWidget {
  const _FeedBadge(this.status);
  final FeedStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (label, icon) = switch (status) {
      FeedStatus.live => ('Live', LucideIcons.radio),
      FeedStatus.reconnecting => ('Reconnecting', LucideIcons.refreshCw),
      FeedStatus.paused => ('Paused', LucideIcons.pause),
      FeedStatus.connecting => ('Connecting', LucideIcons.refreshCw),
      FeedStatus.unavailable => ('Unavailable', LucideIcons.cloudOff),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls(this.state);
  final MarketState state;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 1,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final (type, label) in const [
        (MarketFilter.all, 'All'),
        (MarketFilter.gainers, 'Gainers'),
        (MarketFilter.losers, 'Losers'),
      ])
        ChoiceChip(
          label: Text(label),
          selected: type == state.filter,
          onSelected: (_) => state.setFilter(type),
        ),
      PopupMenuButton<MarketSort>(
        tooltip: 'Sort pairs',
        onSelected: state.setSort,
        initialValue: state.sort,
        itemBuilder: (_) => [
          for (final (type, label) in const [
            (MarketSort.volume, '24h volume'),
            (MarketSort.price, 'Price'),
            (MarketSort.change, '24h change'),
            (MarketSort.rank, 'Market cap rank'),
          ])
            PopupMenuItem(value: type, child: Text(label)),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.arrowDownUp, size: 18),
              const SizedBox(width: 5),
              Text(switch (state.sort) {
                MarketSort.volume => 'Volume',
                MarketSort.price => 'Price',
                MarketSort.change => '24h change',
                MarketSort.rank => 'Cap rank',
              }),
            ],
          ),
        ),
      ),
    ],
  );
}

class _Statistics extends StatelessWidget {
  const _Statistics({required this.coins, required this.onOpen});
  final List<Coin> coins;
  final ValueChanged<Coin> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gainers = coins.where((coin) => (coin.change ?? 0) > 0).toList()
      ..sort((a, b) => b.change!.compareTo(a.change!));
    final losers = coins.where((coin) => (coin.change ?? 0) < 0).toList()
      ..sort((a, b) => a.change!.compareTo(b.change!));
    final amounts = coins
        .map((coin) => coin.volume)
        .whereType<double>()
        .toList();
    final total = amounts.isEmpty ? null : amounts.reduce((a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('24h volume across tracked pairs'),
              const SizedBox(height: 7),
              Text(
                total == null
                    ? '—'
                    : '${compactLabel(total, currency: false)} USDT',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),
              Text(
                '${coins.length} markets · ${gainers.length} rising · ${losers.length} falling',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 19),
        for (final (title, list) in [
          ('Top gainers', gainers),
          ('Top losers', losers),
        ]) ...[
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Surface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(9),
                    child: Text('No pairs in this group.'),
                  ),
                for (final coin in list.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => onOpen(coin),
                    leading: CoinIcon(coin, size: 35),
                    title: Text(coin.name),
                    subtitle: Text(coin.pair),
                    trailing: ChangeLabel(coin.change, badge: true),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
