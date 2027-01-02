import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import 'glass_card.dart';

/// Scheda di dettaglio completa per una `ChronosItem` (`Task` o `Evento`):
/// - Mostra note, data, orario, ricorrenza e notifica Android
/// - Consente di completare/spostare a oggi una Task, modificare o eliminare la voce.
Future<void> showItemDetailSheet(
  BuildContext context,
  ChronosStore store,
  ChronosItem item,
) async {
  final isTask = item.kind == ItemKind.task;
  final isOverdue = isTask && !item.done && item.dateIso.compareTo(store.todayIso) < 0;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ChronosColors.surfaceLow,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChronosPill(
                  label: isTask ? 'Attività (Task)' : 'Evento informativo',
                  icon: isTask ? Icons.check_circle_outline_rounded : Icons.event_rounded,
                  color: item.color,
                ),
                ChronosPill(
                  label: '${item.dateIso}${item.time != null ? ' · ${item.time}' : ''}',
                  icon: Icons.schedule_rounded,
                  color: ChronosColors.textSecondary,
                ),
                if (item.recurrence.isRepeating)
                  ChronosPill(
                    label: item.recurrence.label,
                    icon: Icons.repeat_rounded,
                    color: ChronosColors.primaryLight,
                  ),
                if (item.reminderMinutesBefore != null)
                  ChronosPill(
                    label: kReminderOffsets[item.reminderMinutesBefore] ?? 'Notifica attiva',
                    icon: Icons.notifications_active_outlined,
                    color: ChronosColors.gold,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(item.title, style: ChronosText.serif(22)),
            if (item.subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(item.subtitle, style: ChronosText.sans(13.5, color: ChronosColors.textSecondary)),
            ],
            if (item.notes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ChronosColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ChronosColors.ghostBorder(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Note', style: ChronosText.sans(11.5, weight: FontWeight.w700, color: ChronosColors.textMuted)),
                    const SizedBox(height: 5),
                    Text(item.notes, style: ChronosText.sans(13.5, height: 1.45)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (isTask)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        store.toggleTaskDone(item.id, occurrenceDateIso: item.dateIso);
                        Navigator.pop(ctx);
                      },
                      icon: Icon(item.done ? Icons.undo_rounded : Icons.check_rounded, size: 18),
                      label: Text(item.done ? 'Segna da fare' : 'Fatto'),
                    ),
                  ),
                  if (isOverdue) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          store.postponeTaskToToday(item.id, occurrenceDateIso: item.dateIso);
                          Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.today_rounded, size: 17),
                        label: const Text('Sposta a oggi'),
                      ),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showEditItemDialog(context, store, item);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Modifica'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ChronosColors.rose,
                      side: BorderSide(color: ChronosColors.rose.withValues(alpha: 0.4)),
                    ),
                    onPressed: () {
                      store.deleteItem(item.id);
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Elimina'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showEditItemDialog(
  BuildContext context,
  ChronosStore store,
  ChronosItem item,
) async {
  final titleCtrl = TextEditingController(text: item.title);
  final subCtrl = TextEditingController(text: item.subtitle);
  final notesCtrl = TextEditingController(text: item.notes);
  String dateIso = item.dateIso;
  String? timeStr = item.time;
  ItemKind kind = item.kind;
  RecurrenceFreq freq = item.recurrence.freq;
  final weekdays = List<int>.from(item.recurrence.weekdays);
  int? reminderMins = item.reminderMinutesBefore;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text('Modifica voce', style: ChronosText.serif(19)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<ItemKind>(
                segments: const [
                  ButtonSegment(value: ItemKind.task, label: Text('Task')),
                  ButtonSegment(value: ItemKind.event, label: Text('Evento')),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setS(() => kind = s.first),
              ),
              const SizedBox(height: 12),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Titolo')),
              const SizedBox(height: 10),
              TextField(controller: subCtrl, decoration: const InputDecoration(labelText: 'Sottotitolo')),
              const SizedBox(height: 10),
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
                      label: Text(timeStr ?? 'Nessun orario', style: ChronosText.mono(12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<RecurrenceFreq>(
                initialValue: freq,
                decoration: const InputDecoration(labelText: 'Ricorrenza'),
                items: const [
                  DropdownMenuItem(value: RecurrenceFreq.none, child: Text('Nessuna')),
                  DropdownMenuItem(value: RecurrenceFreq.daily, child: Text('Ogni giorno')),
                  DropdownMenuItem(value: RecurrenceFreq.weekly, child: Text('Ogni settimana')),
                  DropdownMenuItem(value: RecurrenceFreq.monthly, child: Text('Ogni mese')),
                ],
                onChanged: (v) => setS(() => freq = v ?? RecurrenceFreq.none),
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
              DropdownButtonFormField<int?>(
                initialValue: reminderMins,
                decoration: const InputDecoration(labelText: 'Notifica Android'),
                items: kReminderOffsets.entries
                    .map((e) => DropdownMenuItem<int?>(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setS(() => reminderMins = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              store.updateItem(
                item.id,
                title: titleCtrl.text.trim().isEmpty ? item.title : titleCtrl.text.trim(),
                subtitle: subCtrl.text.trim(),
                dateIso: dateIso,
                time: timeStr ?? '',
                notes: notesCtrl.text.trim(),
                kind: kind,
                recurrence: RecurrenceRule(freq: freq, weekdays: weekdays),
                reminderMinutesBefore: reminderMins,
                clearReminder: reminderMins == null,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    ),
  );
}
