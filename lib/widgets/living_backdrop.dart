import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/chronos_store.dart';

/// Sfondo vivo a tutto schermo che cambia mondo per ogni sezione,
/// reagisce ai progressi (es. Oggi e Biblioteca Arcana) e disegna particelle 60fps.
class LivingBackdrop extends StatefulWidget {
  const LivingBackdrop({
    super.key,
    required this.section,
    required this.store,
  });

  final String section;
  final ChronosStore store;

  @override
  State<LivingBackdrop> createState() => _LivingBackdropState();
}

class _LivingBackdropState extends State<LivingBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String? _assetFor(String section, String season) {
    if (widget.store.unifiedTheme) return 'assets/backgrounds/home_sky.jpg';
    switch (section) {
      case 'home':
        return 'assets/backgrounds/home_sky.jpg';
      case 'calendar':
        switch (season) {
          case 'spring':
            return 'assets/backgrounds/cal_spring.jpg';
          case 'summer':
            return 'assets/backgrounds/cal_summer.jpg';
          case 'autumn':
            return 'assets/backgrounds/cal_autumn.jpg';
          default:
            return 'assets/backgrounds/cal_winter.jpg';
        }
      case 'gym':
        return 'assets/backgrounds/gym_sololeveling.jpg';
      case 'study':
        return 'assets/backgrounds/study_library.jpg';
      case 'atlas':
        return 'assets/backgrounds/atlas_pirates.jpg';
      case 'work':
        return 'assets/backgrounds/work_jarvis.jpg';
      case 'health':
        return 'assets/backgrounds/health_pandora.jpg';
      default:
        return null; // finances & profile usano scene vettoriali dedicate
    }
  }

  double _homeCompletionRatio() {
    final evs = widget.store.todayEvents;
    if (evs.isEmpty) return 0.35;
    final done = evs.where((e) => e.done).length;
    return (done / evs.length).clamp(0.0, 1.0);
  }

  int _studyStage() {
    final ss = widget.store.studySessions;
    if (ss.isEmpty) return 0;
    final done = ss.where((s) => s.done).length;
    if (done == 0) return 0;
    if (done < ss.length) return 1;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final section = widget.section;
    final asset = _assetFor(section, store.currentSeason);
    final particlesOn = store.subWidgets['livingParticles'] != false;
    final homeRatio = _homeCompletionRatio();
    final studyStage = _studyStage();

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: ChronosColors.bg),
          if (asset != null)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 550),
              child: Image.asset(
                asset,
                key: ValueKey(asset),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            )
          else if (section == 'finances' && !store.unifiedTheme)
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => CustomPaint(
                painter: _TreasurePlanetScenePainter(_ctrl.value),
                size: Size.infinite,
              ),
            )
          else
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => CustomPaint(
                painter: _ProfileSanctuaryPainter(_ctrl.value),
                size: Size.infinite,
              ),
            ),

          // Scrim leggibilità + illuminazione reattiva
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ChronosColors.bg.withValues(
                    alpha: section == 'home'
                        ? (0.58 - homeRatio * 0.20)
                        : (section == 'study'
                            ? (0.68 - studyStage * 0.14)
                            : 0.48),
                  ),
                  ChronosColors.bg.withValues(alpha: 0.72),
                  ChronosColors.bgDeep.withValues(alpha: 0.94),
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),

          // Bagliore dinamico reattivo per Oggi e Biblioteca Arcana
          if (section == 'home' && homeRatio > 0.25)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.75),
                    radius: 1.05,
                    colors: [
                      ChronosColors.accent.withValues(alpha: 0.20 * homeRatio),
                      ChronosColors.star.withValues(alpha: 0.10 * homeRatio),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          if (section == 'study' && studyStage > 0)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.55),
                    radius: 1.15,
                    colors: [
                      ChronosColors.star.withValues(alpha: studyStage == 2 ? 0.26 : 0.15),
                      const Color(0xFFFF8A3D).withValues(alpha: studyStage == 2 ? 0.12 : 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

          // Overlay J.A.R.V.I.S. (Lavoro PT)
          if (section == 'work' && !store.unifiedTheme)
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => CustomPaint(
                painter: _JarvisGridOverlayPainter(_ctrl.value),
                size: Size.infinite,
              ),
            ),

          // Particelle 60fps specifiche del mondo
          if (particlesOn)
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => CustomPaint(
                painter: _LivingParticlesPainter(
                  t: _ctrl.value,
                  section: store.unifiedTheme ? 'home' : section,
                  season: store.currentSeason,
                  studyStage: studyStage,
                ),
                size: Size.infinite,
              ),
            ),
        ],
      ),
    );
  }
}

/// Scena Disney "Il Pianeta del Tesoro":
/// Tutti e 4 gli elementi (Spazioporto Montressor, Pianeta meccanico dorato,
/// Jim Hawkins su Solar Surfer e Galeone RLS Legacy) posizionati in coordinate
/// relative a `size` così sono sempre visibili sia su S26 Ultra sia su Tab S10 Ultra.
class _TreasurePlanetScenePainter extends CustomPainter {
  const _TreasurePlanetScenePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Nebulosa profonda blu/oro/viola
    final bgRect = Offset.zero & size;
    canvas.drawRect(
      bgRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF040919), Color(0xFF0B1535), Color(0xFF1A1530), Color(0xFF070B18)],
        ).createShader(bgRect),
    );

    canvas.drawCircle(
      Offset(w * 0.52, h * 0.25),
      w * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFC23A).withValues(alpha: 0.22),
            const Color(0xFF38BDF8).withValues(alpha: 0.12),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(w * 0.52, h * 0.25), radius: w * 0.55)),
    );

    // Stelle statiche
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.65);
    for (var i = 0; i < 42; i++) {
      final sx = ((i * 197.3) % 100) / 100 * w;
      final sy = ((i * 89.7) % 72) / 100 * h;
      final twinkle = 0.4 + 0.6 * math.sin(t * math.pi * 4 + i);
      canvas.drawCircle(Offset(sx, sy), (i % 3 == 0 ? 1.5 : 0.9), starPaint..color = Colors.white.withValues(alpha: 0.25 + 0.55 * twinkle));
    }

    // 2. Spazioporto Montressor a mezzaluna (in alto a sinistra, sempre in frame)
    final mpCenter = Offset(w * 0.20, h * 0.17);
    final mpR = math.min(w, h) * 0.115;
    canvas.save();
    canvas.translate(mpCenter.dx, mpCenter.dy);
    canvas.rotate(-0.35);
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: mpR)),
      Path()..addOval(Rect.fromCircle(center: Offset(mpR * 0.38, -mpR * 0.12), radius: mpR * 0.88)),
    );
    canvas.drawPath(
      crescent,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6B84A8), Color(0xFF283A5E)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: mpR)),
    );
    // Luci del porto sulla mezzaluna
    final portLight = Paint()..color = const Color(0xFFFFD873).withValues(alpha: 0.85);
    for (var i = -3; i <= 3; i++) {
      canvas.drawCircle(Offset(-mpR * 0.62, i * mpR * 0.18), 1.6, portLight);
    }
    canvas.restore();

    // 3. Il Pianeta del Tesoro meccanico dorato (centro-destra in alto)
    final tpCenter = Offset(w * 0.56, h * 0.22);
    final tpR = math.min(w, h) * 0.145;
    // Alone dorato
    canvas.drawCircle(
      tpCenter,
      tpR * 1.65,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFC23A).withValues(alpha: 0.28), Colors.transparent],
        ).createShader(Rect.fromCircle(center: tpCenter, radius: tpR * 1.65)),
    );
    // Sfera dorata
    canvas.drawCircle(
      tpCenter,
      tpR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Color(0xFFFFE58F), Color(0xFFD69A2D), Color(0xFF6E4713)],
        ).createShader(Rect.fromCircle(center: tpCenter, radius: tpR)),
    );
    // Solchi meccanici / mappe olografiche sul pianeta
    final linePaint = Paint()
      ..color = const Color(0xFF2B1B08).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawArc(Rect.fromCircle(center: tpCenter, radius: tpR * 0.72), 0.2, 2.5, false, linePaint);
    canvas.drawArc(Rect.fromCircle(center: tpCenter, radius: tpR * 0.45), 3.1, 2.8, false, linePaint);
    final glowLine = Paint()
      ..color = const Color(0xFF4AF2EA).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(tpCenter, tpR * 0.24, glowLine);
    // Anello orbitale inclinato rotante
    canvas.save();
    canvas.translate(tpCenter.dx, tpCenter.dy);
    canvas.rotate(-0.28);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: tpR * 2.8, height: tpR * 0.62),
      Paint()
        ..color = const Color(0xFFFFD466).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.restore();

    // 4. Scia luminosa + Jim Hawkins sul Solar Surfer (basso-sinistra verso il centro)
    final surferShift = math.sin(t * math.pi * 2) * 8;
    final surferPos = Offset(w * 0.30, h * 0.36 + surferShift);
    final wake = Path()
      ..moveTo(w * 0.05, h * 0.44)
      ..quadraticBezierTo(w * 0.18, h * 0.41, surferPos.dx, surferPos.dy);
    canvas.drawPath(
      wake,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, const Color(0xFF22D3EE).withValues(alpha: 0.78), const Color(0xFFFFE58F)],
        ).createShader(Rect.fromLTWH(0, h * 0.32, w * 0.36, h * 0.16))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    // Vela solare triangolare + silhouette surfista
    final sail = Path()
      ..moveTo(surferPos.dx - 10, surferPos.dy + 2)
      ..lineTo(surferPos.dx + 14, surferPos.dy - 14)
      ..lineTo(surferPos.dx + 6, surferPos.dy + 5)
      ..close();
    canvas.drawPath(sail, Paint()..color = const Color(0xFFFFC23A).withValues(alpha: 0.90));
    canvas.drawLine(
      Offset(surferPos.dx - 14, surferPos.dy + 4),
      Offset(surferPos.dx + 12, surferPos.dy + 1),
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // 5. Galeone spaziale RLS Legacy (destra-centro, vele solari luminose)
    final shipShift = math.cos(t * math.pi * 2) * 6;
    final shipPos = Offset(w * 0.79, h * 0.34 + shipShift);
    // Scafo in legno scuro
    final hull = Path()
      ..moveTo(shipPos.dx - 28, shipPos.dy + 2)
      ..lineTo(shipPos.dx + 28, shipPos.dy - 2)
      ..lineTo(shipPos.dx + 18, shipPos.dy + 14)
      ..lineTo(shipPos.dx - 20, shipPos.dy + 14)
      ..close();
    canvas.drawPath(hull, Paint()..color = const Color(0xFF4A2E1B));
    canvas.drawPath(
      hull,
      Paint()
        ..color = const Color(0xFFFFC23A).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    // Vele solari dorate translúcide
    for (final dx in [-12.0, 2.0, 14.0]) {
      final hSail = dx == 2.0 ? 28.0 : 21.0;
      final sPath = Path()
        ..moveTo(shipPos.dx + dx, shipPos.dy - hSail)
        ..quadraticBezierTo(shipPos.dx + dx + 11, shipPos.dy - hSail * 0.5, shipPos.dx + dx, shipPos.dy)
        ..close();
      canvas.drawPath(
        sPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFFE58F).withValues(alpha: 0.85),
              const Color(0xFF38BDF8).withValues(alpha: 0.45),
            ],
          ).createShader(Rect.fromLTWH(shipPos.dx + dx - 4, shipPos.dy - hSail, 18, hSail)),
      );
    }
    // Propulsori posteriori blu
    canvas.drawCircle(
      Offset(shipPos.dx + 26, shipPos.dy + 6),
      5,
      Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(_TreasurePlanetScenePainter old) => old.t != t;
}

/// Santuario Ossidiana & Oro Champagne per il Profilo.
class _ProfileSanctuaryPainter extends CustomPainter {
  const _ProfileSanctuaryPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A0C16), Color(0xFF14111E), Color(0xFF060810)],
        ).createShader(rect),
    );

    final c = Offset(size.width * 0.5, size.height * 0.22);
    final r = math.min(size.width, size.height) * 0.36;
    canvas.drawCircle(
      c,
      r * 1.4,
      Paint()
        ..shader = RadialGradient(
          colors: [ChronosColors.champagne.withValues(alpha: 0.14), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.4)),
    );
    final ringPaint = Paint()
      ..color = ChronosColors.champagne.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(c, r, ringPaint);
    canvas.drawCircle(c, r * 0.72, ringPaint..color = ChronosColors.champagne.withValues(alpha: 0.12));

    // Punto orbitale lento
    final a = t * math.pi * 2;
    canvas.drawCircle(
      Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r),
      3,
      Paint()..color = ChronosColors.champagne.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(_ProfileSanctuaryPainter old) => old.t != t;
}

class _JarvisGridOverlayPainter extends CustomPainter {
  const _JarvisGridOverlayPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ChronosColors.cyan.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    const step = 44.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    final c = Offset(size.width * 0.84, size.height * 0.18);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * math.pi * 2);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 66),
      0,
      4.4,
      false,
      Paint()
        ..color = ChronosColors.cyan.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JarvisGridOverlayPainter old) => old.t != t;
}

class _LivingParticlesPainter extends CustomPainter {
  const _LivingParticlesPainter({
    required this.t,
    required this.section,
    required this.season,
    required this.studyStage,
  });

  final double t;
  final String section;
  final String season;
  final int studyStage;

  @override
  void paint(Canvas canvas, Size size) {
    final count = section == 'study' && studyStage > 0 ? 22 : 18;
    for (var i = 0; i < count; i++) {
      final seed = i * 37.13;
      final baseX = ((seed * 19.7) % 100) / 100;
      final baseY = ((seed * 11.3) % 100) / 100;
      final speed = 0.45 + (i % 4) * 0.18;

      double x;
      double y;
      Color col;
      double r = 1.8 + (i % 3) * 0.9;

      if (section == 'calendar' && season == 'winter') {
        // Neve che scende
        y = ((baseY + t * speed) % 1.0) * size.height;
        x = (baseX * size.width) + math.sin(t * math.pi * 4 + i) * 18;
        col = Colors.white.withValues(alpha: 0.55);
      } else if (section == 'calendar' && season == 'spring') {
        // Petali rosa
        y = ((baseY + t * speed * 0.7) % 1.0) * size.height;
        x = ((baseX + t * 0.25) % 1.0) * size.width;
        col = const Color(0xFFF9A8D4).withValues(alpha: 0.62);
        r = 2.6;
      } else if (section == 'calendar' && season == 'autumn') {
        // Foglie ambrate
        y = ((baseY + t * speed * 0.8) % 1.0) * size.height;
        x = (baseX * size.width) + math.cos(t * math.pi * 3 + i) * 24;
        col = const Color(0xFFFB923C).withValues(alpha: 0.62);
        r = 2.8;
      } else if (section == 'gym') {
        // Scintille blu/viola Solo Leveling che salgono
        y = ((1.0 - ((baseY + t * speed) % 1.0))) * size.height;
        x = (baseX * size.width) + math.sin(t * math.pi * 6 + i) * 12;
        col = (i.isEven ? const Color(0xFF38BDF8) : const Color(0xFFA855F7))
            .withValues(alpha: 0.58);
      } else if (section == 'study') {
        // Candele / scintille dorate fluttuanti
        y = (baseY * size.height * 0.7) + math.sin(t * math.pi * 4 + i) * 14;
        x = baseX * size.width;
        col = ChronosColors.star.withValues(alpha: studyStage == 0 ? 0.28 : 0.68);
        if (studyStage >= 1 && i < 7) {
          // Fiammella candela fluttuante nella Biblioteca Arcana
          canvas.drawRect(
            Rect.fromCenter(center: Offset(x, y + 7), width: 3.5, height: 11),
            Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.48),
          );
        }
      } else if (section == 'health') {
        // Semi bioluminescenti di Pandora
        y = ((1.0 - ((baseY + t * speed * 0.5) % 1.0))) * size.height;
        x = (baseX * size.width) + math.sin(t * math.pi * 2 + i) * 22;
        col = (i.isEven ? ChronosColors.cyan : ChronosColors.emerald).withValues(alpha: 0.58);
      } else if (section == 'atlas' || section == 'finances') {
        // Polvere d'oro / braci marine
        y = ((1.0 - ((baseY + t * speed * 0.55) % 1.0))) * size.height;
        x = (baseX * size.width) + math.cos(t * math.pi * 3 + i) * 16;
        col = ChronosColors.star.withValues(alpha: 0.50);
      } else if (section == 'work') {
        y = ((baseY + t * speed * 0.4) % 1.0) * size.height;
        x = baseX * size.width;
        col = ChronosColors.cyan.withValues(alpha: 0.36);
      } else {
        // Cielo stellato / petali Re:Zero di Oggi
        y = ((1.0 - ((baseY + t * speed * 0.45) % 1.0))) * size.height;
        x = (baseX * size.width) + math.sin(t * math.pi * 3 + i) * 14;
        col = (i % 3 == 0 ? ChronosColors.star : ChronosColors.accent).withValues(alpha: 0.52);
      }

      canvas.drawCircle(Offset(x, y), r, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(_LivingParticlesPainter old) =>
      old.t != t || old.section != section || old.season != season || old.studyStage != studyStage;
}
