import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// Mappa l'artwork dark-AMOLED per ciascun modulo e stagione.
String dioramaAssetFor(String section, {String season = 'winter', bool unified = false}) {
  if (unified) return 'assets/backgrounds/home_sky.jpg';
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
    case 'finances':
      return 'assets/backgrounds/finances_treasure_planet.jpg';
    case 'profile':
      return 'assets/backgrounds/profile_sanctuary.jpg';
    default:
      return 'assets/backgrounds/home_sky.jpg';
  }
}

/// Fascia oraria reale per il lighting atmosferico di Home e Agenda.
String currentTimeOfDayLabel() {
  final h = DateTime.now().hour;
  if (h >= 5 && h < 9) return 'Alba';
  if (h >= 9 && h < 17) return 'Giorno';
  if (h >= 17 && h < 20) return 'Tramonto';
  return 'Notte';
}

Color _timeOfDayTint() {
  final h = DateTime.now().hour;
  if (h >= 5 && h < 9) return const Color(0xFFFFB27D).withValues(alpha: 0.14);
  if (h >= 9 && h < 17) return const Color(0xFF7DD3FC).withValues(alpha: 0.08);
  if (h >= 17 && h < 20) return const Color(0xFFF97316).withValues(alpha: 0.16);
  return const Color(0xFF1E1B4B).withValues(alpha: 0.24);
}

/// Intestazione elastica Living Diorama (`SliverAppBar`) di Chronos v2.0:
/// - Artwork dark-AMOLED full-bleed con dissolvenza morbida verso `#0E1226`
/// - Particelle e nodi interattivi a 60fps (`CustomPainter`) + fuochi d'artificio al 100%
/// - Rispetta sempre `right: 58` per lasciare spazio all'avatar Profilo in alto a destra.
class DioramaSliverAppBar extends StatefulWidget {
  const DioramaSliverAppBar({
    super.key,
    required this.section,
    required this.title,
    this.subtitle = '',
    this.season = 'winter',
    this.unifiedTheme = false,
    this.progress = 0.0,
    this.particlesEnabled = true,
    this.hotspotLabel,
    this.onHotspotTap,
    this.bottomChips,
    this.actions,
  });

  final String section;
  final String title;
  final String subtitle;
  final String season;
  final bool unifiedTheme;
  final double progress; // 0.0..1.0 (>= 1.0 attiva celebrazione 100%)
  final bool particlesEnabled;
  final String? hotspotLabel;
  final VoidCallback? onHotspotTap;
  final Widget? bottomChips;
  final List<Widget>? actions;

  @override
  State<DioramaSliverAppBar> createState() => _DioramaSliverAppBarState();
}

class _DioramaSliverAppBarState extends State<DioramaSliverAppBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Offset? _burstOrigin;
  double _burstAt = -10.0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    if (widget.particlesEnabled) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant DioramaSliverAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.particlesEnabled && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.particlesEnabled && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _triggerBurst(Offset localPosition) {
    HapticFeedback.lightImpact();
    setState(() {
      _burstOrigin = localPosition;
      _burstAt = _ctrl.value;
    });
    widget.onHotspotTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isTablet = width >= 840;
    final expandedH = isTablet ? 236.0 : 206.0;
    final accent = ChronosColors.accentFor(widget.section);
    final asset = dioramaAssetFor(
      widget.section,
      season: widget.season,
      unified: widget.unifiedTheme,
    );
    final showTod = widget.section == 'home' || widget.section == 'calendar';

    return SliverAppBar(
      expandedHeight: expandedH,
      pinned: true,
      stretch: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: ChronosColors.bg,
      automaticallyImplyLeading: false,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.blurBackground,
        ],
        background: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapDown: (d) => _triggerBurst(d.localPosition),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Artwork panoramica con crossfade fluido (es. cambio stagione)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                child: Image.asset(
                  asset,
                  key: ValueKey(asset),
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent.withValues(alpha: 0.30),
                          ChronosColors.bgLowest,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Lighting dinamico per fascia oraria (Home / Agenda) o stato Studio
              if (showTod)
                DecoratedBox(
                  decoration: BoxDecoration(color: _timeOfDayTint()),
                ),
              if (widget.section == 'study')
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: ChronosColors.gold
                        .withValues(alpha: (0.04 + widget.progress.clamp(0, 1) * 0.14)),
                  ),
                ),

              // 3. Gradiente vellutato che fonde il diorama nella griglia Bento
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.45, 0.85, 1.0],
                    colors: [
                      ChronosColors.bgLowest.withValues(alpha: 0.42),
                      ChronosColors.bg.withValues(alpha: 0.25),
                      ChronosColors.bg.withValues(alpha: 0.86),
                      ChronosColors.bg,
                    ],
                  ),
                ),
              ),

              // 4. Particelle vive + ripple click + celebrazione 100%
              if (widget.particlesEnabled)
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (_, __) => CustomPaint(
                      painter: _DioramaEffectsPainter(
                        t: _ctrl.value,
                        accent: accent,
                        section: widget.section,
                        progress: widget.progress.clamp(0.0, 1.0),
                        burstOrigin: _burstOrigin,
                        burstAt: _burstAt,
                      ),
                    ),
                  ),
                ),

              // 5. Titolo editoriale, sottotitolo e chip rapidi (margine destro 58 per avatar Profilo)
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 66, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (widget.hotspotLabel != null)
                            GestureDetector(
                              onTap: () => _triggerBurst(Offset(width * 0.5, expandedH * 0.4)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: ChronosColors.bgLowest.withValues(alpha: 0.62),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: accent.withValues(alpha: 0.40)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded, size: 12, color: accent),
                                    const SizedBox(width: 5),
                                    Text(
                                      widget.hotspotLabel!,
                                      style: ChronosText.sans(11, weight: FontWeight.w600, color: accent),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (widget.actions != null) ...widget.actions!,
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ChronosText.serif(isTablet ? 30 : 25, weight: FontWeight.w700),
                      ),
                      if (widget.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChronosText.sans(13, color: ChronosColors.textSecondary),
                        ),
                      ],
                      if (widget.bottomChips != null) ...[
                        const SizedBox(height: 10),
                        widget.bottomChips!,
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DioramaEffectsPainter extends CustomPainter {
  const _DioramaEffectsPainter({
    required this.t,
    required this.accent,
    required this.section,
    required this.progress,
    this.burstOrigin,
    required this.burstAt,
  });

  final double t;
  final Color accent;
  final String section;
  final double progress;
  final Offset? burstOrigin;
  final double burstAt;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.fill;
    final count = progress >= 1.0 ? 28 : 16;

    // Particelle ambientali lente e calme (60fps)
    for (var i = 0; i < count; i++) {
      final seed = i * 1.6180339;
      final phase = (t + (seed % 1.0)) % 1.0;
      final x = ((math.sin(seed * 7.3 + t * math.pi * 2) * 0.5 + 0.5) * size.width)
          .clamp(8.0, size.width - 8.0);
      final y = section == 'calendar'
          ? phase * size.height // fiocchi/petali che scendono dolcemente
          : (1.0 - phase) * size.height; // scintille/lucciole/lanterne che salgono
      final radius = 1.4 + (i % 3) * 1.0;
      final alpha = math.sin(phase * math.pi) * (progress >= 1.0 ? 0.85 : 0.48);
      final col = (progress >= 1.0 && i.isEven) ? ChronosColors.gold : accent;
      p.color = col.withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), radius, p);
    }

    // Fuochi / anelli dorati quando la giornata/modulo raggiunge il 100%
    if (progress >= 1.0) {
      final pulse = (math.sin(t * math.pi * 4) * 0.5 + 0.5);
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = ChronosColors.gold.withValues(alpha: 0.16 + pulse * 0.18);
      canvas.drawCircle(
        Offset(size.width * 0.78, size.height * 0.34),
        18 + pulse * 26,
        ringPaint,
      );
    }

    // Onda/scintilla al tocco sul diorama
    if (burstOrigin != null) {
      var age = t - burstAt;
      if (age < 0) age += 1.0;
      if (age >= 0 && age < 0.16) {
        final norm = age / 0.16;
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * (1.0 - norm)
          ..color = accent.withValues(alpha: (1.0 - norm) * 0.75);
        canvas.drawCircle(burstOrigin!, 8 + norm * 52, ring);
        for (var k = 0; k < 6; k++) {
          final ang = k * math.pi / 3 + norm * 0.6;
          final pt = burstOrigin! + Offset(math.cos(ang), math.sin(ang)) * (12 + norm * 36);
          p.color = ChronosColors.gold.withValues(alpha: (1.0 - norm) * 0.8);
          canvas.drawCircle(pt, 2.2 * (1.0 - norm), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DioramaEffectsPainter old) =>
      old.t != t ||
      old.progress != progress ||
      old.burstOrigin != burstOrigin ||
      old.accent != accent;
}

/// Sfondo ambientale statico+gradiente usato da Onboarding.
class BackdropImageLayer extends StatelessWidget {
  const BackdropImageLayer({super.key, required this.asset, required this.child});
  final String asset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          asset,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const ColoredBox(color: ChronosColors.bg),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                ChronosColors.bgLowest.withValues(alpha: 0.72),
                ChronosColors.bg.withValues(alpha: 0.94),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}
