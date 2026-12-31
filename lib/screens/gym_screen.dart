import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/anatomy_and_charts.dart';
import '../widgets/glass_card.dart';

const _allMuscles = <Map<String, String>>[
  {'key': 'chest', 'label': 'Pettorali'},
  {'key': 'back', 'label': 'Dorsali & Trapezi'},
  {'key': 'shoulders', 'label': 'Spalle / Deltoidi'},
  {'key': 'biceps', 'label': 'Bicipiti'},
  {'key': 'triceps', 'label': 'Tricipiti'},
  {'key': 'forearms', 'label': 'Avambracci'},
  {'key': 'abs', 'label': 'Addome / Core'},
  {'key': 'quads', 'label': 'Quadricipiti'},
  {'key': 'hamstrings', 'label': 'Femorali'},
  {'key': 'glutes', 'label': 'Glutei'},
  {'key': 'calves', 'label': 'Polpacci'},
  {'key': 'cardio', 'label': 'Sessione Cardio'},
];

class GymScreen extends StatefulWidget {
  const GymScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<GymScreen> createState() => _GymScreenState();
}

class _GymScreenState extends State<GymScreen> {
  int _tab = 0; // 0=Allenamento, 1=Anatomia, 2=PR
  bool _showBuilder = false;

  // Timer recupero
  int _restSeconds = 0;
  Timer? _timer;

  // Builder nuova scheda / esercizio
  final _newPlanCtrl = TextEditingController();
  final _exNameCtrl = TextEditingController();
  final _exSetsCtrl = TextEditingController(text: '4');
  final _exRepsCtrl = TextEditingController(text: '8');
  final _exWeightCtrl = TextEditingController(text: '60');
  String _selectedMuscle = 'chest';

  // Data/ora per log in Agenda
  String _logDateIso = ChronosStore.isoOf(DateTime.now());
  String? _logTime;

  @override
  void dispose() {
    _timer?.cancel();
    _newPlanCtrl.dispose();
    _exNameCtrl.dispose();
    _exSetsCtrl.dispose();
    _exRepsCtrl.dispose();
    _exWeightCtrl.dispose();
    super.dispose();
  }

  void _startRest(int seconds) {
    _timer?.cancel();
    setState(() => _restSeconds = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_restSeconds <= 1) {
        t.cancel();
        setState(() => _restSeconds = 0);
      } else {
        setState(() => _restSeconds--);
      }
    });
  }

  void _createNewPlan() {
    final name = _newPlanCtrl.text.trim();
    if (name.isEmpty) return;
    final store = widget.store;
    store.workoutPlans.add(
      WorkoutPlan(
        id: 'p_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        tag: 'Scheda Personalizzata',
        exercises: [],
      ),
    );
    store.activePlanIndex = store.workoutPlans.length - 1;
    _newPlanCtrl.clear();
    store.persist();
  }

  void _addExerciseToActivePlan() {
    final name = _exNameCtrl.text.trim();
    final activePlan = widget.store.currentPlan;
    if (name.isEmpty || activePlan == null) return;
    final setsCount = (int.tryParse(_exSetsCtrl.text) ?? 3).clamp(1, 12);
    final reps = (int.tryParse(_exRepsCtrl.text) ?? 10).clamp(1, 120);
    final weight = double.tryParse(_exWeightCtrl.text.replaceAll(',', '.')) ?? 0;
    final muscleInfo = _allMuscles.firstWhere((m) => m['key'] == _selectedMuscle);
    final isCardio = _selectedMuscle == 'cardio';

    activePlan.exercises.add(
      WorkoutExercise(
        id: 'ex_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        muscle: _selectedMuscle,
        muscleLabel: muscleInfo['label']!,
        isCardio: isCardio,
        lastPr: weight,
        sets: List.generate(setsCount, (_) => WorkoutSet(weight: weight, reps: reps)),
      ),
    );
    _exNameCtrl.clear();
    widget.store.persist();
  }

  void _logSessionToAgenda() {
    final store = widget.store;
    final plan = store.currentPlan;
    if (plan == null) return;
    plan.trainedThisWeek = true;
    final exSummary = plan.exercises.map((e) => e.name).take(4).join(', ');
    store.addEvent(
      ChronosEvent(
        id: 'gym_${DateTime.now().millisecondsSinceEpoch}',
        title: plan.name,
        subtitle: 'Palestra · ${plan.exercises.length} esercizi',
        dateIso: _logDateIso,
        time: _logTime,
        notes: 'Scheda completata: $exSummary',
        sourceModule: 'gym',
        colorHex: 0xFF38BDF8,
        done: true,
        xp: 120,
        stat: 'FOR',
      ),
    );
    store.awardXp(120, 'FOR');
    store.persist();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${plan.name} registrato in Agenda ($_logDateIso)!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final plan = store.currentPlan;
    final trainedCount = store.workoutPlans.where((p) => p.trainedThisWeek).length;

    // Muscoli allenati nella settimana (da tutte le schede completate o serie fatte)
    final trainedMuscles = <String>{};
    for (final p in store.workoutPlans) {
      for (final ex in p.exercises) {
        if (p.trainedThisWeek || ex.sets.any((s) => s.done)) {
          trainedMuscles.add(ex.muscle);
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'System · Solo Leveling',
          title: 'Palestra & Schede',
          subtitle: 'Reset automatico ogni lunedì · $trainedCount/${store.workoutPlans.length} schede completate questa settimana',
          accent: ChronosColors.sky,
          trailing: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ChronosColors.sky,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => setState(() => _showBuilder = !_showBuilder),
            icon: Icon(_showBuilder ? Icons.close_rounded : Icons.tune_rounded, size: 17),
            label: Text(_showBuilder ? 'Chiudi' : 'Crea / Modifica'),
          ),
        ),
        const SizedBox(height: 12),

        // Banner stato settimanale + Reset manuale
        MonarchCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.autorenew_rounded, color: ChronosColors.sky, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Settimana ${store.lastWorkoutWeekKey} · Gli allenamenti si azzerano in automatico ogni settimana',
                  style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                ),
              ),
              TextButton(
                onPressed: store.resetWeeklyWorkouts,
                child: const Text('Reset ora'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Selettore Schede con spunta settimanale
        if (store.workoutPlans.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: store.workoutPlans.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final p = store.workoutPlans[i];
                final selected = i == store.activePlanIndex;
                return ChoiceChip(
                  selected: selected,
                  avatar: Icon(
                    p.trainedThisWeek
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: p.trainedThisWeek ? ChronosColors.emerald : ChronosColors.textDim,
                  ),
                  label: Text(p.name),
                  selectedColor: ChronosColors.sky.withValues(alpha: 0.25),
                  side: BorderSide(
                    color: selected
                        ? ChronosColors.sky
                        : p.trainedThisWeek
                            ? ChronosColors.emerald.withValues(alpha: 0.45)
                            : ChronosColors.stroke,
                  ),
                  onSelected: (_) {
                    store.activePlanIndex = i;
                    store.persist();
                  },
                );
              },
            ),
          )
        else
          MonarchCard(
            highlight: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nessuna scheda creata',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Crea la tua prima scheda personalizzata (es. Push Day, Pull Day, Leg Day) e aggiungi i tuoi esercizi.',
                  style: TextStyle(fontSize: 12.5, color: ChronosColors.textDim),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: ChronosColors.sky, foregroundColor: Colors.black),
                  onPressed: () => setState(() => _showBuilder = true),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Crea la tua prima scheda'),
                ),
              ],
            ),
          ),

        // Editor / Creatore Scheda con TUTTI i gruppi muscolari + Cardio
        if (_showBuilder) ...[
          const SizedBox(height: 14),
          MonarchCard(
            highlight: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CREA NUOVA SCHEDA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: ChronosColors.sky,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newPlanCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Es. Push Day, Leg Day, Braccia & Core, Cardio HIIT...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.sky, foregroundColor: Colors.black),
                      onPressed: _createNewPlan,
                      child: const Text('Crea'),
                    ),
                  ],
                ),
                if (plan != null) ...[
                  const Divider(height: 24, color: Colors.white12),
                  Text(
                    'AGGIUNGI ESERCIZIO A "${plan.name.toUpperCase()}"',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: ChronosColors.accentHot,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _exNameCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Nome esercizio (es. Panca Piana, Squat, Curl EZ, Corsa 30m...)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedMuscle,
                    dropdownColor: ChronosColors.surface,
                    decoration: const InputDecoration(labelText: 'Gruppo muscolare / Cardio'),
                    items: _allMuscles
                        .map((m) => DropdownMenuItem(
                              value: m['key'],
                              child: Text(m['label']!),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedMuscle = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _exSetsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Serie'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _exRepsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: _selectedMuscle == 'cardio' ? 'Minuti' : 'Reps',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _exWeightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: _selectedMuscle == 'cardio' ? 'Km / Liv.' : 'Kg',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.accent),
                      onPressed: _addExerciseToActivePlan,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Aggiungi esercizio alla scheda'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Allenamento')),
            ButtonSegment(value: 1, label: Text('Anatomia')),
            ButtonSegment(value: 2, label: Text('PR & Curve')),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: 14),

        if (_tab == 0) ...[
          // Timer recupero rapido
          MonarchCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.timer_rounded, color: ChronosColors.sky, size: 20),
                const SizedBox(width: 8),
                Text(
                  _restSeconds > 0
                      ? 'Recupero: ${_restSeconds ~/ 60}:${(_restSeconds % 60).toString().padLeft(2, '0')}'
                      : 'Timer Recupero',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                for (final sec in [60, 90, 120]) ...[
                  TextButton(
                    onPressed: () => _startRest(sec),
                    child: Text('${sec}s'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (plan == null || plan.exercises.isEmpty)
            const MonarchCard(
              child: Center(
                child: Text(
                  'Nessun esercizio presente. Premi "Crea / Modifica" in alto per creare una scheda e aggiungere esercizi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ChronosColors.textDim),
                ),
              ),
            )
          else ...[
            ...plan.exercises.map((ex) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MonarchCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ex.name,
                                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 4),
                                  ChronosPill(
                                    label: ex.muscleLabel,
                                    color: ex.isCardio ? ChronosColors.emerald : ChronosColors.sky,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Rimuovi esercizio',
                              onPressed: () {
                                plan.exercises.removeWhere((e) => e.id == ex.id);
                                store.persist();
                              },
                              icon: const Icon(Icons.delete_outline_rounded, size: 19, color: ChronosColors.textFaint),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(ex.sets.length, (idx) {
                          final s = ex.sets[idx];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '#${idx + 1}',
                                    style: const TextStyle(color: ChronosColors.textDim, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    s.weight = (s.weight - 2.5).clamp(0, 500);
                                    store.persist();
                                  },
                                  icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                                ),
                                Text(
                                  ex.isCardio ? '${s.weight.toStringAsFixed(1)} km' : '${s.weight.toStringAsFixed(1)} kg',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    s.weight += 2.5;
                                    store.persist();
                                  },
                                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                                ),
                                const Spacer(),
                                Text(
                                  ex.isCardio ? '${s.reps} min' : '× ${s.reps} reps',
                                  style: const TextStyle(color: ChronosColors.textDim, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(width: 8),
                                Checkbox(
                                  value: s.done,
                                  activeColor: ChronosColors.sky,
                                  checkColor: Colors.black,
                                  onChanged: (v) {
                                    s.done = v == true;
                                    if (s.done) _startRest(90);
                                    store.persist();
                                  },
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                )),

            // Registra in Agenda con data + ora opzionale
            MonarchCard(
              highlight: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REGISTRA ALLENAMENTO IN AGENDA & OGGI',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.sky, letterSpacing: 1.1),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.tryParse(_logDateIso) ?? DateTime.now(),
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2032),
                          );
                          if (picked != null) setState(() => _logDateIso = ChronosStore.isoOf(picked));
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(_logDateIso),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                          if (t != null) {
                            setState(() => _logTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                          }
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 15),
                        label: Text(_logTime ?? 'Ora (opz.)'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ChronosColors.emerald,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: _logSessionToAgenda,
                      icon: const Icon(Icons.check_circle_rounded),
                      label: const Text('Completa & Segna in Agenda (+120 XP)'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ] else if (_tab == 1) ...[
          MonarchCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Gruppi Muscolari Attivati Questa Settimana',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                MuscleAnatomyView(trainedMuscles: trainedMuscles),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _allMuscles.map((m) {
                    final active = trainedMuscles.contains(m['key']);
                    return ChronosPill(
                      label: m['label']!,
                      color: active ? ChronosColors.sky : ChronosColors.textFaint,
                      filled: active,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ] else ...[
          if (plan == null || plan.exercises.isEmpty)
            const MonarchCard(
              child: Center(
                child: Text(
                  'Aggiungi esercizi alla tua scheda per vedere i tuoi PR e le curve di progressione.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ChronosColors.textDim),
                ),
              ),
            )
          else
            ...plan.exercises.map((ex) {
              final base = ex.lastPr > 0 ? ex.lastPr : 20.0;
              final series = [base * 0.84, base * 0.88, base * 0.91, base * 0.95, base * 0.98, base];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MonarchCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ex.name,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                          ),
                          ChronosPill(
                            label: 'PR ${base.toStringAsFixed(1)} ${ex.isCardio ? 'km' : 'kg'}',
                            color: ChronosColors.star,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      MiniSparkline(values: series, color: ChronosColors.sky),
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }
}
