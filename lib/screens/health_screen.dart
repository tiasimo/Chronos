import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/anatomy_and_charts.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  String _hrPeriod = 'day';
  bool _syncingWatch = false;

  Future<void> _syncWatch() async {
    setState(() => _syncingWatch = true);
    final ok = await widget.store.syncWatchUltra();
    if (!mounted) return;
    setState(() => _syncingWatch = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Dati Samsung Galaxy Watch Ultra 2 aggiornati da Health Connect.'
              : 'Health Connect non ha restituito nuove letture su questo dispositivo (sul Tab si aggiornano via Cloud Sync dal tuo S26 Ultra).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final log = s.todayHealth;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;
    final showHr = s.subWidgets['watchHeartRate'] != false;
    final showBia = s.subWidgets['watchBiaSpo2'] != false;
    final showSteps = s.subWidgets['watchSteps'] != false;
    final showSleep = s.subWidgets['watchSleep'] != false;
    final stepPct = (log.steps / (s.stepsGoal <= 0 ? 10000 : s.stepsGoal)).clamp(0.0, 1.0);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'health',
          title: 'Salute & Watch',
          subtitle: log.fromWatch
              ? 'Sincronizzato con Galaxy Watch Ultra 2 · ${log.dateIso}'
              : 'Samsung Health Connect · ${log.dateIso}',
          unifiedTheme: s.unifiedTheme,
          progress: stepPct,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: log.steps > 0 ? '${log.steps} passi' : 'Watch Ultra 2',
          onHotspotTap: _syncWatch,
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: _syncingWatch ? 'Sincronizzo Watch...' : 'Sync Watch Ultra 2',
                  icon: Icons.watch_rounded,
                  color: ChronosColors.teal,
                  filled: true,
                  onTap: _syncingWatch ? null : _syncWatch,
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: 'Acqua ${log.waterGlasses}/${s.waterGoal}',
                  icon: Icons.water_drop_rounded,
                  color: ChronosColors.primaryLight,
                  onTap: () {
                    log.waterGlasses += 1;
                    log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                    s.persist();
                  },
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (showSteps) ...[
                _buildStepsCard(s, stepPct),
                const SizedBox(height: 14),
              ],
              if (showHr) ...[
                HeartRateAreaChart(
                  period: _hrPeriod,
                  onPeriodChanged: (p) => setState(() => _hrPeriod = p),
                  samples: s.hrSeriesFor(_hrPeriod),
                  liveBpm: log.heartRateNow,
                  restingBpm: log.restingHr,
                ),
                const SizedBox(height: 14),
              ],
              if (showBia) ...[
                _buildWatchMetricsGrid(log),
                const SizedBox(height: 14),
              ],
              if (isTablet)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: PouringWaterCard(
                        glasses: log.waterGlasses,
                        goal: s.waterGoal,
                        animate: s.subWidgets['livingParticles'] != false,
                        onAdd: () {
                          log.waterGlasses += 1;
                          log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                          s.awardXp(10, 'RES');
                          s.persist();
                        },
                        onRemove: () {
                          if (log.waterGlasses > 0) {
                            log.waterGlasses -= 1;
                            log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                            s.persist();
                          }
                        },
                      ),
                    ),
                    if (showSleep) ...[
                      const SizedBox(width: 14),
                      Expanded(
                        child: DraggableSleepMoonCard(
                          sleepHours: log.sleepHours,
                          onChanged: (v) {
                            log.sleepHours = v;
                            log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                            s.persist();
                          },
                        ),
                      ),
                    ],
                  ],
                )
              else ...[
                PouringWaterCard(
                  glasses: log.waterGlasses,
                  goal: s.waterGoal,
                  animate: s.subWidgets['livingParticles'] != false,
                  onAdd: () {
                    log.waterGlasses += 1;
                    log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                    s.awardXp(10, 'RES');
                    s.persist();
                  },
                  onRemove: () {
                    if (log.waterGlasses > 0) {
                      log.waterGlasses -= 1;
                      log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                      s.persist();
                    }
                  },
                ),
                if (showSleep) ...[
                  const SizedBox(height: 14),
                  DraggableSleepMoonCard(
                    sleepHours: log.sleepHours,
                    onChanged: (v) {
                      log.sleepHours = v;
                      log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                      s.persist();
                    },
                  ),
                ],
              ],
              const SizedBox(height: 14),
              _buildMoodEnergyCard(s),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildStepsCard(ChronosStore s, double pct) {
    final log = s.todayHealth;
    return BentoCard(
      accent: ChronosColors.teal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_walk_rounded, color: ChronosColors.teal, size: 20),
              const SizedBox(width: 8),
              Text('Passi Giornalieri', style: ChronosText.serif(16)),
              const Spacer(),
              Text(
                '${log.steps} / ${s.stepsGoal}',
                style: ChronosText.mono(15, color: ChronosColors.teal),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: ChronosColors.surfaceHighest,
              valueColor: const AlwaysStoppedAnimation(ChronosColors.teal),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            log.steps == 0
                ? 'Tocca "Sync Watch Ultra 2" per leggere i passi da Samsung Health Connect.'
                : '${(pct * 100).round()}% dell’obiettivo · ${log.activeKcal} kcal attive',
            style: ChronosText.sans(12, color: ChronosColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildWatchMetricsGrid(DailyHealthLog log) {
    final cards = [
      ('HR Riposo', log.restingHr > 0 ? '${log.restingHr} bpm' : '—', Icons.favorite_border_rounded, ChronosColors.rose),
      ('HRV', log.hrvMs > 0 ? '${log.hrvMs} ms' : '—', Icons.monitor_heart_outlined, ChronosColors.primaryLight),
      ('SpO2', log.spo2Pct > 0 ? '${log.spo2Pct}%' : '—', Icons.air_rounded, ChronosColors.teal),
      ('Kcal Attive', log.activeKcal > 0 ? '${log.activeKcal}' : '—', Icons.local_fire_department_outlined, ChronosColors.gold),
      ('Massa Grassa', log.bodyFatPct > 0 ? '${log.bodyFatPct.toStringAsFixed(1)}%' : '—', Icons.accessibility_new_rounded, ChronosColors.primary),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: cards.map((c) {
        return SizedBox(
          width: 158,
          child: BentoCard(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(c.$3, size: 17, color: c.$4),
                const SizedBox(height: 8),
                Text(c.$1, style: ChronosText.sans(11.5, color: ChronosColors.textMuted)),
                const SizedBox(height: 2),
                Text(c.$2, style: ChronosText.mono(16, color: ChronosColors.text)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMoodEnergyCard(ChronosStore s) {
    final log = s.todayHealth;
    const moods = [
      (1, Icons.sentiment_very_dissatisfied_rounded, 'Basso'),
      (2, Icons.sentiment_dissatisfied_rounded, 'Stanco'),
      (3, Icons.sentiment_neutral_rounded, 'Neutro'),
      (4, Icons.sentiment_satisfied_rounded, 'Bene'),
      (5, Icons.sentiment_very_satisfied_rounded, 'Top'),
    ];
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Umore & Energia', style: ChronosText.serif(16)),
              const Spacer(),
              Text('Energia ${log.energy.round()}%', style: ChronosText.mono(12, color: ChronosColors.gold)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: moods.map((m) {
              final sel = log.mood == m.$1;
              return GestureDetector(
                onTap: () {
                  log.mood = m.$1;
                  log.updatedAt = DateTime.now().millisecondsSinceEpoch;
                  s.persist();
                },
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: sel ? ChronosColors.teal.withValues(alpha: 0.2) : ChronosColors.surfaceHigh,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sel ? ChronosColors.teal : ChronosColors.ghostBorder(0.1),
                        ),
                      ),
                      child: Icon(m.$2, size: 20, color: sel ? ChronosColors.teal : ChronosColors.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(m.$3, style: ChronosText.sans(10.5, color: sel ? ChronosColors.teal : ChronosColors.textMuted)),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Slider(
            value: log.energy.clamp(0.0, 100.0),
            min: 0,
            max: 100,
            activeColor: ChronosColors.gold,
            onChanged: (v) {
              log.energy = v;
              log.updatedAt = DateTime.now().millisecondsSinceEpoch;
              s.persist();
            },
          ),
        ],
      ),
    );
  }
}
