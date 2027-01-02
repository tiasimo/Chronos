import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/glass_card.dart';
import '../widgets/item_creator_sheet.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.store,
    this.initialDateIso,
  });

  final ChronosStore store;
  final String? initialDateIso;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _visibleMonth;
  late String _selectedIso;
  String _viewMode = 'day'; // 'day' | 'week'

  @override
  void initState() {
    super.initState();
    _syncFromInitial(widget.initialDateIso);
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDateIso != null &&
        widget.initialDateIso != oldWidget.initialDateIso) {
      _syncFromInitial(widget.initialDateIso);
    }
  }

  void _syncFromInitial(String? iso) {
    final dt = iso != null ? DateTime.tryParse(iso) : null;
    final target = dt ?? DateTime.now();
    _selectedIso = ChronosStore.isoOf(target);
    _visibleMonth = DateTime(target.year, target.month, 1);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;
    final monthLabel = DateFormat('MMMM yyyy', 'it_IT').format(_visibleMonth);
    final capMonth = monthLabel.isEmpty ? '' : monthLabel[0].toUpperCase() + monthLabel.substring(1);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'calendar',
          title: 'Agenda',
          subtitle: '$capMonth · ${currentTimeOfDayLabel()}',
          season: s.currentSeason,
          unifiedTheme: s.unifiedTheme,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: _seasonLabel(s.currentSeason),
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: '+ Nuovo',
                  icon: Icons.add_rounded,
                  color: ChronosColors.primary,
                  filled: true,
                  onTap: () => showItemCreatorSheet(
                    context,
                    s,
                    initialDateIso: _selectedIso,
                  ),
                ),
                const SizedBox(width: 8),
                for (final pair in const [
                  ('spring', 'Primavera'),
                  ('summer', 'Estate'),
                  ('autumn', 'Autunno'),
                  ('winter', 'Inverno'),
                ]) ...[
                  ChronosPill(
                    label: pair.$2,
                    color: ChronosColors.primaryLight,
                    filled: s.currentSeason == pair.$1,
                    onTap: () {
                      s.currentSeason = pair.$1;
                      s.persist();
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // Calendario mensile SEMPRE visibile (sia in Giorno che in Settimana)
              if (isTablet)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _buildFullMonthCard(s, capMonth)),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: _buildAgendaDetailPane(context, s)),
                  ],
                )
              else ...[
                _buildFullMonthCard(s, capMonth),
                const SizedBox(height: 14),
                _buildAgendaDetailPane(context, s),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  String _seasonLabel(String code) {
    switch (code) {
      case 'spring':
        return 'Primavera';
      case 'summer':
        return 'Estate';
      case 'autumn':
        return 'Autunno';
      default:
        return 'Inverno';
    }
  }

  Widget _buildFullMonthCard(ChronosStore s, String capMonth) {
    final first = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final offset = (first.weekday - 1) % 7; // Lun = 0 .. Dom = 6
    final gridStart = first.subtract(Duration(days: offset));
    final todayIso = s.todayIso;

    return BentoCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  capMonth,
                  textAlign: TextAlign.center,
                  style: ChronosText.serif(18),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  final now = DateTime.now();
                  _visibleMonth = DateTime(now.year, now.month, 1);
                  _selectedIso = todayIso;
                }),
                child: const Text('Oggi'),
              ),
              IconButton(
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: const ['LUN', 'MAR', 'MER', 'GIO', 'VEN', 'SAB', 'DOM']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: ChronosColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (_, idx) {
              final day = gridStart.add(Duration(days: idx));
              final iso = ChronosStore.isoOf(day);
              final inMonth = day.month == _visibleMonth.month;
              final isToday = iso == todayIso;
              final isSel = iso == _selectedIso;
              final dayItems = s.itemsForDate(iso);
              final dotColors = dayItems.map((e) => e.color).toSet().take(4).toList();

              return GestureDetector(
                onTap: () => setState(() {
                  _selectedIso = iso;
                  if (!inMonth) {
                    _visibleMonth = DateTime(day.year, day.month, 1);
                  }
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  decoration: BoxDecoration(
                    color: isSel
                        ? ChronosColors.primary.withValues(alpha: 0.25)
                        : isToday
                            ? ChronosColors.surfaceHighest.withValues(alpha: 0.75)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSel
                          ? ChronosColors.primary
                          : isToday
                              ? ChronosColors.gold.withValues(alpha: 0.65)
                              : Colors.transparent,
                      width: isSel ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${day.day}',
                        style: ChronosText.mono(
                          13,
                          weight: isSel || isToday ? FontWeight.w700 : FontWeight.w500,
                          color: inMonth
                              ? (isToday ? ChronosColors.gold : ChronosColors.text)
                              : ChronosColors.textMuted.withValues(alpha: 0.4),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 6,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: dotColors
                              .map(
                                (c) => Container(
                                  width: 4.5,
                                  height: 4.5,
                                  margin: const EdgeInsets.symmetric(horizontal: 1),
                                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAgendaDetailPane(BuildContext context, ChronosStore s) {
    final selDate = DateTime.tryParse(_selectedIso) ?? DateTime.now();
    final dayLabel = DateFormat('EEEE d MMMM', 'it_IT').format(selDate);
    final capDay = dayLabel.isEmpty ? _selectedIso : dayLabel[0].toUpperCase() + dayLabel.substring(1);
    final monday = selDate.subtract(Duration(days: selDate.weekday - 1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    _viewMode == 'day'
                        ? capDay
                        : 'Settimana del ${DateFormat('d MMM', 'it_IT').format(monday)}',
                    style: ChronosText.serif(17),
                  ),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'day', label: Text('Giorno')),
                      ButtonSegment(value: 'week', label: Text('Settimana')),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (v) => setState(() => _viewMode = v.first),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_viewMode == 'day')
                _buildDayList(context, s, _selectedIso)
              else
                Column(
                  children: List.generate(7, (i) {
                    final d = monday.add(Duration(days: i));
                    final iso = ChronosStore.isoOf(d);
                    final list = s.itemsForDate(iso);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                DateFormat('EEE d MMM', 'it_IT').format(d).toUpperCase(),
                                style: ChronosText.mono(
                                  11.5,
                                  color: iso == s.todayIso
                                      ? ChronosColors.gold
                                      : ChronosColors.textMuted,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${list.length}',
                                style: ChronosText.mono(11, color: ChronosColors.textMuted),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (list.isEmpty)
                            Text('Nessuna voce',
                                style: ChronosText.sans(12, color: ChronosColors.textMuted))
                          else
                            for (final item in list)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: HabitTile(
                                  item: item,
                                  onToggle: () =>
                                      s.toggleTaskDone(item.id, occurrenceDateIso: iso),
                                  onTap: () => showItemDetailSheet(context, s, item),
                                ),
                              ),
                        ],
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
        if (s.milanCalendarEnabled) ...[
          const SizedBox(height: 14),
          _buildMilanAgendaStrip(context, s),
        ],
      ],
    );
  }

  Widget _buildDayList(BuildContext context, ChronosStore s, String iso) {
    final list = s.itemsForDate(iso);
    if (list.isEmpty) {
      return EmptyStateCard(
        icon: Icons.event_available_rounded,
        title: 'Nessun impegno per questo giorno',
        subtitle: 'Aggiungi una task o un evento con orario, ricorrenza e notifica Android.',
        actionLabel: 'Aggiungi voce',
        onAction: () => showItemCreatorSheet(context, s, initialDateIso: iso),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          HabitTile(
            item: list[i],
            onToggle: () => s.toggleTaskDone(list[i].id, occurrenceDateIso: iso),
            onTap: () => showItemDetailSheet(context, s, list[i]),
          ),
        ],
      ],
    );
  }

  Widget _buildMilanAgendaStrip(BuildContext context, ChronosStore s) {
    final matches = s.items
        .where((i) => !i.isDeleted && i.sourceModule == 'milan')
        .toList()
      ..sort((a, b) => a.dateIso.compareTo(b.dateIso));
    final upcoming = matches.where((m) => m.dateIso.compareTo(s.todayIso) >= 0).take(3).toList();
    final recent = matches.where((m) => m.dateIso.compareTo(s.todayIso) < 0).toList().reversed.take(2).toList();

    return BentoCard(
      accent: ChronosColors.milanRed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_soccer_rounded, color: ChronosColors.milanRed, size: 18),
              const SizedBox(width: 8),
              Text('Calendario AC Milan', style: ChronosText.serif(16)),
              const Spacer(),
              ChronosPill(
                label: 'Aggiorna',
                icon: Icons.refresh_rounded,
                color: ChronosColors.milanRed,
                onTap: () => s.syncMilan(force: true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (upcoming.isEmpty && recent.isEmpty)
            Text(
              'Nessuna partita ancora caricata. Premi Aggiorna per scaricare calendario e risultati Serie A / Champions.',
              style: ChronosText.sans(12, color: ChronosColors.textMuted),
            )
          else ...[
            for (final m in upcoming)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: HabitTile(
                  item: m,
                  onTap: () => showItemDetailSheet(context, s, m),
                ),
              ),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Ultimi risultati', style: ChronosText.sans(11.5, color: ChronosColors.textMuted)),
              const SizedBox(height: 6),
              for (final m in recent)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: HabitTile(
                    item: m,
                    onTap: () => showItemDetailSheet(context, s, m),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
