import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/glass_card.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _selectedDate = DateTime.now();
  bool _weekMode = false;
  bool _showAddForm = false;
  String _newType = 'agenda'; // agenda | reminder

  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _newTime;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (t != null) {
      setState(() {
        _newTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  void _saveNewEvent() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    widget.store.addEvent(
      ChronosEvent(
        id: 'ev_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        subtitle: _newType == 'reminder' ? 'Promemoria' : 'Evento Agenda',
        dateIso: ChronosStore.isoOf(_selectedDate),
        time: _newTime,
        notes: _notesCtrl.text.trim(),
        sourceModule: _newType,
        colorHex: _newType == 'reminder' ? 0xFFFFC23A : 0xFF8C7CFF,
      ),
    );
    _titleCtrl.clear();
    _notesCtrl.clear();
    setState(() {
      _newTime = null;
      _showAddForm = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final isWide = MediaQuery.sizeOf(context).width >= 860;
    final selectedIso = ChronosStore.isoOf(_selectedDate);

    // Giorni da mostrare nella lista (Giorno selezionato oppure intera Settimana)
    final monday = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
    final visibleDays = _weekMode
        ? List.generate(7, (i) => monday.add(Duration(days: i)))
        : <DateTime>[_selectedDate];

    final reminders = store.events
        .where((e) => e.sourceModule == 'reminder' && !e.done)
        .toList();

    final monthCalendarCard = _buildFullMonthCalendar(store, selectedIso);
    final scheduleCard = _buildScheduleList(store, visibleDays);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'Agenda Stagionale',
          title: DateFormat('MMMM yyyy').format(_focusedMonth),
          subtitle: 'Calendario completo sempre visibile · Tocca un evento per note, modifica o elimina',
          accent: ChronosColors.sky,
          trailing: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ChronosColors.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => setState(() => _showAddForm = !_showAddForm),
            icon: Icon(_showAddForm ? Icons.close_rounded : Icons.add_rounded, size: 18),
            label: Text(_showAddForm ? 'Chiudi' : 'Nuovo'),
          ),
        ),
        const SizedBox(height: 12),

        // Selettore 4 Stagioni + toggle Giorno / Settimana
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _seasonChip(store, 'spring', 'Primavera', const Color(0xFFF9A8D4)),
            _seasonChip(store, 'summer', 'Estate', ChronosColors.star),
            _seasonChip(store, 'autumn', 'Autunno', const Color(0xFFFB923C)),
            _seasonChip(store, 'winter', 'Inverno', ChronosColors.sky),
            const SizedBox(width: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Giorno')),
                ButtonSegment(value: true, label: Text('Settimana')),
              ],
              selected: {_weekMode},
              onSelectionChanged: (s) => setState(() => _weekMode = s.first),
            ),
          ],
        ),

        if (_showAddForm) ...[
          const SizedBox(height: 14),
          ChronosGlass(
            borderColor: ChronosColors.accent.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Evento'),
                      selected: _newType == 'agenda',
                      onSelected: (_) => setState(() => _newType = 'agenda'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Promemoria'),
                      selected: _newType == 'reminder',
                      onSelected: (_) => setState(() => _newType = 'reminder'),
                    ),
                    const Spacer(),
                    Text(
                      'Data: $selectedIso',
                      style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    hintText: _newType == 'reminder'
                        ? 'Titolo promemoria...'
                        : 'Titolo evento...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Note dettagliate (visibili toccando l’evento)...',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule_rounded, size: 16),
                      label: Text(_newTime ?? 'Ora (opzionale)'),
                    ),
                    if (_newTime != null) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => setState(() => _newTime = null),
                        icon: const Icon(Icons.clear_rounded, size: 18),
                      ),
                    ],
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.accent),
                      onPressed: _saveNewEvent,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Salva in Agenda'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        if (reminders.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: reminders.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final r = reminders[i];
                return ActionChip(
                  avatar: const Icon(Icons.notifications_active_rounded,
                      size: 15, color: ChronosColors.star),
                  label: Text('${r.title} (${r.dateIso.substring(5)})'),
                  onPressed: () => showEventDetailSheet(context, store, r),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 14),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: monthCalendarCard),
              const SizedBox(width: 14),
              Expanded(flex: 5, child: scheduleCard),
            ],
          )
        else ...[
          monthCalendarCard,
          const SizedBox(height: 14),
          scheduleCard,
        ],
      ],
    );
  }

  Widget _seasonChip(ChronosStore store, String key, String label, Color col) {
    final active = store.currentSeason == key;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: col.withValues(alpha: 0.28),
      side: BorderSide(color: active ? col : ChronosColors.stroke),
      labelStyle: TextStyle(
        color: active ? col : ChronosColors.textDim,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12.5,
      ),
      onSelected: (_) {
        store.currentSeason = key;
        store.persist();
      },
    );
  }

  Widget _buildFullMonthCalendar(ChronosStore store, String selectedIso) {
    final first = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final startOffset = first.weekday - 1; // Lun=0
    final totalCells = ((startOffset + daysInMonth + 6) ~/ 7) * 7;
    const weekdays = ['LUN', 'MAR', 'MER', 'GIO', 'VEN', 'SAB', 'DOM'];

    return ChronosGlass(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() {
                  _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
                }),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat('MMMM yyyy').format(_focusedMonth).toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  final now = DateTime.now();
                  setState(() {
                    _focusedMonth = DateTime(now.year, now.month, 1);
                    _selectedDate = now;
                  });
                },
                child: const Text('Oggi'),
              ),
              IconButton(
                onPressed: () => setState(() {
                  _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
                }),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: weekdays
                .map((d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: ChronosColors.textFaint,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (_, idx) {
              final dayNum = idx - startOffset + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }
              final d = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
              final iso = ChronosStore.isoOf(d);
              final isSelected = iso == selectedIso;
              final isToday = iso == store.todayIso;
              final evs = store.eventsForDate(iso);

              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _selectedDate = d),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? ChronosColors.accent.withValues(alpha: 0.30)
                        : isToday
                            ? ChronosColors.sky.withValues(alpha: 0.14)
                            : Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? ChronosColors.accent
                          : isToday
                              ? ChronosColors.sky.withValues(alpha: 0.65)
                              : ChronosColors.stroke,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontWeight: isSelected || isToday ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 13.5,
                          color: isSelected ? Colors.white : ChronosColors.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (evs.isNotEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: evs
                              .take(3)
                              .map((e) => Container(
                                    width: 5,
                                    height: 5,
                                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                    decoration: BoxDecoration(
                                      color: e.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ))
                              .toList(),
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

  Widget _buildScheduleList(ChronosStore store, List<DateTime> days) {
    return ChronosGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _weekMode
                ? 'Settimana del ${DateFormat('d MMM').format(days.first)}'
                : 'Programma · ${DateFormat('EEEE d MMMM').format(days.first)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...days.map((d) {
            final iso = ChronosStore.isoOf(d);
            final evs = store.eventsForDate(iso);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_weekMode)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 6),
                    child: Text(
                      DateFormat('EEE d MMM').format(d).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ChronosColors.sky,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                if (evs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Nessun impegno registrato.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: ChronosColors.textFaint.withValues(alpha: 0.9),
                      ),
                    ),
                  )
                else
                  ...evs.map((ev) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: ev.color.withValues(alpha: 0.35)),
                        ),
                        child: ListTile(
                          dense: true,
                          onTap: () => showEventDetailSheet(context, store, ev),
                          leading: Container(
                            width: 4,
                            height: 36,
                            decoration: BoxDecoration(
                              color: ev.color,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          title: Text(
                            ev.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              decoration: ev.done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          subtitle: Text(
                            ev.notes.isNotEmpty
                                ? '${ev.subtitle} · ${ev.notes}'
                                : ev.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim),
                          ),
                          trailing: Text(
                            ev.time ?? 'Giorno',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ev.color,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )),
              ],
            );
          }),
        ],
      ),
    );
  }
}
