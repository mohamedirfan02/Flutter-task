import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/market.dart';

class PriceChart extends StatefulWidget {
  const PriceChart({super.key, required this.points});
  final List<PricePoint> points;

  @override
  State<PriceChart> createState() => _PriceChartState();
}

class _PriceChartState extends State<PriceChart> {
  int? selected;

  @override
  void didUpdateWidget(covariant PriceChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.points, oldWidget.points)) selected = null;
  }

  void select(double x, double width) {
    final span = widget.points.last.time
        .difference(widget.points.first.time)
        .inMilliseconds;
    final fraction = ((x - 7) / math.max(1.0, width - 14)).clamp(0.0, 1.0);
    final target = span * fraction;
    var closest = 0;
    var distance = double.infinity;
    for (var i = 0; i < widget.points.length; i++) {
      final offset = widget.points[i].time
          .difference(widget.points.first.time)
          .inMilliseconds;
      final gap = span == 0
          ? (i - fraction * (widget.points.length - 1)).abs()
          : (offset - target).abs();
      if (gap < distance) {
        distance = gap;
        closest = i;
      }
    }
    setState(() => selected = closest);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final point = widget.points[selected ?? widget.points.length - 1];
    final local = point.time.toLocal();
    final date = MaterialLocalizations.of(context).formatShortDate(local);
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              priceLabel(point.price, currency: false),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            Flexible(
              child: Text(
                '$date · $time',
                textAlign: TextAlign.end,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          label: 'Price history. Drag or tap the chart to select a price.',
          child: SizedBox(
            height: 188,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return MouseRegion(
                  onHover: (event) => select(event.localPosition.dx, width),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (event) => select(event.localPosition.dx, width),
                    onHorizontalDragUpdate: (event) =>
                        select(event.localPosition.dx, width),
                    child: CustomPaint(
                      painter: _ChartPainter(widget.points, selected, colors),
                      child: const SizedBox.expand(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Inspect price', style: TextStyle(fontSize: 13)),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous chart point',
                  onPressed: (selected ?? widget.points.length - 1) == 0
                      ? null
                      : () => setState(() {
                          selected = (selected ?? widget.points.length - 1) - 1;
                        }),
                  icon: const Icon(LucideIcons.chevronLeft),
                ),
                IconButton(
                  tooltip: 'Next chart point',
                  onPressed:
                      (selected ?? widget.points.length - 1) >=
                          widget.points.length - 1
                      ? null
                      : () => setState(() => selected = selected! + 1),
                  icon: const Icon(LucideIcons.chevronRight),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.points, this.selected, this.colors);
  final List<PricePoint> points;
  final int? selected;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      7,
      8,
      math.max(8.0, size.width - 7),
      size.height - 8,
    );
    final min = points.map((point) => point.price).reduce(math.min);
    final max = points.map((point) => point.price).reduce(math.max);
    final start = points.first.time;
    final duration = points.last.time.difference(start).inMilliseconds;
    final positions = List.generate(points.length, (index) {
      final point = points[index];
      final x = duration == 0
          ? index / (points.length - 1)
          : point.time.difference(start).inMilliseconds / duration;
      final y = max == min ? .5 : (point.price - min) / (max - min);
      return Offset(plot.left + x * plot.width, plot.bottom - y * plot.height);
    });
    final grid = Paint()..color = colors.outlineVariant;
    for (var index = 0; index <= 4; index++) {
      final y = plot.top + plot.height * index / 4;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }
    final line = Path()..moveTo(positions.first.dx, positions.first.dy);
    for (final point in positions.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final area = Path.from(line)
      ..lineTo(positions.last.dx, plot.bottom)
      ..lineTo(positions.first.dx, plot.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.primary.withAlpha(76), colors.primary.withAlpha(4)],
        ).createShader(plot),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = colors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.35
        ..strokeJoin = StrokeJoin.round,
    );
    if (selected case final index?) {
      final point = positions[index];
      canvas.drawLine(
        Offset(point.dx, plot.top),
        Offset(point.dx, plot.bottom),
        Paint()..color = colors.onSurfaceVariant,
      );
      canvas.drawCircle(point, 6, Paint()..color = colors.surface);
      canvas.drawCircle(point, 4, Paint()..color = colors.primary);
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) =>
      points != oldDelegate.points ||
      selected != oldDelegate.selected ||
      colors != oldDelegate.colors;
}

String priceLabel(double? price, {bool currency = true}) {
  final prefix = currency ? '\$' : '';
  if (price == null) return '—';
  if (price == 0) return '${prefix}0.00';
  if (price.abs() < .000001) return '$prefix${price.toStringAsExponential(2)}';
  final digits = price.abs() >= 1 ? 2 : (price.abs() >= .01 ? 4 : 6);
  final parts = price.toStringAsFixed(digits).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '$prefix$whole.${parts.last}';
}

String compactLabel(double? amount, {bool currency = true}) {
  if (amount == null) return '—';
  final prefix = currency ? '\$' : '';
  for (final (scale, unit) in [
    (1e12, 'T'),
    (1e9, 'B'),
    (1e6, 'M'),
    (1e3, 'K'),
  ]) {
    if (amount.abs() >= scale) {
      return '$prefix${(amount / scale).toStringAsFixed(2)}$unit';
    }
  }
  return priceLabel(amount, currency: currency);
}
