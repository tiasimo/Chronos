import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import 'glass_card.dart';

// =============================================================================
// 1. POURING WATER CARD (caraffa che si inclina + getto + onde + cubetti)
// =============================================================================
class PouringWaterCard extends StatefulWidget {
  const PouringWaterCard({
    super.key,
    required this.glasses,
    required this.goal,
    required this.onAdd,
    required this.onRemove,
    this.animate = true,
  });

  final int glasses;
  final int goal;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final bool animate;

  @override
  State<PouringWaterCard> createState() => _PouringWaterCardState();
}

class _PouringWaterCardState extends State<PouringWaterCard>
    with TickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  late final AnimationController _pourCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 3));
    if (widget.animate) _waveCtrl.repeat();
    _pourCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 680));
  }

  @override
  void didUpdateWidget(covariant PouringWaterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    } else if (!widget.animate && _waveCtrl.isAnimating) {
      _waveCtrl.stop();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _pourCtrl.dispose();
    super.dispose();
  }

  void _handleAdd() {
    HapticFeedback.lightImpact();
    _pourCtrl.forward(from: 0);
    widget.onAdd();
  }

  @override
  Widget build(BuildContext context) {
    final safeGoal = widget.goal <= 0 ? 8 : widget.goal;
    final pct = (widget.glasses / safeGoal).clamp(0.0, 1.0);
    final liters = (widget.glasses * 0.25).toStringAsFixed(2);

    return BentoCard(
      accent: ChronosColors.teal,
      child: Row(
        children: [
          GestureDetector(
            onTap: _handleAdd,
            child: SizedBox(
              width: 92,
              height: 112,
              child: AnimatedBuilder(
                animation: Listenable.merge([_waveCtrl, _pourCtrl]),
                builder: (_, __) => CustomPaint(
                  painter: _PouringGlassPainter(
                    fillPct: pct,
                    waveT: _waveCtrl.value,
                    pourT: _pourCtrl.value,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Idratazione', style: ChronosText.serif(16)),
                    const Spacer(),
                    Text(
                      '${widget.glasses}/$safeGoal',
                      style: ChronosText.mono(15, color: ChronosColors.teal),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$liters L bevuti · Obiettivo ${(safeGoal * 0.25).toStringAsFixed(1)} L',
                  style: ChronosText.sans(12, color: ChronosColors.textMuted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _handleAdd,
                        style: FilledButton.styleFrom(
                          backgroundColor: ChronosColors.teal,
                          foregroundColor: ChronosColors.bgLowest,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: const Icon(Icons.water_drop_rounded, size: 16),
                        label: const Text('+1 Bicchiere'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      onPressed: widget.glasses > 0 ? widget.onRemove : null,
                      tooltip: 'Rimuovi un bicchiere',
                      icon: const Icon(Icons.remove_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PouringGlassPainter extends CustomPainter {
  const _PouringGlassPainter({
    required this.fillPct,
    required this.waveT,
    required this.pourT,
  });

  final double fillPct;
  final double waveT;
  final double pourT;

  @override
  void paint(Canvas canvas, Size size) {
    final pouring = pourT > 0 && pourT < 1.0;
    final tilt = pouring ? math.sin(pourT * math.pi) * 0.55 : 0.0;

    // 1. Mini caraffa stilizzata in alto a destra
    canvas.save();
    canvas.translate(size.width * 0.72, 16);
    canvas.rotate(-tilt);
    final jugPaint = Paint()
      ..color = ChronosColors.textSecondary.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final jug = Path()
      ..moveTo(-12, -8)
      ..lineTo(8, -8)
      ..lineTo(12, 10)
      ..lineTo(-10, 10)
      ..close();
    canvas.drawPath(jug, jugPaint);
    canvas.restore();

    // 2. Bicchiere trapezoidale
    final glassTop = 34.0;
    final glassBottom = size.height - 6.0;
    final topL = 16.0;
    final topR = size.width - 20.0;
    final botL = 22.0;
    final botR = size.width - 26.0;

    final glassPath = Path()
      ..moveTo(topL, glassTop)
      ..lineTo(botL, glassBottom)
      ..lineTo(botR, glassBottom)
      ..lineTo(topR, glassTop)
      ..close();

    // 3. Liquido + onde + cubetti
    if (fillPct > 0.01) {
      canvas.save();
      canvas.clipPath(glassPath);
      final waterY = glassBottom - (glassBottom - glassTop - 6) * fillPct;
      final wavePath = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width; x += 4) {
        final amp = pouring ? 3.5 : 2.0;
        final dy = math.sin((x / size.width) * math.pi * 2 + waveT * math.pi * 2) * amp;
        wavePath.lineTo(x, waterY + dy);
      }
      wavePath
        ..lineTo(size.width, size.height)
        ..close();

      final liquidPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ChronosColors.teal.withValues(alpha: 0.92),
            const Color(0xFF0E7490).withValues(alpha: 0.88),
          ],
        ).createShader(Rect.fromLTWH(0, waterY, size.width, size.height - waterY));
      canvas.drawPath(wavePath, liquidPaint);

      // Cubetti di ghiaccio galleggianti
      if (fillPct > 0.20) {
        final bob = math.sin(waveT * math.pi * 2) * 2.2;
        final icePaint = Paint()..color = Colors.white.withValues(alpha: 0.32);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(size.width * 0.42, waterY + 9 + bob), width: 11, height: 9),
            const Radius.circular(3),
          ),
          icePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(size.width * 0.58, waterY + 12 - bob), width: 9, height: 8),
            const Radius.circular(2.5),
          ),
          icePaint,
        );
      }
      canvas.restore();
    }

    // 4. Getto d'acqua durante il versamento
    if (pouring) {
      final waterY = glassBottom - (glassBottom - glassTop - 6) * fillPct;
      final streamPaint = Paint()
        ..color = ChronosColors.teal.withValues(alpha: math.sin(pourT * math.pi).clamp(0.0, 1.0))
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final stream = Path()
        ..moveTo(size.width * 0.62, 18)
        ..quadraticBezierTo(size.width * 0.48, 28, size.width * 0.48, waterY);
      canvas.drawPath(stream, streamPaint);
    }

    // 5. Bordo bicchiere
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = ChronosColors.textSecondary.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _PouringGlassPainter old) =>
      old.fillPct != fillPct || old.waveT != waveT || old.pourT != pourT;
}

// =============================================================================
// 2. DRAGGABLE SLEEP MOON CARD (arco lunare trascinabile 4h..12h + 7 fasi)
// =============================================================================
class DraggableSleepMoonCard extends StatelessWidget {
  const DraggableSleepMoonCard({
    super.key,
    required this.sleepHours,
    required this.onChanged,
  });

  final double sleepHours;
  final ValueChanged<double> onChanged;

  void _updateFromDrag(Offset localPos, double width) {
    final norm = ((localPos.dx - 24) / (width - 48)).clamp(0.0, 1.0);
    final rawHours = 4.0 + norm * 8.0;
    final snapped = (rawHours * 4).round() / 4.0; // step da 15 min
    if ((snapped - sleepHours).abs() >= 0.25) {
      HapticFeedback.selectionClick();
      onChanged(snapped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = sleepHours > 0 ? sleepHours : 0.0;
    final hoursInt = h.floor();
    final mins = ((h - hoursInt) * 60).round();

    return BentoCard(
      accent: ChronosColors.primaryLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Sonno & Recupero', style: ChronosText.serif(16)),
              const Spacer(),
              Text(
                h > 0 ? '${hoursInt}h ${mins.toString().padLeft(2, '0')}m' : '—',
                style: ChronosText.mono(15, color: ChronosColors.primaryLight),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Trascina la luna sull’arco o sincronizza Galaxy Watch Ultra 2',
            style: ChronosText.sans(11.5, color: ChronosColors.textMuted),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (_, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (d) => _updateFromDrag(d.localPosition, c.maxWidth),
              onTapDown: (d) => _updateFromDrag(d.localPosition, c.maxWidth),
              child: SizedBox(
                height: 82,
                width: double.infinity,
                child: CustomPaint(
                  painter: _SleepMoonArcPainter(
                    norm: ((h == 0 ? 7.5 : h) - 4.0).clamp(0.0, 8.0) / 8.0,
                    hasValue: h > 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('4h', style: TextStyle(fontSize: 11, color: ChronosColors.textMuted)),
              Text('8h ideale', style: TextStyle(fontSize: 11, color: ChronosColors.primaryLight)),
              Text('12h', style: TextStyle(fontSize: 11, color: ChronosColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SleepMoonArcPainter extends CustomPainter {
  const _SleepMoonArcPainter({required this.norm, required this.hasValue});
  final double norm;
  final bool hasValue;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 8);
    final radius = math.min(size.width / 2 - 24, size.height - 20);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Arco base
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = ChronosColors.ghostBorder(0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Arco attivo
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * norm,
      false,
      Paint()
        ..color = hasValue ? ChronosColors.primaryLight : ChronosColors.primary.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Luna interattiva lungo l'arco
    final ang = math.pi + math.pi * norm;
    final knob = Offset(center.dx + math.cos(ang) * radius, center.dy + math.sin(ang) * radius);
    canvas.drawCircle(knob, 14, Paint()..color = ChronosColors.primary.withValues(alpha: 0.25));
    canvas.drawCircle(knob, 9, Paint()..color = ChronosColors.gold);
    canvas.drawCircle(knob + const Offset(3, -1), 7, Paint()..color = ChronosColors.surface);
  }

  @override
  bool shouldRepaint(covariant _SleepMoonArcPainter old) =>
      old.norm != norm || old.hasValue != hasValue;
}

// =============================================================================
// 3. DAY WAVE CARD (curva sinusoidale 24h con orb ora attuale e marker eventi)
// =============================================================================
class DayWaveCard extends StatelessWidget {
  const DayWaveCard({super.key, required this.items});
  final List<ChronosItem> items;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final nowPct = (now.hour * 60 + now.minute) / 1440.0;

    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Ritmo della Giornata', style: ChronosText.serif(16)),
              const Spacer(),
              Text(
                '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                style: ChronosText.mono(13, color: ChronosColors.gold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 64,
            width: double.infinity,
            child: CustomPaint(
              painter: _DayWavePainter(nowPct: nowPct, items: items),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('00:00', style: TextStyle(fontSize: 10.5, color: ChronosColors.textMuted)),
              Text('06:00', style: TextStyle(fontSize: 10.5, color: ChronosColors.textMuted)),
              Text('12:00', style: TextStyle(fontSize: 10.5, color: ChronosColors.textMuted)),
              Text('18:00', style: TextStyle(fontSize: 10.5, color: ChronosColors.textMuted)),
              Text('24:00', style: TextStyle(fontSize: 10.5, color: ChronosColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayWavePainter extends CustomPainter {
  const _DayWavePainter({required this.nowPct, required this.items});
  final double nowPct;
  final List<ChronosItem> items;

  double _waveY(double xNorm, double h) => h * 0.54 - math.sin(xNorm * math.pi * 2 - math.pi / 2) * (h * 0.28);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (double x = 0; x <= size.width; x += 3) {
      final y = _waveY(x / size.width, size.height);
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = ChronosColors.primary.withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Marker eventi con orario
    for (final it in items) {
      if (it.time == null || !it.time!.contains(':')) continue;
      final parts = it.time!.split(':');
      final hh = int.tryParse(parts[0]) ?? 12;
      final mm = int.tryParse(parts[1]) ?? 0;
      final norm = ((hh * 60 + mm) / 1440.0).clamp(0.0, 1.0);
      final pt = Offset(norm * size.width, _waveY(norm, size.height));
      canvas.drawCircle(pt, 4.5, Paint()..color = it.color);
    }

    // Orb ora attuale
    final curPt = Offset(nowPct * size.width, _waveY(nowPct, size.height));
    canvas.drawCircle(curPt, 11, Paint()..color = ChronosColors.gold.withValues(alpha: 0.22));
    canvas.drawCircle(curPt, 5.5, Paint()..color = ChronosColors.gold);
  }

  @override
  bool shouldRepaint(covariant _DayWavePainter old) =>
      old.nowPct != nowPct || old.items.length != items.length;
}

// =============================================================================
// 4. RPG EVOLUTION, LIFE BALANCE & CONSISTENCY HEATMAP
// =============================================================================
class RpgEvolutionCard extends StatelessWidget {
  const RpgEvolutionCard({
    super.key,
    required this.level,
    required this.xp,
    required this.xpMax,
    required this.streakDays,
    required this.stats,
  });

  final int level;
  final int xp;
  final int xpMax;
  final int streakDays;
  final Map<String, int> stats;

  @override
  Widget build(BuildContext context) {
    final pct = (xp / (xpMax <= 0 ? 1000 : xpMax)).clamp(0.0, 1.0);
    return BentoCard(
      accent: ChronosColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Evoluzione Personaggio', style: ChronosText.serif(16)),
              const Spacer(),
              ChronosPill(
                label: 'LVL $level',
                icon: Icons.shield_outlined,
                color: ChronosColors.gold,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 7,
              backgroundColor: ChronosColors.surfaceHighest,
              valueColor: const AlwaysStoppedAnimation(ChronosColors.primary),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('$xp / $xpMax XP', style: ChronosText.mono(11.5, color: ChronosColors.primaryLight)),
              const Spacer(),
              Text('Serie: $streakDays gg', style: ChronosText.mono(11.5, color: ChronosColors.gold)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: stats.entries.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: ChronosColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ChronosColors.ghostBorder(0.1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(e.key, style: ChronosText.sans(11, weight: FontWeight.w700, color: ChronosColors.textMuted)),
                    const SizedBox(width: 6),
                    Text('${e.value}', style: ChronosText.mono(12.5, color: ChronosColors.text)),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class LifeBalanceCard extends StatelessWidget {
  const LifeBalanceCard({super.key, required this.stats});
  final Map<String, int> stats;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Equilibrio Statistiche', style: ChronosText.serif(16)),
          const SizedBox(height: 8),
          SizedBox(
            height: 165,
            width: double.infinity,
            child: CustomPaint(painter: _RadarPainter(stats)),
          ),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter(this.stats);
  final Map<String, int> stats;

  @override
  void paint(Canvas canvas, Size size) {
    const keys = ['FOR', 'RES', 'DIS', 'INT', 'CUL'];
    final center = Offset(size.width / 2, size.height / 2 + 4);
    final maxR = math.min(size.width, size.height) * 0.36;

    // Griglia pentagonale
    for (var ring = 1; ring <= 3; ring++) {
      final r = maxR * (ring / 3);
      final p = Path();
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / 5);
        final pt = Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
        if (i == 0) {
          p.moveTo(pt.dx, pt.dy);
        } else {
          p.lineTo(pt.dx, pt.dy);
        }
      }
      p.close();
      canvas.drawPath(
        p,
        Paint()
          ..color = ChronosColors.ghostBorder(0.14)
          ..style = PaintingStyle.stroke,
      );
    }

    // Poligono valori
    final valPath = Path();
    for (var i = 0; i < 5; i++) {
      final val = ((stats[keys[i]] ?? 10) / 50.0).clamp(0.18, 1.0);
      final a = -math.pi / 2 + i * (2 * math.pi / 5);
      final pt = Offset(center.dx + math.cos(a) * maxR * val, center.dy + math.sin(a) * maxR * val);
      if (i == 0) {
        valPath.moveTo(pt.dx, pt.dy);
      } else {
        valPath.lineTo(pt.dx, pt.dy);
      }

      final lblPt = Offset(center.dx + math.cos(a) * (maxR + 18), center.dy + math.sin(a) * (maxR + 14));
      final tp = TextPainter(
        text: TextSpan(
          text: keys[i],
          style: ChronosText.mono(10.5, color: ChronosColors.textSecondary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, lblPt - Offset(tp.width / 2, tp.height / 2));
    }
    valPath.close();
    canvas.drawPath(valPath, Paint()..color = ChronosColors.primary.withValues(alpha: 0.25));
    canvas.drawPath(
      valPath,
      Paint()
        ..color = ChronosColors.primaryLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.stats != stats;
}

class ConsistencyHeatmapCard extends StatelessWidget {
  const ConsistencyHeatmapCard({super.key, required this.activityByIso});
  final Map<String, int> activityByIso;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final cells = <int>[];
    for (var i = 34; i >= 0; i--) {
      final d = DateTime(today.year, today.month, today.day - i);
      final iso = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      cells.add(activityByIso[iso] ?? 0);
    }

    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Costanza (35 giorni)', style: ChronosText.serif(16)),
              const Spacer(),
              Text(
                '${cells.where((c) => c > 0).length} giorni attivi',
                style: ChronosText.mono(11.5, color: ChronosColors.teal),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.5,
            ),
            itemBuilder: (_, idx) {
              final count = cells[idx];
              final color = count == 0
                  ? ChronosColors.surfaceHigh
                  : count == 1
                      ? ChronosColors.teal.withValues(alpha: 0.35)
                      : count == 2
                          ? ChronosColors.teal.withValues(alpha: 0.65)
                          : ChronosColors.teal;
              return Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(5),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 5. SCULPTED 11-MUSCLE ANATOMY VIEW (Anteriore + Posteriore + Cardio)
// =============================================================================
class MuscleAnatomyView extends StatelessWidget {
  const MuscleAnatomyView({
    super.key,
    required this.activeMuscles,
    this.onMuscleTap,
  });

  final Set<String> activeMuscles;
  final ValueChanged<String>? onMuscleTap;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      accent: const Color(0xFF60A5FA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Mappa Muscolare Settimanale', style: ChronosText.serif(16)),
              const Spacer(),
              Text(
                '${activeMuscles.length}/${kMuscleGroups.length}',
                style: ChronosText.mono(12.5, color: const Color(0xFF60A5FA)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 220,
            width: double.infinity,
            child: CustomPaint(painter: _SculptedAnatomyPainter(activeMuscles)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: kMuscleGroups.map((m) {
              final hit = activeMuscles.contains(m.id);
              return ChronosPill(
                label: m.label,
                color: hit ? const Color(0xFF60A5FA) : ChronosColors.textMuted,
                filled: hit,
                onTap: onMuscleTap == null ? null : () => onMuscleTap!(m.id),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SculptedAnatomyPainter extends CustomPainter {
  const _SculptedAnatomyPainter(this.active);
  final Set<String> active;

  void _drawZone(Canvas c, Rect r, String id, {double radius = 8}) {
    final hit = active.contains(id);
    final fill = Paint()
      ..color = hit
          ? const Color(0xFF60A5FA).withValues(alpha: 0.72)
          : ChronosColors.surfaceHighest.withValues(alpha: 0.55);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), fill);
    if (hit) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(radius)),
        Paint()
          ..color = ChronosColors.teal.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  void _drawFigure(Canvas canvas, double cx, double h, bool isFront) {
    final outline = Paint()
      ..color = ChronosColors.ghostBorder(0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // Testa
    canvas.drawCircle(Offset(cx, 20), 12, outline);
    // Etichetta
    final tp = TextPainter(
      text: TextSpan(
        text: isFront ? 'ANTERIORE' : 'POSTERIORE',
        style: ChronosText.mono(9.5, color: ChronosColors.textMuted),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, h - 14));

    if (isFront) {
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 26, 48), width: 14, height: 14), 'shoulders', radius: 7);
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 26, 48), width: 14, height: 14), 'shoulders', radius: 7);
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx, 54), width: 34, height: 22), 'chest');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 28, 72), width: 11, height: 26), 'biceps');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 28, 72), width: 11, height: 26), 'biceps');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx, 84), width: 26, height: 30), 'abs');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 12, 130), width: 16, height: 42), 'quads');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 12, 130), width: 16, height: 42), 'quads');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 12, 174), width: 11, height: 32), 'calves');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 12, 174), width: 11, height: 32), 'calves');
    } else {
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 26, 48), width: 14, height: 14), 'shoulders', radius: 7);
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 26, 48), width: 14, height: 14), 'shoulders', radius: 7);
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx, 58), width: 36, height: 30), 'back');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 28, 72), width: 11, height: 26), 'triceps');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 28, 72), width: 11, height: 26), 'triceps');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx, 84), width: 24, height: 18), 'lower_back');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx, 104), width: 34, height: 20), 'glutes', radius: 10);
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 12, 136), width: 15, height: 36), 'hamstrings');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 12, 136), width: 15, height: 36), 'hamstrings');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx - 12, 174), width: 11, height: 32), 'calves');
      _drawZone(canvas, Rect.fromCenter(center: Offset(cx + 12, 174), width: 11, height: 32), 'calves');
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _drawFigure(canvas, size.width * 0.28, size.height, true);
    _drawFigure(canvas, size.width * 0.72, size.height, false);

    // Anello Cardio centrale
    if (active.contains('cardio')) {
      final center = Offset(size.width * 0.5, 42);
      canvas.drawCircle(center, 16, Paint()..color = ChronosColors.rose.withValues(alpha: 0.22));
      canvas.drawCircle(
        center,
        16,
        Paint()
          ..color = ChronosColors.rose
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SculptedAnatomyPainter old) => old.active != active;
}

// =============================================================================
// 6. HEART RATE AREA CHART (Giorno / Settimana / Mese)
// =============================================================================
class HeartRateAreaChart extends StatelessWidget {
  const HeartRateAreaChart({
    super.key,
    required this.period,
    required this.onPeriodChanged,
    required this.samples,
    required this.liveBpm,
    required this.restingBpm,
  });

  final String period; // 'day' | 'week' | 'month'
  final ValueChanged<String> onPeriodChanged;
  final List<double> samples;
  final int liveBpm;
  final int restingBpm;

  @override
  Widget build(BuildContext context) {
    final hasData = samples.isNotEmpty;
    final minVal = hasData ? samples.reduce(math.min).round() : 0;
    final maxVal = hasData ? samples.reduce(math.max).round() : 0;

    return BentoCard(
      accent: ChronosColors.rose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Battito Cardiaco', style: ChronosText.serif(16)),
                    const SizedBox(height: 2),
                    Text(
                      liveBpm > 0
                          ? '$liveBpm bpm ora · Riposo ${restingBpm > 0 ? "$restingBpm bpm" : "—"}'
                          : 'Nessuna lettura · Sincronizza Watch Ultra 2',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ChronosText.mono(11.5, color: ChronosColors.rose),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: ChronosColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _seg('day', 'G'),
                    _seg('week', 'S'),
                    _seg('month', 'M'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!hasData)
            Container(
              height: 112,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ChronosColors.surfaceLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ChronosColors.ghostBorder(0.08)),
              ),
              child: Text(
                'Collega Samsung Health Connect per il grafico ${period == 'day' ? 'giornaliero' : period == 'week' ? 'settimanale' : 'mensile'}',
                textAlign: TextAlign.center,
                style: ChronosText.sans(12, color: ChronosColors.textMuted),
              ),
            )
          else ...[
            SizedBox(
              height: 120,
              width: double.infinity,
              child: CustomPaint(painter: _HrAreaPainter(samples)),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Min: $minVal bpm', style: ChronosText.mono(11, color: ChronosColors.textMuted)),
                Text('Max: $maxVal bpm', style: ChronosText.mono(11, color: ChronosColors.rose)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _seg(String id, String label) {
    final active = period == id;
    return GestureDetector(
      onTap: () => onPeriodChanged(id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? ChronosColors.rose : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: ChronosText.mono(
            11.5,
            color: active ? ChronosColors.bgLowest : ChronosColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _HrAreaPainter extends CustomPainter {
  const _HrAreaPainter(this.samples);
  final List<double> samples;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;
    final minV = math.max(35.0, samples.reduce(math.min) - 8);
    final maxV = math.max(minV + 10, samples.reduce(math.max) + 8);
    final stepX = samples.length == 1 ? size.width : size.width / (samples.length - 1);

    final pts = <Offset>[];
    for (var i = 0; i < samples.length; i++) {
      final norm = ((samples[i] - minV) / (maxV - minV)).clamp(0.0, 1.0);
      pts.add(Offset(i * stepX, size.height - norm * (size.height - 12) - 6));
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final mid = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      line.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    line.lineTo(pts.last.dx, pts.last.dy);

    final area = Path.from(line)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ChronosColors.rose.withValues(alpha: 0.34),
            ChronosColors.rose.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = ChronosColors.rose
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant _HrAreaPainter old) => old.samples != samples;
}
