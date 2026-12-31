import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Card glass stile Atlas (#0F1529 traslucido con bordo sottile).
class ChronosGlass extends StatelessWidget {
  const ChronosGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.borderColor,
    this.tintColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  final Color? tintColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: (tintColor ?? ChronosColors.surface).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor ?? ChronosColors.stroke),
          ),
          child: child,
        ),
      ),
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: box,
      ),
    );
  }
}

/// Card Solo Leveling (Palestra): bordo azzurro/viola con bagliore monarch.
class MonarchCard extends StatelessWidget {
  const MonarchCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.highlight = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF0A1228).withValues(alpha: 0.90),
            const Color(0xFF101936).withValues(alpha: 0.84),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlight
              ? const Color(0xFF38BDF8).withValues(alpha: 0.65)
              : const Color(0xFF38BDF8).withValues(alpha: 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF38BDF8).withValues(alpha: highlight ? 0.18 : 0.08),
            blurRadius: 18,
            spreadRadius: -4,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Card Biblioteca Arcana (Studio): calda ambra & vetro scuro.
class ArcaneCard extends StatelessWidget {
  const ArcaneCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.lit = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF151226).withValues(alpha: 0.86),
            const Color(0xFF1F1622).withValues(alpha: 0.80),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: ChronosColors.star.withValues(alpha: lit ? 0.55 : 0.22),
        ),
        boxShadow: lit
            ? [
                BoxShadow(
                  color: ChronosColors.star.withValues(alpha: 0.14),
                  blurRadius: 20,
                  spreadRadius: -4,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

class _ChamferClipper extends CustomClipper<Path> {
  const _ChamferClipper(this.cut);
  final double cut;

  @override
  Path getClip(Size s) {
    final c = cut.clamp(0.0, s.shortestSide * 0.25);
    return Path()
      ..moveTo(c, 0)
      ..lineTo(s.width - c, 0)
      ..lineTo(s.width, c)
      ..lineTo(s.width, s.height - c)
      ..lineTo(s.width - c, s.height)
      ..lineTo(c, s.height)
      ..lineTo(0, s.height - c)
      ..lineTo(0, c)
      ..close();
  }

  @override
  bool shouldReclip(_ChamferClipper old) => old.cut != cut;
}

class _ChamferBorderPainter extends CustomPainter {
  const _ChamferBorderPainter(this.cut, this.color);
  final double cut;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final c = cut.clamp(0.0, s.shortestSide * 0.25);
    final path = Path()
      ..moveTo(c, 0.7)
      ..lineTo(s.width - c, 0.7)
      ..lineTo(s.width - 0.7, c)
      ..lineTo(s.width - 0.7, s.height - c)
      ..lineTo(s.width - c, s.height - 0.7)
      ..lineTo(c, s.height - 0.7)
      ..lineTo(0.7, s.height - c)
      ..lineTo(0.7, c)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_ChamferBorderPainter old) =>
      old.cut != cut || old.color != color;
}

/// Pannello olografico smussato in stile Iron Man / J.A.R.V.I.S. (Lavoro PT).
class StarkHoloCard extends StatelessWidget {
  const StarkHoloCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accent = ChronosColors.cyan,
    this.cut = 14,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color accent;
  final double cut;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _ChamferBorderPainter(cut, accent.withValues(alpha: 0.48)),
      child: ClipPath(
        clipper: _ChamferClipper(cut),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF061626).withValues(alpha: 0.88),
                const Color(0xFF092136).withValues(alpha: 0.78),
              ],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class ChronosPill extends StatelessWidget {
  const ChronosPill({
    super.key,
    required this.label,
    this.color = ChronosColors.accent,
    this.icon,
    this.filled = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: filled ? 0.24 : 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class ChronosSectionHeader extends StatelessWidget {
  const ChronosSectionHeader({
    super.key,
    required this.kicker,
    required this.title,
    this.subtitle,
    this.accent = ChronosColors.accent,
    this.trailing,
  });

  final String kicker;
  final String title;
  final String? subtitle;
  final Color accent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 54),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kicker.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  style: const TextStyle(
                    color: ChronosColors.text,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: ChronosColors.textDim,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}
