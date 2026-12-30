import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Mappa anatomica anteriore & posteriore scolpita:
/// illumina ciascuno degli 11 gruppi muscolari allenati nella settimana.
class MuscleAnatomyView extends StatelessWidget {
  const MuscleAnatomyView({super.key, required this.trainedMuscles});
  final Set<String> trainedMuscles;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            children: [
              const Text(
                'ANTERIORE',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  color: ChronosColors.textDim,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 220,
                child: CustomPaint(
                  painter: _AnatomyPainter(trainedMuscles, front: true),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: [
              const Text(
                'POSTERIORE',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  color: ChronosColors.textDim,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 220,
                child: CustomPaint(
                  painter: _AnatomyPainter(trainedMuscles, front: false),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnatomyPainter extends CustomPainter {
  const _AnatomyPainter(this.trained, {required this.front});
  final Set<String> trained;
  final bool front;

  Paint _fill(String key) {
    final active = trained.contains(key);
    return Paint()
      ..color = active
          ? const Color(0xFF38BDF8).withValues(alpha: 0.78)
          : const Color(0xFF283556).withValues(alpha: 0.65);
  }

  Paint _stroke(String key) {
    final active = trained.contains(key);
    return Paint()
      ..color = active
          ? const Color(0xFF7DD3FC)
          : Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 1.4 : 0.9;
  }

  void _zone(Canvas canvas, Path path, String key) {
    canvas.drawPath(path, _fill(key));
    canvas.drawPath(path, _stroke(key));
  }

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    final sc = s.height / 220;

    Path rrect(double x, double y, double w, double h, double rad) => Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx + x * sc, y * sc), width: w * sc, height: h * sc),
        Radius.circular(rad * sc),
      ));

    // Testa + collo neutri
    final basePaint = Paint()..color = const Color(0xFF1F2A47);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, 19 * sc), width: 22 * sc, height: 26 * sc),
      basePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 36 * sc), width: 12 * sc, height: 10 * sc),
        Radius.circular(4 * sc),
      ),
      basePaint,
    );

    if (front) {
      // Spalle / Deltoidi
      _zone(canvas, rrect(-26, 52, 14, 18, 7), 'shoulders');
      _zone(canvas, rrect(26, 52, 14, 18, 7), 'shoulders');
      // Pettorali
      _zone(canvas, rrect(-11, 58, 19, 18, 6), 'chest');
      _zone(canvas, rrect(11, 58, 19, 18, 6), 'chest');
      // Bicipiti
      _zone(canvas, rrect(-30, 74, 11, 22, 5), 'biceps');
      _zone(canvas, rrect(30, 74, 11, 22, 5), 'biceps');
      // Avambracci
      _zone(canvas, rrect(-33, 99, 9, 22, 4), 'forearms');
      _zone(canvas, rrect(33, 99, 9, 22, 4), 'forearms');
      // Addome (6-pack)
      _zone(canvas, rrect(-6, 80, 10, 10, 3), 'abs');
      _zone(canvas, rrect(6, 80, 10, 10, 3), 'abs');
      _zone(canvas, rrect(-6, 92, 10, 10, 3), 'abs');
      _zone(canvas, rrect(6, 92, 10, 10, 3), 'abs');
      _zone(canvas, rrect(-5.5, 104, 9, 10, 3), 'abs');
      _zone(canvas, rrect(5.5, 104, 9, 10, 3), 'abs');
      // Quadricipiti
      _zone(canvas, rrect(-12, 138, 18, 44, 8), 'quads');
      _zone(canvas, rrect(12, 138, 18, 44, 8), 'quads');
      // Polpacci front/tibiali
      _zone(canvas, rrect(-12, 184, 12, 34, 6), 'calves');
      _zone(canvas, rrect(12, 184, 12, 34, 6), 'calves');
    } else {
      // Spalle posteriori
      _zone(canvas, rrect(-26, 52, 14, 18, 7), 'shoulders');
      _zone(canvas, rrect(26, 52, 14, 18, 7), 'shoulders');
      // Dorsali & Trapezi
      final backPath = Path()
        ..moveTo(cx - 20 * sc, 46 * sc)
        ..lineTo(cx + 20 * sc, 46 * sc)
        ..lineTo(cx + 14 * sc, 94 * sc)
        ..lineTo(cx - 14 * sc, 94 * sc)
        ..close();
      _zone(canvas, backPath, 'back');
      // Tricipiti
      _zone(canvas, rrect(-30, 74, 11, 22, 5), 'triceps');
      _zone(canvas, rrect(30, 74, 11, 22, 5), 'triceps');
      // Avambracci
      _zone(canvas, rrect(-33, 99, 9, 22, 4), 'forearms');
      _zone(canvas, rrect(33, 99, 9, 22, 4), 'forearms');
      // Glutei
      _zone(canvas, rrect(-10, 110, 18, 22, 9), 'glutes');
      _zone(canvas, rrect(10, 110, 18, 22, 9), 'glutes');
      // Femorali
      _zone(canvas, rrect(-12, 144, 17, 38, 8), 'hamstrings');
      _zone(canvas, rrect(12, 144, 17, 38, 8), 'hamstrings');
      // Polpacci
      _zone(canvas, rrect(-12, 184, 13, 34, 6), 'calves');
      _zone(canvas, rrect(12, 184, 13, 34, 6), 'calves');
    }
  }

  @override
  bool shouldRepaint(_AnatomyPainter old) =>
      old.front != front || old.trained.length != trained.length;
}

/// Grafico battito cardiaco (Giornaliero / Settimanale / Mensile).
class HeartRateAreaChart extends StatelessWidget {
  const HeartRateAreaChart({
    super.key,
    required this.values,
    required this.labels,
    this.color = ChronosColors.rose,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 130,
          width: double.infinity,
          child: CustomPaint(
            painter: _AreaChartPainter(values: values, color: color),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: labels
              .map(
                (l) => Text(
                  l,
                  style: const TextStyle(fontSize: 10.5, color: ChronosColors.textFaint),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _AreaChartPainter extends CustomPainter {
  const _AreaChartPainter({required this.values, required this.color});
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min) - 8;
    final maxV = values.reduce(math.max) + 10;
    final span = (maxV - minV).clamp(1.0, 999.0);

    // Linee griglia orizzontali
    final gridPaint = Paint()..color = Colors.white.withValues(alpha: 0.08);
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minV) / span;
      final y = size.height - norm * (size.height - 16) - 8;
      pts.add(Offset(x, y));
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final midX = (pts[i].dx + pts[i + 1].dx) / 2;
      line.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.36), Colors.transparent],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    for (final p in pts) {
      canvas.drawCircle(p, 3.6, Paint()..color = ChronosColors.bg);
      canvas.drawCircle(p, 2.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_AreaChartPainter old) => old.values != values || old.color != color;
}

/// Bicchiere d'acqua animato con doppia onda fluida, cubetti di ghiaccio e getto.
class AnimatedWaterGlass extends StatefulWidget {
  const AnimatedWaterGlass({
    super.key,
    required this.ratio,
    required this.pouring,
  });

  final double ratio;
  final bool pouring;

  @override
  State<AnimatedWaterGlass> createState() => _AnimatedWaterGlassState();
}

class _AnimatedWaterGlassState extends State<AnimatedWaterGlass>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      height: 112,
      child: AnimatedBuilder(
        animation: _waveCtrl,
        builder: (_, __) => CustomPaint(
          painter: _WaterGlassPainter(
            ratio: widget.ratio.clamp(0.0, 1.0),
            phase: _waveCtrl.value * math.pi * 2,
            pouring: widget.pouring,
          ),
        ),
      ),
    );
  }
}

class _WaterGlassPainter extends CustomPainter {
  const _WaterGlassPainter({
    required this.ratio,
    required this.phase,
    required this.pouring,
  });
  final double ratio;
  final double phase;
  final bool pouring;

  @override
  void paint(Canvas canvas, Size s) {
    final glass = Path()
      ..moveTo(10, 16)
      ..lineTo(s.width - 10, 16)
      ..lineTo(s.width - 18, s.height - 6)
      ..quadraticBezierTo(s.width / 2, s.height + 2, 18, s.height - 6)
      ..close();

    // Getto d'acqua quando si aggiunge un bicchiere
    if (pouring) {
      canvas.drawLine(
        Offset(s.width / 2, 0),
        Offset(s.width / 2, s.height * (1 - ratio * 0.78)),
        Paint()
          ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.85)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.save();
    canvas.clipPath(glass);
    final fillTop = s.height - 8 - (s.height - 26) * ratio;

    // Onda secondaria
    final w2 = Path()..moveTo(0, s.height);
    for (var x = 0.0; x <= s.width; x += 3) {
      final y = fillTop + math.sin((x / s.width) * math.pi * 2 - phase) * 3.2;
      w2.lineTo(x, y);
    }
    w2.lineTo(s.width, s.height);
    w2.close();
    canvas.drawPath(w2, Paint()..color = const Color(0xFF0284C7).withValues(alpha: 0.55));

    // Onda principale
    final w1 = Path()..moveTo(0, s.height);
    for (var x = 0.0; x <= s.width; x += 3) {
      final y = fillTop + math.sin((x / s.width) * math.pi * 2 + phase) * 4.2;
      w1.lineTo(x, y);
    }
    w1.lineTo(s.width, s.height);
    w1.close();
    canvas.drawPath(
      w1,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF38BDF8), Color(0xFF0369A1)],
        ).createShader(Rect.fromLTWH(0, fillTop, s.width, s.height - fillTop)),
    );

    // Cubetti di ghiaccio galleggianti + bollicine
    if (ratio > 0.22) {
      final iceY = fillTop + 6 + math.sin(phase) * 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width * 0.38, iceY), width: 12, height: 10), const Radius.circular(3)),
        Paint()..color = Colors.white.withValues(alpha: 0.34),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width * 0.62, iceY + 3), width: 10, height: 9), const Radius.circular(3)),
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
      canvas.drawCircle(Offset(s.width * 0.48, fillTop + 22), 2.2, Paint()..color = Colors.white.withValues(alpha: 0.45));
      canvas.drawCircle(Offset(s.width * 0.56, fillTop + 34), 1.6, Paint()..color = Colors.white.withValues(alpha: 0.35));
    }
    canvas.restore();

    // Bordo vetro + riflesso
    canvas.drawPath(
      glass,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawLine(
      const Offset(18, 24),
      Offset(22, s.height - 16),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WaterGlassPainter old) =>
      old.ratio != ratio || old.phase != phase || old.pouring != pouring;
}

/// Arco lunare del sonno (Salute).
class SleepMoonArc extends StatelessWidget {
  const SleepMoonArc({super.key, required this.hours});
  final double hours;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      height: 82,
      child: CustomPaint(
        painter: _SleepArcPainter((hours / 9.0).clamp(0.0, 1.0)),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${hours.toStringAsFixed(1)}h',
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),
                const Text(
                  'Sonno Watch',
                  style: TextStyle(fontSize: 10.5, color: ChronosColors.textDim),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SleepArcPainter extends CustomPainter {
  const _SleepArcPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Rect.fromCircle(center: Offset(s.width / 2, s.height - 6), radius: s.width * 0.43);
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * progress,
      false,
      Paint()
        ..shader = const LinearGradient(colors: [ChronosColors.accent, ChronosColors.cyan]).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SleepArcPainter old) => old.progress != progress;
}

/// Mini sparkline per PR Palestra e trend 6 settimane J.A.R.V.I.S.
class MiniSparkline extends StatelessWidget {
  const MiniSparkline({
    super.key,
    required this.values,
    this.color = ChronosColors.cyan,
    this.height = 46,
  });

  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _AreaChartPainter(values: values, color: color)),
    );
  }
}
