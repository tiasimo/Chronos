import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';

/// Card Bento vellutata in stile Stitch `DESIGN.md` (AMOLED indigo `#1A1E33`,
/// bordo ghost 1px, angoli 20dp, leggero bagliore opzionale sull'accento).
class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.accent,
    this.surfaceColor,
    this.radius = 20,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? accent;
  final Color? surfaceColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = surfaceColor ?? ChronosColors.surface.withValues(alpha: 0.94);
    final border = accent != null
        ? accent!.withValues(alpha: 0.30)
        : ChronosColors.ghostBorder(0.11);

    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
        boxShadow: [
          if (accent != null)
            BoxShadow(
              color: accent!.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 1),
        child: Material(
          color: Colors.transparent,
          child: onTap != null
              ? InkWell(
                  onTap: onTap,
                  splashColor: (accent ?? ChronosColors.primary).withValues(alpha: 0.10),
                  highlightColor: Colors.white.withValues(alpha: 0.03),
                  child: Padding(padding: padding, child: child),
                )
              : Padding(padding: padding, child: child),
        ),
      ),
    );
    return box;
  }
}

/// Alias compatibile per eventuali riferimenti residui.
typedef GlassCard = BentoCard;

/// Capsule pill pulita (999dp).
class ChronosPill extends StatelessWidget {
  const ChronosPill({
    super.key,
    required this.label,
    this.icon,
    this.color = ChronosColors.primary,
    this.filled = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = filled ? color : color.withValues(alpha: 0.14);
    final fg = filled ? ChronosColors.bgLowest : color;
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: filled ? 0.0 : 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: ChronosText.sans(11.5, weight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      child: content,
    );
  }
}

/// Intestazione di sezione elegante (editorial sans + azione opzionale a destra).
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: ChronosText.serif(18, weight: FontWeight.w600),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: ChronosText.sans(12, color: ChronosColors.textMuted),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Empty state calmo e curato (zero dati finti).
class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.accent = ChronosColors.primary,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return BentoCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: ChronosText.serif(16, weight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: ChronosText.sans(12.5, color: ChronosColors.textMuted, height: 1.4),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tile tattile per `ChronosItem` (`Task` spuntabile con feedback elastico vs `Evento` informativo).
class HabitTile extends StatefulWidget {
  const HabitTile({
    super.key,
    required this.item,
    this.onToggle,
    this.onTap,
    this.trailing,
  });

  final ChronosItem item;
  final VoidCallback? onToggle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  State<HabitTile> createState() => _HabitTileState();
}

class _HabitTileState extends State<HabitTile> {
  bool _pressed = false;

  IconData _moduleIcon(String mod) {
    switch (mod) {
      case 'milan':
        return Icons.sports_soccer_rounded;
      case 'gym':
        return Icons.fitness_center_rounded;
      case 'study':
        return Icons.menu_book_rounded;
      case 'exam':
        return Icons.school_rounded;
      case 'work':
        return Icons.assignment_ind_rounded;
      case 'atlas':
        return Icons.explore_rounded;
      case 'external':
        return Icons.event_rounded;
      default:
        return Icons.calendar_today_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isTask = item.kind == ItemKind.task;
    final isDone = isTask && item.done;
    final accent = item.color;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isDone
                ? ChronosColors.surfaceLow.withValues(alpha: 0.72)
                : ChronosColors.surfaceHigh.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDone
                  ? ChronosColors.ghostBorder(0.06)
                  : accent.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              // Indicatore sinistro: checkbox per Task, icona evento per Evento
              if (isTask)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onToggle?.call();
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isDone ? accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDone ? accent : accent.withValues(alpha: 0.7),
                          width: 1.8,
                        ),
                      ),
                      child: isDone
                          ? const Icon(Icons.check_rounded, size: 16, color: ChronosColors.bgLowest)
                          : null,
                    ),
                  ),
                )
              else
                Container(
                  width: 30,
                  height: 30,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(_moduleIcon(item.sourceModule), size: 16, color: accent),
                ),

              // Testo centrale
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ChronosText.sans(
                              14,
                              weight: FontWeight.w600,
                              color: isDone ? ChronosColors.textMuted : ChronosColors.text,
                            ).copyWith(
                              decoration: isDone ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                        if (item.time != null && item.time!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            item.time!,
                            style: ChronosText.mono(
                              12,
                              color: isDone ? ChronosColors.textMuted : accent,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.subtitle.isNotEmpty
                                ? item.subtitle
                                : (isTask ? 'Attività' : 'Evento'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ChronosText.sans(12, color: ChronosColors.textMuted),
                          ),
                        ),
                        if (item.recurrence.isRepeating) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.repeat_rounded, size: 12, color: ChronosColors.textMuted),
                        ],
                        if (item.reminderMinutesBefore != null) ...[
                          const SizedBox(width: 5),
                          Icon(Icons.notifications_active_outlined,
                              size: 12, color: ChronosColors.gold),
                        ],
                        if (item.notes.isNotEmpty) ...[
                          const SizedBox(width: 5),
                          Icon(Icons.notes_rounded, size: 12, color: ChronosColors.textMuted),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 8),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
