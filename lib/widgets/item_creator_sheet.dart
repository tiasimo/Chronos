import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';

/// Modale unificato per creare una nuova `Task` (che può andare in "In arretrato")
/// oppure un `Evento` (informativo, mai negli arretrati) con data, ora opzionale,
/// ricorrenza, notifica Android e note.
Future<void> showItemCreatorSheet(
  BuildContext context,
  ChronosStore store, {
  String? initialDateIso,
  ItemKind initialKind = ItemKind.task,
  String sourceModule = 'agenda',
}) async {
  final titleCtrl = TextEditingController();
  final subCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  ItemKind kind = initialKind;
  String dateIso = initialDateIso ?? store.todayIso;
  String? timeStr;
  RecurrenceFreq freq = RecurrenceFreq.none;
  final weekdays = <int>[];
  int? reminderMins = 15;
  int colorHex = initialKind == ItemKind.task ? 0xFF7C83FF : 0xFF3CDDC7;

  const palette = [
    (0xFF7C83FF, 'Indaco'),
    (0xFFEEC063, 'Oro'),
    (0xFF3CDDC7, 'Teal'),
    (0xFFFFB4AB, 'Rosa'),
    (0xFF60A5FA, 'Azzurro'),
  ];

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ChronosColors.surfaceLow,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.viewInsetsOf(ctx).bottom + 22,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ChronosColors.ghostBorder(0.30),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('Nuova voce in Agenda', style: ChronosText.serif(20)),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ItemKind>(
                  segments: const [
                    ButtonSegment(
                      value: ItemKind.task,
                      icon: Icon(Icons.check_box_outlined, size: 16),
                      label: Text('Attività (Task)'),
                    ),
                    ButtonSegment(
                      value: ItemKind.event,
                      icon: Icon(Icons.event_rounded, size: 16),
                      label: Text('Evento'),
                    ),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) => setS(() => kind = s.first),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                kind == ItemKind.task
                    ? 'Le attività non completate passano automaticamente in "In arretrato" sulla Home.'
                    : 'Gli eventi (es. turni, appuntamenti, partite) restano in agenda senza entrare negli arretrati.',
                style: ChronosText.sans(11.5, color: ChronosColors.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: kind == ItemKind.task ? 'Cosa devi fare?' : 'Titolo evento',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: subCtrl,
                decoration: const InputDecoration(labelText: 'Sottotitolo / luogo (opzionale)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.tryParse(dateIso) ?? DateTime.now(),
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setS(() => dateIso = ChronosStore.isoOf(picked));
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 15),
                      label: Text(dateIso, style: ChronosText.mono(12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay.now(),
                        );
                        if (picked != null) {
                          setS(() => timeStr =
                              '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
                        }
                      },
                      icon: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text(timeStr ?? 'Tutto il giorno', style: ChronosText.mono(12)),
                    ),
                  ),
                  if (timeStr != null)
                    IconButton(
                      onPressed: () => setS(() => timeStr = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<RecurrenceFreq>(
                      isExpanded: true,
                      initialValue: freq,
                      decoration: const InputDecoration(labelText: 'Ricorrenza'),
                      items: const [
                        DropdownMenuItem(value: RecurrenceFreq.none, child: Text('Una volta', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: RecurrenceFreq.daily, child: Text('Ogni giorno', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: RecurrenceFreq.weekly, child: Text('Settimanale', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: RecurrenceFreq.monthly, child: Text('Mensile', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setS(() => freq = v ?? RecurrenceFreq.none),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      isExpanded: true,
                      initialValue: reminderMins,
                      decoration: const InputDecoration(labelText: 'Notifica'),
                      items: kReminderOffsets.entries
                          .map((e) => DropdownMenuItem<int?>(
                                value: e.key,
                                child: Text(e.value, overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setS(() => reminderMins = v),
                    ),
                  ),
                ],
              ),
              if (freq == RecurrenceFreq.weekly) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final entry in const [(1, 'L'), (2, 'M'), (3, 'M'), (4, 'G'), (5, 'V'), (6, 'S'), (7, 'D')])
                      FilterChip(
                        label: Text(entry.$2),
                        selected: weekdays.contains(entry.$1),
                        onSelected: (sel) => setS(() {
                          if (sel) {
                            weekdays.add(entry.$1);
                          } else {
                            weekdays.remove(entry.$1);
                          }
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: palette.map((c) {
                  final sel = colorHex == c.$1;
                  return ChoiceChip(
                    label: Text(c.$2),
                    selected: sel,
                    avatar: CircleAvatar(backgroundColor: Color(c.$1), radius: 6),
                    onSelected: (_) => setS(() => colorHex = c.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note (opzionali)'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;
                    store.addItem(
                      ChronosItem(
                        id: 'it_${DateTime.now().millisecondsSinceEpoch}',
                        kind: kind,
                        title: title,
                        subtitle: subCtrl.text.trim(),
                        dateIso: dateIso,
                        time: timeStr,
                        notes: notesCtrl.text.trim(),
                        sourceModule: sourceModule,
                        colorHex: colorHex,
                        recurrence: RecurrenceRule(freq: freq, weekdays: weekdays),
                        reminderMinutesBefore: reminderMins,
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(kind == ItemKind.task ? 'Aggiungi Attività' : 'Aggiungi Evento'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
