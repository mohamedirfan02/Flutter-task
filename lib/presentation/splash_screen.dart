import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // Plays once: mark + line draw + title fade-in.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  // Loops forever: ripple rings + spinning arc.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  bool _reduced = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);

    if (!_started || reduced != _reduced) {
      _reduced = reduced;
      _started = true;

      if (reduced) {
        _intro.value = 1;
        _loop
          ..stop()
          ..value = 0;
      } else {
        if (!_intro.isCompleted && !_intro.isAnimating) _intro.forward();
        if (!_loop.isAnimating) _loop.repeat();
      }
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(.45, 1, curve: Curves.easeOut),
    );
    final titleSlide = Tween<Offset>(
      begin: const Offset(0, .25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(.45, 1, curve: Curves.easeOutCubic),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppTheme.brandPrimary,
      ),
      child: Scaffold(
        backgroundColor: AppTheme.brandPrimary,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_intro, _loop]),
                      builder: (context, _) => CustomPaint(
                        size: const Size.square(154),
                        painter: _PulseMark(
                          intro: Curves.easeOutCubic.transform(_intro.value),
                          loop: _loop.value,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                FadeTransition(
                  opacity: titleFade,
                  child: SlideTransition(
                    position: titleSlide,
                    child: const Text(
                      'Market Lens',
                      style: TextStyle(
                        color: AppTheme.brandOnPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PulseMark extends CustomPainter {
  const _PulseMark({required this.intro, required this.loop});

  /// 0 → 1, one-shot entrance (already eased).
  final double intro;

  /// 0 → 1, repeating.
  final double loop;

  static int _alpha(double value) => value.clamp(0, 255).round();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 154 * (.85 + .15 * intro);

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);

    // Static guide ring.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppTheme.brandHighlight.withAlpha(_alpha(60 * intro));
    canvas.drawCircle(Offset.zero, 52, ring);

    // Two ripples travelling outward, offset by half a cycle.
    for (var i = 0; i < 2; i++) {
      final t = (loop + i * .5) % 1;
      ring.color = AppTheme.brandHighlight
          .withAlpha(_alpha(90 * (1 - t) * intro));
      canvas.drawCircle(Offset.zero, 44 + 30 * t, ring);
    }

    // Spinning arc.
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = AppTheme.brandHighlight.withAlpha(_alpha(238 * intro));
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 56),
      -math.pi / 2 + loop * 2 * math.pi,
      .72,
      false,
      arc,
    );

    // Tile.
    final tile = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 78, height: 78),
      const Radius.circular(22),
    );
    canvas.drawRRect(
      tile,
      Paint()..color = AppTheme.brandOnPrimary.withAlpha(_alpha(31 * intro)),
    );

    // Pulse line, drawn progressively after the tile appears.
    final lineT = const Interval(.25, 1, curve: Curves.easeOut).transform(intro);
    final line = Path()
      ..moveTo(-27, 2)
      ..lineTo(-18, 2)
      ..lineTo(-11, -11)
      ..lineTo(-2, 15)
      ..lineTo(9, -18)
      ..lineTo(16, 2)
      ..lineTo(27, 2);

    final metrics = line.computeMetrics().toList();
    if (metrics.isNotEmpty && lineT > 0) {
      final metric = metrics.first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * lineT),
        Paint()
          ..color = AppTheme.brandOnPrimary
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PulseMark old) =>
      intro != old.intro || loop != old.loop;
}