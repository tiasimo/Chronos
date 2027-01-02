import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/anatomy_and_charts.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class GymScreen extends StatefulWidget {
  const GymScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<GymScreen> createState() => _GymScreenState();
}

class _GymScreenState extends State<GymScreen> {
  String _tab = 'workout'; // 'workout' | 'anatomy'
  Timer? _restTimer;
  int _restSeconds = 0;

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  void _startRest([int seconds = 90]) {
    _restTimer?.cancel();
    setState(() => _restSeconds = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_restSeconds <= 1) {
        t.cancel();
        HapticFeedback.mediumImpact();
        if (mounted) setState(() => _restSeconds = 0);
      } else {
        if (mounted) setState(() => _restSeconds -= 1);
      }
    });
  }

  Set<String> _trainedMusclesThisWeek(ChronosStore s) {
    final set = <String>{};
    for (final p in s.activeWorkoutPlans) {
      if (p.trainedThisWeek) {
        for (final ex in p.exercises) {
          set.add(ex.muscle);
        }
      } else {
        for (final ex in p.exercises) {
          if (ex.sets.any((st) => st.done)) set.add(ex.muscle);
        }
      }
    }
    return set;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final plans = s.activeWorkoutPlans;
    final plan = s.currentPlan;
    final trainedCount = plans.where((p) => p.trainedThisWeek).length;
    final progress = plans.isEmpty ? 0.0 : trainedCount / plans.length;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'gym',
          title: 'Arena Palestra',
          subtitle: 'Settimana ${s.lastWorkoutWeekKey} · Reset automatico ogni lunedì',
          unifiedTheme: s.unifiedTheme,
          progress: progress,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: plans.isEmpty ? 'Crea scheda' : '$trainedCount/${plans.length} completate',
          onHotspotTap: () {
            if (plans.isEmpty) _showPlanModal(context, s);
          },
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: '+ Nuova Scheda',
                  icon: Icons.add_rounded,
                  color: const Color(0xFF60A5FA),
                  filled: true,
                  onTap: () => _showPlanModal(context, s),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: 'Schede',
                  color: const Color(0xFF60A5FA),
                  filled: _tab == 'workout',
                  onTap: () => setState(() => _tab = 'workout'),
                ),
                const SizedBox(width: 6),
                ChronosPill(
                  label: 'Anatomia (11+Cardio)',
                  color: ChronosColors.teal,
                  filled: _tab == 'anatomy',
                  onTap: () => setState(() => _tab = 'anatomy'),
                ),
                const SizedBox(width: 6),
                ChronosPill(
                  label: 'Reset settimana',
                  icon: Icons.restart_alt_rounded,
                  color: ChronosColors.textSecondary,
                  onTap: () => s.resetWeeklyWorkouts(),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (_restSeconds > 0) ...[
                _buildRestBanner(),
                const SizedBox(height: 14),
              ],
              if (_tab == 'anatomy')
                MuscleAnatomyView(activeMuscles: _trainedMusclesThisWeek(s))
              else if (plans.isEmpty)
                EmptyStateCard(
                  icon: Icons.fitness_center_rounded,
                  title: 'Nessuna scheda allenamento',
                  subtitle: 'Crea la tua prima scheda personalizzata scegliendo tra tutti gli 11 gruppi muscolari + Cardio.',
                  accent: const Color(0xFF60A5FA),
                  actionLabel: 'Crea prima scheda',
                  onAction: () => _showPlanModal(context, s),
                )
              else ...[
                // Selettore schede settimanali
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(plans.length, (i) {
                      final p = plans[i];
                      final selected = i == s.activePlanIndex.clamp(0, plans.length - 1);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChronosPill(
                          label: p.name,
                          icon: p.trainedThisWeek
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: p.trainedThisWeek
                              ? ChronosColors.teal
                              : const Color(0xFF60A5FA),
                          filled: selected,
                          onTap: () {
                            s.activePlanIndex = i;
                            s.persist(syncCloud: false);
                          },
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 14),
                if (plan != null) _buildActivePlan(context, s, plan),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildRestBanner() {
    final mm = (_restSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_restSeconds % 60).toString().padLeft(2, '0');
    return BentoCard(
      accent: ChronosColors.teal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.timer_rounded, color: ChronosColors.teal),
          const SizedBox(width: 10),
          Text('Recupero attivo', style: ChronosText.sans(13.5, weight: FontWeight.w600)),
          const Spacer(),
          Text('$mm:$ss', style: ChronosText.mono(18, color: ChronosColors.teal)),
          const SizedBox(width: 10),
          TextButton(
            onPressed: () {
              _restTimer?.cancel();
              setState(() => _restSeconds = 0);
            },
            child: const Text('Salta'),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePlan(BuildContext context, ChronosStore s, WorkoutPlan plan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BentoCard(
          accent: const Color(0xFF60A5FA),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(plan.name, style: ChronosText.serif(20)),
                        if (plan.tag.isNotEmpty)
                          Text(plan.tag, style: ChronosText.sans(12.5, color: ChronosColors.textMuted)),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'Aggiungi esercizio',
                    onPressed: () => _showAddExerciseDialog(context, s, plan),
                    icon: const Icon(Icons.add_rounded, size: 18),
                  ),
                  const SizedBox(width: 6),
                  IconButton.outlined(
                    tooltip: 'Elimina scheda',
                    onPressed: () => s.deleteWorkoutPlan(plan.id),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.rose),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        plan.trainedThisWeek = !plan.trainedThisWeek;
                        plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
                        if (plan.trainedThisWeek) {
                          s.awardXp(120, 'FOR');
                          s.addItem(
                            ChronosItem(
                              id: 'gym_${plan.id}_${s.todayIso}',
                              kind: ItemKind.event,
                              title: 'Allenamento: ${plan.name}',
                              subtitle: '${plan.exercises.length} esercizi completati',
                              dateIso: s.todayIso,
                              time: '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                              sourceModule: 'gym',
                              colorHex: 0xFF60A5FA,
                              xp: 120,
                              stat: 'FOR',
                            ),
                          );
                        } else {
                          s.persist();
                        }
                      },
                      icon: Icon(plan.trainedThisWeek ? Icons.check_circle_rounded : Icons.bolt_rounded, size: 18),
                      label: Text(plan.trainedThisWeek ? 'Completata questa settimana' : 'Completa & registra in Agenda'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (plan.exercises.isEmpty)
          EmptyStateCard(
            icon: Icons.add_circle_outline_rounded,
            title: 'Scheda vuota',
            subtitle: 'Aggiungi gli esercizi (tutti gli 11 muscoli + Cardio).',
            accent: const Color(0xFF60A5FA),
            actionLabel: 'Aggiungi esercizio',
            onAction: () => _showAddExerciseDialog(context, s, plan),
          )
        else
          for (final ex in plan.exercises)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildExerciseCard(s, plan, ex),
            ),
      ],
    );
  }

  Widget _buildExerciseCard(ChronosStore s, WorkoutPlan plan, WorkoutExercise ex) {
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ex.name, style: ChronosText.sans(15, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(ex.muscleLabel, style: ChronosText.sans(12, color: const Color(0xFF60A5FA))),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Aggiungi serie',
                onPressed: () {
                  final last = ex.sets.isNotEmpty ? ex.sets.last : WorkoutSet(weight: 20, reps: 10);
                  ex.sets.add(WorkoutSet(weight: last.weight, reps: last.reps));
                  plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
                  s.persist();
                },
                icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Rimuovi esercizio',
                onPressed: () {
                  plan.exercises.removeWhere((e) => e.id == ex.id);
                  plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
                  s.persist();
                },
                icon: const Icon(Icons.close_rounded, size: 19, color: ChronosColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < ex.sets.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _setRow(s, plan, ex, ex.sets[i], i),
            ),
        ],
      ),
    );
  }

  Widget _setRow(
    ChronosStore s,
    WorkoutPlan plan,
    WorkoutExercise ex,
    WorkoutSet st,
    int index,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: st.done
            ? ChronosColors.teal.withValues(alpha: 0.12)
            : ChronosColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: st.done ? ChronosColors.teal.withValues(alpha: 0.4) : ChronosColors.ghostBorder(0.08),
        ),
      ),
      child: Row(
        children: [
          Text('S${index + 1}', style: ChronosText.mono(12, color: ChronosColors.textMuted)),
          const SizedBox(width: 10),
          _miniStepper(
            label: ex.isCardio ? '${st.weight.round()} min' : '${st.weight.toStringAsFixed(st.weight % 1 == 0 ? 0 : 1)} kg',
            onMinus: () {
              st.weight = (st.weight - (ex.isCardio ? 5 : 2.5)).clamp(0, 500);
              plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
              s.persist();
            },
            onPlus: () {
              st.weight = (st.weight + (ex.isCardio ? 5 : 2.5)).clamp(0, 500);
              plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
              s.persist();
            },
          ),
          const SizedBox(width: 8),
          _miniStepper(
            label: ex.isCardio ? 'Lv ${st.reps}' : '${st.reps} rep',
            onMinus: () {
              st.reps = (st.reps - 1).clamp(1, 200);
              plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
              s.persist();
            },
            onPlus: () {
              st.reps = (st.reps + 1).clamp(1, 200);
              plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
              s.persist();
            },
          ),
          const Spacer(),
          IconButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              st.done = !st.done;
              plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
              if (st.done) {
                s.awardXp(15, 'FOR');
                _startRest(90);
              }
              s.persist();
            },
            icon: Icon(
              st.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              color: st.done ? ChronosColors.teal : ChronosColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStepper({
    required String label,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: ChronosColors.surfaceLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onMinus,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Icon(Icons.remove_rounded, size: 15),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(label, style: ChronosText.mono(12)),
          ),
          InkWell(
            onTap: onPlus,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Icon(Icons.add_rounded, size: 15),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPlanModal(BuildContext context, ChronosStore s) async {
    final nameCtrl = TextEditingController();
    final tagCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Nuova Scheda Allenamento', style: ChronosText.serif(19)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nome scheda (es. Push A, Leg Day)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: tagCtrl,
              decoration: const InputDecoration(labelText: 'Descrizione / Focus (opzionale)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              s.addWorkoutPlan(
                WorkoutPlan(
                  id: 'wp_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  tag: tagCtrl.text.trim(),
                  exercises: [],
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Crea'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddExerciseDialog(
    BuildContext context,
    ChronosStore s,
    WorkoutPlan plan,
  ) async {
    final nameCtrl = TextEditingController();
    final weightCtrl = TextEditingController(text: '20');
    final repsCtrl = TextEditingController(text: '10');
    final setsCtrl = TextEditingController(text: '3');
    String selectedMuscle = kMuscleGroups.first.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Aggiungi Esercizio', style: ChronosText.serif(19)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nome esercizio'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedMuscle,
                  decoration: const InputDecoration(labelText: 'Gruppo muscolare (11 + Cardio)'),
                  items: kMuscleGroups
                      .map((m) => DropdownMenuItem(value: m.id, child: Text(m.label)))
                      .toList(),
                  onChanged: (v) => setS(() => selectedMuscle = v ?? kMuscleGroups.first.id),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: setsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Serie'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: repsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: selectedMuscle == 'cardio' ? 'Livello' : 'Ripetizioni',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: selectedMuscle == 'cardio' ? 'Minuti' : 'Kg',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final setsCount = (int.tryParse(setsCtrl.text) ?? 3).clamp(1, 12);
                final w = double.tryParse(weightCtrl.text.replaceAll(',', '.')) ?? 0;
                final r = int.tryParse(repsCtrl.text) ?? 10;
                plan.exercises.add(
                  WorkoutExercise(
                    id: 'ex_${DateTime.now().millisecondsSinceEpoch}',
                    name: name,
                    muscle: selectedMuscle,
                    muscleLabel: muscleLabelFor(selectedMuscle),
                    isCardio: selectedMuscle == 'cardio',
                    sets: List.generate(setsCount, (_) => WorkoutSet(weight: w, reps: r)),
                  ),
                );
                plan.updatedAt = DateTime.now().millisecondsSinceEpoch;
                s.persist();
                Navigator.pop(ctx);
              },
              child: const Text('Aggiungi'),
            ),
          ],
        ),
      ),
    );
  }
}
