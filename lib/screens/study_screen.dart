import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class StudyScreen extends StatelessWidget {
  const StudyScreen({super.key, required this.store});
  final ChronosStore store;

  int _daysUntil(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dt.difference(today).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final s = store;
    final exams = s.activeExams;
    final sessions = s.activeStudySessions;
    final doneSessions = sessions.where((x) => x.done).length;
    final progress = sessions.isEmpty ? 0.0 : doneSessions / sessions.length;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'study',
          title: 'Biblioteca Arcana',
          subtitle: s.university.isNotEmpty
              ? '${s.university} · ${exams.length} esami · ${sessions.length} sessioni'
              : 'Scienze Motorie · ${exams.length} esami · ${sessions.length} sessioni',
          unifiedTheme: s.unifiedTheme,
          progress: progress,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: sessions.isEmpty
              ? 'Pronto a studiare'
              : '$doneSessions/${sessions.length} completate',
          onHotspotTap: () {
            final next = sessions.where((x) => !x.done).toList();
            if (next.isNotEmpty) s.toggleStudySessionDone(next.first.id);
          },
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: '+ Sessione Studio',
                  icon: Icons.menu_book_rounded,
                  color: ChronosColors.gold,
                  filled: true,
                  onTap: () => _showAddSessionDialog(context, s),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: '+ Aggiungi Esame',
                  icon: Icons.school_rounded,
                  color: ChronosColors.rose,
                  onTap: () => _showAddExamDialog(context, s),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (isTablet)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _buildExamsSection(context, s, exams)),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: _buildSessionsSection(context, s, sessions)),
                  ],
                )
              else ...[
                _buildExamsSection(context, s, exams),
                const SizedBox(height: 16),
                _buildSessionsSection(context, s, sessions),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildExamsSection(BuildContext context, ChronosStore s, List<StudyExam> exams) {
    return BentoCard(
      accent: ChronosColors.rose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Esami in Calendario',
            subtitle: 'Sincronizzati in Agenda come eventi',
            trailing: IconButton.outlined(
              onPressed: () => _showAddExamDialog(context, s),
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          if (exams.isEmpty)
            EmptyStateCard(
              icon: Icons.school_outlined,
              title: 'Nessun esame salvato',
              subtitle: 'Inserisci le date d’appello per tenere il conto alla rovescia e vederle in Agenda.',
              accent: ChronosColors.rose,
              actionLabel: 'Aggiungi esame',
              onAction: () => _showAddExamDialog(context, s),
            )
          else
            for (final ex in exams)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _examCard(s, ex),
              ),
        ],
      ),
    );
  }

  Widget _examCard(ChronosStore s, StudyExam ex) {
    final days = _daysUntil(ex.dateIso);
    final countdown = days < 0 ? 'Passato' : (days == 0 ? 'Oggi' : '-$days gg');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: ChronosColors.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ChronosColors.rose.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(ex.name, style: ChronosText.sans(14.5, weight: FontWeight.w700)),
              ),
              ChronosPill(label: countdown, color: ChronosColors.rose, filled: days >= 0 && days <= 7),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.textMuted),
                onPressed: () => s.deleteStudyExam(ex.id),
              ),
            ],
          ),
          Text(
            '${ex.dateIso}${ex.time != null ? ' · ${ex.time}' : ''} · ${ex.cfu} CFU',
            style: ChronosText.mono(11.5, color: ChronosColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Preparazione', style: ChronosText.sans(11.5, color: ChronosColors.textMuted)),
              const Spacer(),
              Text('${(ex.progress * 100).round()}%', style: ChronosText.mono(11.5, color: ChronosColors.gold)),
            ],
          ),
          Slider(
            value: ex.progress.clamp(0.0, 1.0),
            activeColor: ChronosColors.gold,
            onChanged: (v) {
              ex.progress = v;
              ex.updatedAt = DateTime.now().millisecondsSinceEpoch;
              s.persist();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSessionsSection(
    BuildContext context,
    ChronosStore s,
    List<StudySession> sessions,
  ) {
    return BentoCard(
      accent: ChronosColors.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Sessioni di Studio',
            subtitle: 'Durata, materia e appunti persistenti · collegate a Oggi',
            trailing: IconButton.outlined(
              onPressed: () => _showAddSessionDialog(context, s),
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          if (sessions.isEmpty)
            EmptyStateCard(
              icon: Icons.auto_stories_rounded,
              title: 'Nessuna sessione pianificata',
              subtitle: 'Registra cosa studi, per quanto tempo e gli appunti chiave da ricordare.',
              accent: ChronosColors.gold,
              actionLabel: 'Nuova sessione',
              onAction: () => _showAddSessionDialog(context, s),
            )
          else
            for (final ss in sessions)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _sessionTile(s, ss),
              ),
        ],
      ),
    );
  }

  Widget _sessionTile(ChronosStore s, StudySession ss) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: ss.done
            ? ChronosColors.surfaceLow
            : ChronosColors.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ss.done
              ? ChronosColors.ghostBorder(0.08)
              : ChronosColors.gold.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => s.toggleStudySessionDone(ss.id),
                child: Icon(
                  ss.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: ss.done ? ChronosColors.gold : ChronosColors.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ss.course} · ${ss.topic}',
                      style: ChronosText.sans(
                        14,
                        weight: FontWeight.w700,
                        color: ss.done ? ChronosColors.textMuted : ChronosColors.text,
                      ).copyWith(decoration: ss.done ? TextDecoration.lineThrough : null),
                    ),
                    Text(
                      '${ss.dateIso}${ss.time != null ? ' · ${ss.time}' : ''} · ${ss.durationMins} min',
                      style: ChronosText.mono(11.5, color: ChronosColors.gold),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => s.deleteStudySession(ss.id),
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.textMuted),
              ),
            ],
          ),
          if (ss.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: ChronosColors.surfaceLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                ss.notes,
                style: ChronosText.sans(12.5, color: ChronosColors.textSecondary, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showAddExamDialog(BuildContext context, ChronosStore s) async {
    final nameCtrl = TextEditingController();
    final cfuCtrl = TextEditingController(text: '9');
    String dateIso = s.todayIso;
    String? timeStr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Nuovo Esame', style: ChronosText.serif(19)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Materia / Esame'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cfuCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'CFU'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.now().add(const Duration(days: 14)),
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (p != null) setS(() => dateIso = ChronosStore.isoOf(p));
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 15),
                      label: Text(dateIso, style: ChronosText.mono(12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 9, minute: 0));
                        if (t != null) {
                          setS(() => timeStr = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                        }
                      },
                      icon: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text(timeStr ?? 'Ora opz.', style: ChronosText.mono(12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                s.addStudyExam(
                  name: nameCtrl.text.trim(),
                  dateIso: dateIso,
                  time: timeStr,
                  cfu: int.tryParse(cfuCtrl.text) ?? 9,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Salva Esame'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddSessionDialog(BuildContext context, ChronosStore s) async {
    final courseCtrl = TextEditingController();
    final topicCtrl = TextEditingController();
    final durationCtrl = TextEditingController(text: '60');
    final notesCtrl = TextEditingController();
    String dateIso = s.todayIso;
    String? timeStr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Nuova Sessione Studio', style: ChronosText.serif(19)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: courseCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Materia (es. Fisiologia)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: topicCtrl,
                  decoration: const InputDecoration(labelText: 'Argomento studiato'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: durationCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Durata (minuti)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2035),
                          );
                          if (p != null) setS(() => dateIso = ChronosStore.isoOf(p));
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(dateIso, style: ChronosText.mono(12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.now());
                          if (t != null) {
                            setS(() => timeStr = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                          }
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 15),
                        label: Text(timeStr ?? 'Ora opz.', style: ChronosText.mono(12)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Note e punti chiave'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                if (courseCtrl.text.trim().isEmpty) return;
                s.addStudySession(
                  course: courseCtrl.text.trim(),
                  topic: topicCtrl.text.trim().isEmpty ? 'Ripasso' : topicCtrl.text.trim(),
                  durationMins: int.tryParse(durationCtrl.text) ?? 60,
                  notes: notesCtrl.text.trim(),
                  dateIso: dateIso,
                  time: timeStr,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Salva Sessione'),
            ),
          ],
        ),
      ),
    );
  }
}
