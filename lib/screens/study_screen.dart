import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/glass_card.dart';

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  bool _showExamForm = false;
  bool _showSessionForm = false;

  // Nuovo Esame
  final _examNameCtrl = TextEditingController();
  final _examCfuCtrl = TextEditingController(text: '9');
  String _examDateIso = ChronosStore.isoOf(DateTime.now().add(const Duration(days: 21)));
  String? _examTime;

  // Nuova Sessione di Studio (con durata, materia, note, data + ora opzionale)
  String _sessionCourse = '';
  final _sessionTopicCtrl = TextEditingController();
  final _sessionDurationCtrl = TextEditingController(text: '45');
  final _sessionNotesCtrl = TextEditingController();
  String _sessionDateIso = ChronosStore.isoOf(DateTime.now());
  String? _sessionTime;

  @override
  void dispose() {
    _examNameCtrl.dispose();
    _examCfuCtrl.dispose();
    _sessionTopicCtrl.dispose();
    _sessionDurationCtrl.dispose();
    _sessionNotesCtrl.dispose();
    super.dispose();
  }

  void _addExam() {
    final name = _examNameCtrl.text.trim();
    if (name.isEmpty) return;
    final cfu = (int.tryParse(_examCfuCtrl.text) ?? 9).clamp(1, 30);
    final exam = StudyExam(
      id: 'sx_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      dateIso: _examDateIso,
      time: _examTime,
      cfu: cfu,
      progress: 0.15,
    );
    widget.store.studyExams.add(exam);
    widget.store.addEvent(
      ChronosEvent(
        id: 'ev_${exam.id}',
        title: 'Esame: $name',
        subtitle: 'Scienze Motorie · $cfu CFU',
        dateIso: _examDateIso,
        time: _examTime,
        notes: 'Appello universitario ($cfu CFU).',
        sourceModule: 'exam',
        colorHex: 0xFFFB7185,
        xp: 180,
        stat: 'INT',
      ),
    );
    _examNameCtrl.clear();
    setState(() {
      _examTime = null;
      _showExamForm = false;
    });
  }

  void _addSession() {
    final topic = _sessionTopicCtrl.text.trim();
    if (topic.isEmpty) return;
    final store = widget.store;
    final course = _sessionCourse.isNotEmpty
        ? _sessionCourse
        : (store.studyExams.isNotEmpty ? store.studyExams.first.name : 'Scienze Motorie');
    final mins = (int.tryParse(_sessionDurationCtrl.text) ?? 45).clamp(5, 360);
    final notes = _sessionNotesCtrl.text.trim();

    final session = StudySession(
      id: 'ss_${DateTime.now().millisecondsSinceEpoch}',
      course: course,
      topic: topic,
      durationMins: mins,
      notes: notes,
      dateIso: _sessionDateIso,
      time: _sessionTime,
    );
    store.studySessions.insert(0, session);
    store.addEvent(
      ChronosEvent(
        id: 'ev_${session.id}',
        title: 'Studio · $course',
        subtitle: '$mins min · $topic',
        dateIso: _sessionDateIso,
        time: _sessionTime,
        notes: notes.isNotEmpty ? notes : 'Sessione di studio su $topic.',
        sourceModule: 'study',
        colorHex: 0xFFFFC23A,
        xp: 90,
        stat: 'INT',
      ),
    );
    _sessionTopicCtrl.clear();
    _sessionNotesCtrl.clear();
    setState(() {
      _sessionTime = null;
      _showSessionForm = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final doneCount = store.studySessions.where((s) => s.done).length;
    final totalCount = store.studySessions.length;
    final stage = totalCount == 0 || doneCount == 0
        ? 0
        : (doneCount < totalCount ? 1 : 2);
    final stageText = stage == 0
        ? 'Biblioteca in penombra · Completa una sessione per accendere le candele'
        : stage == 1
            ? 'Candele fluttuanti accese ($doneCount/$totalCount sessioni) · Ottimo ritmo!'
            : 'Volta stellata illuminata! Tutte le sessioni completate.';

    final courseNames = store.studyExams.map((e) => e.name).toList();
    if (_sessionCourse.isEmpty && courseNames.isNotEmpty) {
      _sessionCourse = courseNames.first;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'Biblioteca Arcana · Scienze Motorie',
          title: 'Esami & Sessioni di Studio',
          subtitle: stageText,
          accent: ChronosColors.star,
        ),
        const SizedBox(height: 12),

        // Azioni rapide: Aggiungi Esame / Aggiungi Sessione Studio
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ChronosColors.star,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => setState(() {
                  _showSessionForm = !_showSessionForm;
                  if (_showSessionForm) _showExamForm = false;
                }),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('+ Sessione Studio'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ChronosColors.star,
                  side: BorderSide(color: ChronosColors.star.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => setState(() {
                  _showExamForm = !_showExamForm;
                  if (_showExamForm) _showSessionForm = false;
                }),
                icon: const Icon(Icons.school_rounded, size: 18),
                label: const Text('+ Aggiungi Esame'),
              ),
            ),
          ],
        ),

        if (_showExamForm) ...[
          const SizedBox(height: 12),
          ArcaneCard(
            lit: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('NUOVO ESAME (SYNC IN AGENDA)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.1)),
                const SizedBox(height: 10),
                TextField(
                  controller: _examNameCtrl,
                  decoration: const InputDecoration(hintText: 'Materia esame (es. Anatomia Umana)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _examCfuCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'CFU'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: DateTime.tryParse(_examDateIso) ?? DateTime.now(),
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2032),
                          );
                          if (d != null) setState(() => _examDateIso = ChronosStore.isoOf(d));
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(_examDateIso),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
                        if (t != null) setState(() => _examTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                      },
                      child: Text(_examTime ?? 'Ora'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.star, foregroundColor: Colors.black),
                    onPressed: _addExam,
                    child: const Text('Salva Esame in Agenda'),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_showSessionForm) ...[
          const SizedBox(height: 12),
          ArcaneCard(
            lit: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('NUOVA SESSIONE DI STUDIO (SYNC IN AGENDA)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.1)),
                const SizedBox(height: 10),
                if (courseNames.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: courseNames.contains(_sessionCourse) ? _sessionCourse : courseNames.first,
                    dropdownColor: ChronosColors.surface,
                    decoration: const InputDecoration(labelText: 'Materia / Esame'),
                    items: courseNames.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _sessionCourse = v);
                    },
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _sessionTopicCtrl,
                        decoration: const InputDecoration(hintText: 'Argomento studiato...'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _sessionDurationCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Minuti'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _sessionNotesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'Note, pagine, formule o punti da ripassare...'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(_sessionDateIso) ?? DateTime.now(),
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2032),
                        );
                        if (d != null) setState(() => _sessionDateIso = ChronosStore.isoOf(d));
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 15),
                      label: Text(_sessionDateIso),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                        if (t != null) setState(() => _sessionTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                      },
                      icon: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text(_sessionTime ?? 'Ora (opz.)'),
                    ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.star, foregroundColor: Colors.black),
                      onPressed: _addSession,
                      child: const Text('Salva'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        const Text(
          'PROSSIMI ESAMI',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.2),
        ),
        const SizedBox(height: 10),
        if (store.studyExams.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: ArcaneCard(
              child: Text(
                'Nessun esame inserito. Premi "+ Aggiungi Esame" qui sopra per impostare data, CFU e sincronizzarlo in Agenda.',
                style: TextStyle(color: ChronosColors.textDim, fontSize: 12.5),
              ),
            ),
          )
        else
          ...store.studyExams.map((ex) {
          final target = DateTime.tryParse(ex.dateIso) ?? DateTime.now();
          final daysLeft = target.difference(DateTime.now()).inDays;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ArcaneCard(
              lit: daysLeft <= 21,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ex.name,
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      ChronosPill(
                        label: daysLeft >= 0 ? '-$daysLeft giorni' : 'Passato',
                        color: daysLeft <= 14 ? ChronosColors.rose : ChronosColors.star,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${ex.dateIso}${ex.time != null ? ' · ${ex.time}' : ''} · ${ex.cfu} CFU · Preparazione ${(ex.progress * 100).round()}%',
                    style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                  ),
                  Slider(
                    value: ex.progress.clamp(0.0, 1.0),
                    activeColor: ChronosColors.star,
                    onChanged: (v) {
                      ex.progress = v;
                      store.persist();
                    },
                  ),
                ],
              ),
            ),
          );
        }),

        const SizedBox(height: 12),
        const Text(
          'SESSIONI DI STUDIO & NOTE',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.2),
        ),
        const SizedBox(height: 10),
        ...store.studySessions.map((ss) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ArcaneCard(
                lit: ss.done,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: ss.done,
                          activeColor: ChronosColors.star,
                          checkColor: Colors.black,
                          onChanged: (v) {
                            ss.done = v == true;
                            if (ss.done) store.awardXp(80, 'INT');
                            store.persist();
                          },
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ss.topic,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  decoration: ss.done ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              Text(
                                '${ss.course} · ${ss.dateIso}${ss.time != null ? ' ${ss.time}' : ''}',
                                style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                              ),
                            ],
                          ),
                        ),
                        ChronosPill(label: '${ss.durationMins} min', color: ChronosColors.star),
                      ],
                    ),
                    if (ss.notes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          ss.notes,
                          style: const TextStyle(fontSize: 12.5, color: ChronosColors.textDim, height: 1.4),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )),
      ],
    );
  }
}
