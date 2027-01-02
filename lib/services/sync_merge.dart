import '../models/chronos_models.dart';

/// Merge per singolo elemento basato su `updatedAt` (preserva anche i tombstones `deletedAt`).
/// Consente modifiche contemporanee su S26 Ultra e Tab S10 Ultra senza mai sovrascrivere
/// il lavoro dell'altro dispositivo né resuscitare voci eliminate.
List<T> mergeById<T>(
  List<T> local,
  List<T> remote, {
  required String Function(T) idOf,
  required int Function(T) updatedAtOf,
}) {
  final map = <String, T>{};
  for (final item in local) {
    map[idOf(item)] = item;
  }
  for (final item in remote) {
    final id = idOf(item);
    final existing = map[id];
    if (existing == null || updatedAtOf(item) >= updatedAtOf(existing)) {
      map[id] = item;
    }
  }
  return map.values.toList();
}

/// Merge intelligente dei dati Salute (Review Focus #2):
/// Un dispositivo senza Galaxy Watch Ultra 2 (es. Tab S10 Ultra con Health Connect vuoto)
/// non sovrascrive MAI i valori reali del Watch scritti dal Galaxy S26 Ultra,
/// pur sincronizzando acqua, umore ed energia modificati manualmente dal tablet!
Map<String, DailyHealthLog> mergeHealthLogs(
  Map<String, DailyHealthLog> local,
  Map<String, DailyHealthLog> remote,
) {
  final out = <String, DailyHealthLog>{};
  final allDates = {...local.keys, ...remote.keys};
  for (final iso in allDates) {
    final l = local[iso];
    final r = remote[iso];
    if (l == null && r != null) {
      out[iso] = r;
    } else if (r == null && l != null) {
      out[iso] = l;
    } else if (l != null && r != null) {
      // Scegli la sorgente autorevole per le metriche Watch Ultra
      final watchSrc = (l.hasWatchMetrics && !r.hasWatchMetrics)
          ? l
          : (r.hasWatchMetrics && !l.hasWatchMetrics)
              ? r
              : (r.updatedAt >= l.updatedAt ? r : l);
      final manualSrc = r.updatedAt >= l.updatedAt ? r : l;

      out[iso] = DailyHealthLog(
        dateIso: iso,
        steps: watchSrc.steps > 0 ? watchSrc.steps : (l.steps > r.steps ? l.steps : r.steps),
        heartRateNow: watchSrc.heartRateNow,
        restingHr: watchSrc.restingHr,
        hrvMs: watchSrc.hrvMs,
        spo2Pct: watchSrc.spo2Pct,
        stressLevel: watchSrc.stressLevel,
        readiness: watchSrc.readiness,
        vo2Max: watchSrc.vo2Max,
        sleepHours: watchSrc.sleepHours > 0 ? watchSrc.sleepHours : manualSrc.sleepHours,
        activeKcal: watchSrc.activeKcal,
        bodyFatPct: watchSrc.bodyFatPct,
        musclePct: watchSrc.musclePct,
        hrSamples: watchSrc.hrSamples.isNotEmpty ? watchSrc.hrSamples : manualSrc.hrSamples,
        fromWatch: l.fromWatch || r.fromWatch,
        waterGlasses: manualSrc.waterGlasses > 0 ? manualSrc.waterGlasses : (l.waterGlasses > r.waterGlasses ? l.waterGlasses : r.waterGlasses),
        calories: manualSrc.calories,
        protein: manualSrc.protein,
        carbs: manualSrc.carbs,
        fats: manualSrc.fats,
        mood: manualSrc.mood,
        energy: manualSrc.energy,
        updatedAt: l.updatedAt > r.updatedAt ? l.updatedAt : r.updatedAt,
      );
    }
  }
  return out;
}
