import 'package:glassmorphism/glassmorphism.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../domain/market.dart';
import '../widgets/common.dart';
import '../widgets/price_chart.dart';

class MarketOverview extends StatelessWidget {
  const MarketOverview({super.key, required this.coins});
  final List<Coin> coins;

  @override
  Widget build(BuildContext context) {
    final values = coins.map((coin) => coin.cap).whereType<double>().toList();
    final volumes = coins
        .map((coin) => coin.volume)
        .whereType<double>()
        .toList();
    final changes = coins
        .map((coin) => coin.change)
        .whereType<double>()
        .toList();
    final rising = changes.where((change) => change > 0).length;
    final falling = changes.where((change) => change < 0).length;
    final cards = [
      _OverviewTile(
        label: 'Tracked market cap',
        value: compactLabel(_total(values)),
        detail: 'USD · ${values.length} of ${coins.length} assets',
        icon: LucideIcons.layers,
        accent: true,
      ),
      _OverviewTile(
        label: '24h spot volume',
        value: compactLabel(_total(volumes), currency: false),
        detail: 'USDT on Binance',
        icon: LucideIcons.chartNoAxesColumnIncreasing,
      ),
      _OverviewTile(
        label: 'Market breadth',
        value: '$rising up · $falling down',
        detail: changes.isEmpty
            ? 'No change data'
            : '${changes.length} tracked pairs',
        icon: LucideIcons.activity,
        extra: changes.isEmpty
            ? null
            : _BreadthBar(up: rising, down: falling, count: changes.length),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 630) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < cards.length; index++) ...[
                  if (index > 0) const SizedBox(width: 10),
                  Expanded(child: cards[index]),
                ],
              ],
            ),
          );
        }
        final width = (constraints.maxWidth * .46).clamp(139.0, 230.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < cards.length; index++) ...[
                  if (index > 0) const SizedBox(width: 9),
                  SizedBox(width: width, child: cards[index]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  double? _total(List<double> terms) => terms.isEmpty
      ? null
      : terms.fold<double>(0, (total, term) => total + term);
}

class _OverviewTile extends StatelessWidget {
  const _OverviewTile({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    this.accent = false,
    this.extra,
  });

  final String label, value, detail;
  final IconData icon;
  final bool accent;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final secondary = accent
        ? AppTheme.brandHighlight
        : colors.onSurfaceVariant;
    final foreground = accent ? AppTheme.brandOnPrimary : colors.onSurface;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 17,
          color: accent ? AppTheme.brandHighlight : colors.primary,
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: secondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: foreground,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -.55,
          ),
        ),
        const SizedBox(height: 5),
        Text(detail, style: TextStyle(color: secondary, fontSize: 11)),
        if (extra != null) ...[const SizedBox(height: 8), extra!],
      ],
    );
    const padding = EdgeInsets.fromLTRB(13, 12, 13, 12);
    if (!accent) return Surface(padding: padding, child: content);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.brandPrimary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: GlassmorphicContainer(
        padding: padding,
        borderRadius: 20,
        border: 1,
        blur: 4,
        linearGradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x1800ffe2), Color(0x00000000)],
        ),
        borderGradient: const LinearGradient(
          colors: [Color(0x40ffffff), Color(0x08ffffff)],
        ),
        child: content,
      ),
    );
  }
}

class _BreadthBar extends StatelessWidget {
  const _BreadthBar({
    required this.up,
    required this.down,
    required this.count,
  });
  final int up, down, count;

  @override
  Widget build(BuildContext context) {
    final flat = count - up - down;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 4,
          child: Row(
            children: [
              if (up > 0)
                Expanded(
                  flex: up,
                  child: ColoredBox(color: AppTheme.gain(context)),
                ),
              if (flat > 0)
                Expanded(
                  flex: flat,
                  child: ColoredBox(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              if (down > 0)
                Expanded(
                  flex: down,
                  child: ColoredBox(color: AppTheme.loss(context)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
