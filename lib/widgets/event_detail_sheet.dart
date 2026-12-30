import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import 'glass_card.dart';

/// Scheda interattiva per Oggi & Agenda:
/// toccando qualsiasi evento permette di leggere le note, spuntarlo,
/// modificarne titolo/sottotitolo/data/ora/note oppure eliminarlo.
Future<void> showEventDetailSheet(
  BuildContext context,
  ChronosStore store,
  ChronosEvent event,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EventDetailSheet(store: store, event: event),
  );
}

class _EventDetailSheet extends StatefulWidget {
  const _EventDetailSheet({required this.store, required this.event});
  final ChronosStore store;
  final ChronosEvent event;

  @override
  State<_EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends State<_EventDetailSheet> {
  bool _editing = false;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _dateCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _titleCtrl = TextEditingController(text: e.title);
    _subCtrl = TextEditingController(text: e.subtitle);
    _dateCtrl = TextEditingController(text: e.dateIso);
    _timeCtrl = TextEditingController(text: e.time ?? '');
    _notesCtrl = TextEditingController(text: e.notes);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _moduleLabel(String m) {
    switch (m) {
      case 'gym':
        return 'Palestra';
      case 'study':
        return 'Studio';
      case 'exam':
        return 'Esame';
      case 'work':
        return 'Lavoro PT';
      case 'atlas':
        return 'Atlas';
      case 'reminder':
        return 'Promemoria';
      default:
        return 'Agenda';
    }
  }

  Future<void> _pickDate() async {
    final parsed = DateTime.tryParse(_dateCtrl.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2024),
      lastDate: DateTime(2032),
    );
    if (picked != null) {
      _dateCtrl.text = ChronosStore.isoOf(picked);
      setState(() {});
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      _timeCtrl.text = '$hh:$mm';
      setState(() {});
    }
  }

  void _save() {
    final t = _titleCtrl.text.trim();
    if (t.isEmpty) return;
    widget.store.updateEvent(
      widget.event.id,
      title: t,
      subtitle: _subCtrl.text.trim(),
      dateIso: _dateCtrl.text.trim().isEmpty ? widget.event.dateIso : _dateCtrl.text.trim(),
      time: _timeCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
    );
    setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 14),
      child: ChronosGlass(
        radius: 26,
        borderColor: e.color.withValues(alpha: 0.45),
        tintColor: const Color(0xFF0C1224),
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  ChronosPill(
                    label: _moduleLabel(e.sourceModule),
                    color: e.color,
                    filled: true,
                  ),
                  const SizedBox(width: 8),
                  ChronosPill(
                    label: e.time != null && e.time!.isNotEmpty
                        ? '${e.dateIso} · ${e.time}'
                        : '${e.dateIso} · Tutto il giorno',
                    color: ChronosColors.textDim,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: _editing ? 'Annulla modifica' : 'Modifica evento',
                    onPressed: () => setState(() => _editing = !_editing),
                    icon: Icon(
                      _editing ? Icons.close_rounded : Icons.edit_outlined,
                      color: ChronosColors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (!_editing) ...[
                Text(
                  e.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: ChronosColors.text,
                  ),
                ),
                if (e.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    e.subtitle,
                    style: const TextStyle(color: ChronosColors.textDim, fontSize: 13.5),
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.30),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ChronosColors.stroke),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.notes_rounded, size: 16, color: ChronosColors.star),
                          SizedBox(width: 6),
                          Text(
                            'NOTE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: ChronosColors.star,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        e.notes.isNotEmpty
                            ? e.notes
                            : 'Nessuna nota aggiunta. Tocca Modifica per scrivere dettagli o appunti.',
                        style: TextStyle(
                          color: e.notes.isNotEmpty
                              ? ChronosColors.text
                              : ChronosColors.textFaint,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: e.done
                              ? ChronosColors.surfaceHi
                              : ChronosColors.emerald,
                          foregroundColor: e.done ? ChronosColors.text : Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          widget.store.toggleEventDone(e.id);
                          setState(() {});
                        },
                        icon: Icon(
                          e.done
                              ? Icons.undo_rounded
                              : Icons.check_circle_outline_rounded,
                        ),
                        label: Text(e.done ? 'Segna da fare' : 'Completa (+${e.xp} XP)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ChronosColors.rose,
                        side: BorderSide(color: ChronosColors.rose.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        widget.store.deleteEvent(e.id);
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 19),
                      label: const Text('Elimina'),
                    ),
                  ],
                ),
              ] else ...[
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'Titolo'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _subCtrl,
                  decoration: const InputDecoration(labelText: 'Dettaglio / Sottotitolo'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dateCtrl,
                        readOnly: true,
                        onTap: _pickDate,
                        decoration: const InputDecoration(
                          labelText: 'Data',
                          suffixIcon: Icon(Icons.calendar_today_rounded, size: 17),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _timeCtrl,
                        readOnly: true,
                        onTap: _pickTime,
                        decoration: InputDecoration(
                          labelText: 'Ora (opzionale)',
                          suffixIcon: _timeCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 17),
                                  onPressed: () => setState(() => _timeCtrl.clear()),
                                )
                              : const Icon(Icons.schedule_rounded, size: 17),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Note',
                    hintText: 'Scrivi appunti, carichi, link o dettagli...',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: ChronosColors.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _save,
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Salva modifiche'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ChronosColors.rose,
                        side: BorderSide(color: ChronosColors.rose.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        widget.store.deleteEvent(e.id);
                        Navigator.of(context).pop();
                      },
                      child: const Text('Elimina'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
