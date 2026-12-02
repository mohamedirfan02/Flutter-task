import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../domain/market.dart';
import '../presentation/market_state.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 37});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppTheme.brandPrimary,
      borderRadius: BorderRadius.circular(size * .28),
    ),
    child: Icon(LucideIcons.activity, color: Colors.white, size: size * .61),
  );
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

class MessagePanel extends StatelessWidget {
  const MessagePanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.actionLabel = 'Retry',
  });
  final IconData icon;
  final String title, message, actionLabel;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Surface(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 31),
            const SizedBox(height: 11),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (action != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(onPressed: action, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  const CoinIcon(this.coin, {super.key, this.size = 43});
  final Coin coin;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/coins/${coin.symbol.toLowerCase()}.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => CircleAvatar(
      radius: size / 2,
      child: Icon(LucideIcons.coins, size: size * .58),
    ),
  );
}

class ChangeLabel extends StatelessWidget {
  const ChangeLabel(
    this.value, {
    super.key,
    this.badge = false,
    this.dense = false,
  });
  final double? value;
  final bool badge, dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = value;
    final color = change == null || change == 0
        ? theme.colorScheme.onSurfaceVariant
        : change > 0
        ? AppTheme.gain(context)
        : AppTheme.loss(context);
    final label = change == null
        ? '—'
        : '${change > 0 ? '+' : ''}${change.toStringAsFixed(2)}%';
    final text = Text(
      label,
      textAlign: TextAlign.end,
      style: TextStyle(
        color: color,
        fontSize: dense ? 11.5 : 13,
        fontWeight: FontWeight.w700,
      ),
    );
    if (!badge) return text;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: text,
      ),
    );
  }
}

class SaveButton extends StatelessWidget {
  const SaveButton(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) {
    final state = context.read<MarketState>();
    final saved = context.select<MarketState, bool>(
      (value) => value.isSaved(id),
    );
    final saving = context.select<MarketState, bool>((value) => value.saving);
    return IconButton(
      color: saved ? Theme.of(context).colorScheme.primary : null,
      tooltip: saved ? 'Remove from watchlist' : 'Add to watchlist',
      icon: Icon(saved ? LucideIcons.bookmarkCheck : LucideIcons.bookmark),
      onPressed: saving
          ? null
          : () async {
              final success = await state.toggle(id);
              if (!success && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not save the watchlist.'),
                  ),
                );
              }
            },
    );
  }
}
