import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

class WatchHealthSnapshot {
  const WatchHealthSnapshot({
    required this.steps,
    required this.heartRateNow,
    required this.restingHr,
    required this.hrvMs,
    required this.spo2Pct,
    required this.sleepHours,
    required this.activeKcal,
    required this.bodyFatPct,
    required this.dailyHrSeries,
    required this.weeklyHrSeries,
    required this.monthlyHrSeries,
    required this.syncedLive,
  });

  final int steps;
  final int heartRateNow;
  final int restingHr;
  final int hrvMs;
  final int spo2Pct;
  final double sleepHours;
  final int activeKcal;
  final double bodyFatPct;
  final List<double> dailyHrSeries;
  final List<double> weeklyHrSeries;
  final List<double> monthlyHrSeries;
  final bool syncedLive;
}

/// Legge i sensori del Samsung Galaxy Watch Ultra 2 tramite Android Health Connect
/// (zero valori finti di fallback: restituisce solo misure reali).
class HealthConnectService {
  final Health _health = Health();
  bool _configured = false;

  static const _types = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.HEART_RATE,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
    HealthDataType.BLOOD_OXYGEN,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.BODY_FAT_PERCENTAGE,
  ];

  Future<bool> requestPermissions() async {
    try {
      if (!_configured) {
        await _health.configure();
        _configured = true;
      }
      final perms = _types.map((_) => HealthDataAccess.READ).toList();
      return await _health.requestAuthorization(_types, permissions: perms);
    } catch (e) {
      debugPrint('Health Connect auth error: $e');
      return false;
    }
  }

  Future<WatchHealthSnapshot?> syncFromWatch() async {
    try {
      final ok = await requestPermissions();
      if (!ok) return null;

      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final steps = await _health.getTotalStepsInInterval(startOfDay, now) ?? 0;

      // Dati ultime 24h per KPI odierni
      final points = await _health.getHealthDataFromTypes(
        types: _types,
        startTime: now.subtract(const Duration(hours: 24)),
        endTime: now,
      );
      final clean = _health.removeDuplicates(points);

      double? lastHr;
      double? rhr;
      double? hrv;
      double? spo2;
      double? bodyFat;
      double activeKcal = 0;
      double sleepMins = 0;
      final hr24 = <double>[];

      for (final p in clean) {
        final v = p.value;
        final numVal = v is NumericHealthValue ? v.numericValue.toDouble() : null;
        switch (p.type) {
          case HealthDataType.HEART_RATE:
            if (numVal != null) {
              lastHr = numVal;
              hr24.add(numVal);
            }
          case HealthDataType.RESTING_HEART_RATE:
            if (numVal != null) rhr = numVal;
          case HealthDataType.HEART_RATE_VARIABILITY_RMSSD:
            if (numVal != null) hrv = numVal;
          case HealthDataType.BLOOD_OXYGEN:
            if (numVal != null) spo2 = numVal <= 1.0 ? numVal * 100 : numVal;
          case HealthDataType.ACTIVE_ENERGY_BURNED:
            if (numVal != null) activeKcal += numVal;
          case HealthDataType.BODY_FAT_PERCENTAGE:
            if (numVal != null) bodyFat = numVal;
          case HealthDataType.SLEEP_ASLEEP:
            sleepMins += p.dateTo.difference(p.dateFrom).inMinutes;
          default:
            break;
        }
      }

      // Serie battito 7 giorni e 30 giorni (bucket medi reali)
      final hr7d = await _fetchHrBuckets(now.subtract(const Duration(days: 7)), now, 7);
      final hr30d = await _fetchHrBuckets(now.subtract(const Duration(days: 28)), now, 8);

      return WatchHealthSnapshot(
        steps: steps,
        heartRateNow: (lastHr ?? 0).round(),
        restingHr: (rhr ?? 0).round(),
        hrvMs: (hrv ?? 0).round(),
        spo2Pct: (spo2 ?? 0).round(),
        sleepHours: sleepMins > 0 ? double.parse((sleepMins / 60).toStringAsFixed(1)) : 0,
        activeKcal: activeKcal.round(),
        bodyFatPct: bodyFat ?? 0,
        dailyHrSeries: _downsample(hr24, 8),
        weeklyHrSeries: hr7d,
        monthlyHrSeries: hr30d,
        syncedLive: true,
      );
    } catch (e) {
      debugPrint('Health Connect sync error: $e');
      return null;
    }
  }

  Future<List<double>> _fetchHrBuckets(DateTime start, DateTime end, int count) async {
    try {
      final pts = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.HEART_RATE],
        startTime: start,
        endTime: end,
      );
      final vals = pts
          .map((p) => p.value is NumericHealthValue ? (p.value as NumericHealthValue).numericValue.toDouble() : null)
          .whereType<double>()
          .toList();
      return _downsample(vals, count);
    } catch (_) {
      return const [];
    }
  }

  static List<double> _downsample(List<double> src, int maxPoints) {
    if (src.isEmpty) return const [];
    if (src.length <= maxPoints) return src;
    final step = src.length / maxPoints;
    return List.generate(maxPoints, (i) {
      final start = (i * step).floor();
      final end = ((i + 1) * step).ceil().clamp(start + 1, src.length);
      final slice = src.sublist(start, end);
      return slice.reduce((a, b) => a + b) / slice.length;
    });
  }
}
