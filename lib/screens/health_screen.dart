import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/chronos_store.dart';
import '../widgets/anatomy_and_charts.dart';
import '../widgets/glass_card.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  String _hrPeriod = 'day'; // day | week | month
  bool _pouring = false;
  bool _syncingWatch = false;

  void _addWater() {
    setState(() => _pouring = true);
    widget.store.waterGlasses = (widget.store.waterGlasses + 1).clamp(0, 20);
    widget.store.persist();
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _pouring = false);
    });
  }

  Future<void> _syncWatch() async {
    setState(() => _syncingWatch = true);
    final ok = await widget.store.syncWatchUltra();
    if (!mounted) return;
    setState(() => _syncingWatch = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Samsung Galaxy Watch Ultra sincronizzato via Health Connect!'
              : 'Health Connect non autorizzato o non disponibile su questo dispositivo.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final sw = store.subWidgets;

    final hrValues = _hrPeriod == 'day'
        ? store.hrDaySeries
        : (_hrPeriod == 'week' ? store.hrWeekSeries : store.hrMonthSeries);
    final hrLabels = _hrPeriod == 'day'
        ? const ['00', '04', '08', '10', '13', '16', '19', 'Ora']
        : (_hrPeriod == 'week'
            ? const ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom']
            : const ['S1', 'S2', 'S3', 'S4', 'S5', 'S6', 'S7', 'S8']);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'Pandora · Samsung Galaxy Watch Ultra',
          title: 'Salute & Biometria',
          subtitle: store.healthConnectEnabled
              ? 'Health Connect attivo · Tutti i sensori configurabili nel Profilo'
              : 'Collega Android Health Connect per leggere i dati live dal tuo Watch Ultra',
          accent: ChronosColors.emerald,
          trailing: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ChronosColors.emerald,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _syncingWatch ? null : _syncWatch,
            icon: _syncingWatch
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.watch_rounded, size: 17),
            label: const Text('Sync Watch'),
          ),
        ),
        const SizedBox(height: 14),

        // 1. Grafico Battito Cardiaco (Giornaliero / Settimanale / Mensile)
        if (sw['watchHeartRate'] != false) ...[
          ChronosGlass(
            borderColor: ChronosColors.rose.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.favorite_rounded, color: ChronosColors.rose, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Battito Cardiaco', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text(
                            store.heartRateNow > 0
                                ? 'Attuale ${store.heartRateNow} bpm · Riposo ${store.restingHr} bpm · HRV ${store.hrvMs} ms'
                                : 'Sincronizza il Galaxy Watch Ultra per leggere i battiti',
                            style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'day', label: Text('Giorno')),
                    ButtonSegment(value: 'week', label: Text('Settimana')),
                    ButtonSegment(value: 'month', label: Text('Mese')),
                  ],
                  selected: {_hrPeriod},
                  onSelectionChanged: (s) => setState(() => _hrPeriod = s.first),
                ),
                const SizedBox(height: 14),
                if (hrValues.length >= 2)
                  HeartRateAreaChart(values: hrValues, labels: hrLabels)
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'Nessun dato battito ancora sincronizzato. Premi "Sync Watch" in alto dopo aver collegato Health Connect.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ChronosColors.textDim, fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 2. Sensori Watch Ultra (Energy Score, SpO2, HRV, Stress, BIA, VO2 Max, Active kcal)
        if (sw['watchBiaSpo2'] != false) ...[
          ChronosGlass(
            borderColor: ChronosColors.cyan.withValues(alpha: 0.30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SENSORI GALAXY WATCH ULTRA',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.1),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: MediaQuery.sizeOf(context).width >= 820 ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.05,
                  children: [
                    _metricTile('Energy Score', store.readiness > 0 ? '${store.readiness}/100' : '--', ChronosColors.emerald),
                    _metricTile('SpO2 Ossigeno', store.spo2Pct > 0 ? '${store.spo2Pct}%' : '--', ChronosColors.sky),
                    _metricTile('HRV Recupero', store.hrvMs > 0 ? '${store.hrvMs} ms' : '--', ChronosColors.accent),
                    _metricTile('Stress', store.stressLevel > 0 ? '${store.stressLevel}' : '--', ChronosColors.cyan),
                    _metricTile('Massa Muscolare', store.musclePct > 0 ? '${store.musclePct}%' : '--', ChronosColors.emerald),
                    _metricTile('Massa Grassa BIA', store.bodyFatPct > 0 ? '${store.bodyFatPct}%' : '--', ChronosColors.star),
                    _metricTile('VO2 Max', store.vo2Max > 0 ? '${store.vo2Max}' : '--', ChronosColors.accentHot),
                    _metricTile('Kcal Attive', store.activeKcal > 0 ? '${store.activeKcal} kcal' : '--', ChronosColors.rose),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 3. Passi Giornalieri + Idratazione Animata
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sw['watchSteps'] != false)
              Expanded(
                child: ChronosGlass(
                  borderColor: ChronosColors.emerald.withValues(alpha: 0.30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Passi Giornalieri', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CircularProgressIndicator(
                                  value: (store.steps / store.stepsGoal).clamp(0.0, 1.0),
                                  strokeWidth: 6,
                                  backgroundColor: Colors.white12,
                                  valueColor: const AlwaysStoppedAnimation(ChronosColors.emerald),
                                ),
                                Center(
                                  child: Text(
                                    '${((store.steps / store.stepsGoal) * 100).round()}%',
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${store.steps}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                                ),
                                Text(
                                  'su ${store.stepsGoal}',
                                  style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () {
                          store.steps += 500;
                          store.persist();
                        },
                        child: const Text('+500 passi'),
                      ),
                    ],
                  ),
                ),
              ),
            if (sw['watchSteps'] != false) const SizedBox(width: 12),
            Expanded(
              child: ChronosGlass(
                borderColor: ChronosColors.sky.withValues(alpha: 0.35),
                child: Column(
                  children: [
                    const Text('Idratazione', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    AnimatedWaterGlass(
                      ratio: store.waterGlasses / store.waterGoal,
                      pouring: _pouring,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${(store.waterGlasses * 0.25).toStringAsFixed(2)}L / ${(store.waterGoal * 0.25).toStringAsFixed(1)}L',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.outlined(
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            store.waterGlasses = (store.waterGlasses - 1).clamp(0, 20);
                            store.persist();
                          },
                          icon: const Icon(Icons.remove_rounded, size: 16),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ChronosColors.sky,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          ),
                          onPressed: _addWater,
                          child: const Text('+250ml'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 4. Sonno + Nutrizione Macro
        if (sw['watchSleep'] != false || sw['nutritionMacros'] != false)
          ChronosGlass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (sw['watchSleep'] != false) ...[
                  Row(
                    children: [
                      SleepMoonArc(hours: store.sleepHours),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Qualità del Sonno', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text(
                              '${store.sleepHours.toStringAsFixed(1)} ore registrate · Recupero muscolare ottimale',
                              style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                            ),
                            const SizedBox(height: 8),
                            const Wrap(
                              spacing: 6,
                              children: [
                                ChronosPill(label: 'REM 24%', color: ChronosColors.accent),
                                ChronosPill(label: 'Profondo 22%', color: ChronosColors.cyan),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                if (sw['watchSleep'] != false && sw['nutritionMacros'] != false)
                  const Divider(height: 24, color: Colors.white12),
                if (sw['nutritionMacros'] != false) ...[
                  Row(
                    children: [
                      const Text('Nutrizione & Macro', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      Text(
                        '${store.calories} / ${store.caloriesGoal} kcal',
                        style: const TextStyle(color: ChronosColors.star, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _macroBar('Proteine', store.protein, store.proteinGoal, ChronosColors.emerald),
                  const SizedBox(height: 8),
                  _macroBar('Carboidrati', store.carbs, store.carbsGoal, ChronosColors.sky),
                  const SizedBox(height: 8),
                  _macroBar('Grassi', store.fats, store.fatsGoal, ChronosColors.star),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _metricTile(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: ChronosColors.textDim)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: accent)),
        ],
      ),
    );
  }

  Widget _macroBar(String label, int val, int goal, Color col) {
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 12.5, color: ChronosColors.textDim)),
            const Spacer(),
            Text('${val}g / ${goal}g', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            minHeight: 6,
            value: (val / goal).clamp(0.0, 1.0),
            backgroundColor: Colors.white10,
            valueColor: AlwaysStoppedAnimation(col),
          ),
        ),
      ],
    );
  }
}
