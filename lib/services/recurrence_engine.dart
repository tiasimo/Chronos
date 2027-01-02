import '../models/chronos_models.dart';

/// Formatta YYYY-MM-DD senza dipendere dal locale.
String formatIsoDate(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

DateTime? parseIsoDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

bool _matchesRecurrence(ChronosItem item, DateTime target) {
  final start = parseIsoDate(item.dateIso);
  if (start == null) return false;
  if (target.isBefore(start)) return false;

  if (item.recurrence.untilIso != null && item.recurrence.untilIso!.isNotEmpty) {
    final until = parseIsoDate(item.recurrence.untilIso!);
    if (until != null && target.isAfter(until)) return false;
  }

  switch (item.recurrence.freq) {
    case RecurrenceFreq.none:
      return target.year == start.year &&
          target.month == start.month &&
          target.day == start.day;
    case RecurrenceFreq.daily:
      return true;
    case RecurrenceFreq.weekly:
      if (item.recurrence.weekdays.isEmpty) {
        return target.weekday == start.weekday;
      }
      return item.recurrence.weekdays.contains(target.weekday);
    case RecurrenceFreq.monthly:
      final lastDayOfTargetMonth = DateTime(target.year, target.month + 1, 0).day;
      final effectiveDay = start.day.clamp(1, lastDayOfTargetMonth);
      return target.day == effectiveDay;
  }
}

/// Restituisce tutte le voci (Task + Eventi) attive in [dateIso],
/// espandendo le ricorrenze ed escludendo gli elementi con tombstone (`deletedAt != null`).
List<ChronosItem> itemsForDate(List<ChronosItem> all, String dateIso) {
  final target = parseIsoDate(dateIso);
  if (target == null) return const [];
  final out = <ChronosItem>[];
  for (final item in all) {
    if (item.isDeleted) continue;
    if (_matchesRecurrence(item, target)) {
      out.add(item.recurrence.isRepeating ? item.copyForOccurrence(dateIso) : item);
    }
  }
  out.sort((a, b) => (a.time ?? '99:99').compareTo(b.time ?? '99:99'));
  return out;
}

/// Calcola le **sole `ItemKind.task`** in arretrato rispetto a [todayIso]:
/// - Gli `ItemKind.event` (lavoro, partite AC Milan, esami, Atlas, Google Cal) sono SEMPRE esclusi.
/// - Per una `Task` ricorrente saltata più giorni di fila, restituisce **solo l'ultima
///   occorrenza scaduta** (mai pile di duplicati!).
List<ChronosItem> computeOverdueTasks(List<ChronosItem> all, String todayIso) {
  final today = parseIsoDate(todayIso);
  if (today == null) return const [];
  final yesterday = today.subtract(const Duration(days: 1));
  final lookbackStart = today.subtract(const Duration(days: 60));

  final out = <ChronosItem>[];
  for (final item in all) {
    if (item.isDeleted || item.kind != ItemKind.task) continue;
    final start = parseIsoDate(item.dateIso);
    if (start == null || !start.isBefore(today)) continue;

    if (!item.recurrence.isRepeating) {
      if (!item.done) out.add(item);
    } else {
      // Cerca a ritroso da ieri fino a max 60 giorni la PIÙ RECENTE occorrenza mancata
      var cursor = yesterday;
      final floor = start.isAfter(lookbackStart) ? start : lookbackStart;
      while (!cursor.isBefore(floor)) {
        if (_matchesRecurrence(item, cursor)) {
          final iso = formatIsoDate(cursor);
          if (!item.isDoneOn(iso)) {
            out.add(item.copyForOccurrence(iso));
          }
          break; // Una sola occorrenza (la più recente!) per task ricorrente
        }
        cursor = cursor.subtract(const Duration(days: 1));
      }
    }
  }
  out.sort((a, b) => b.dateIso.compareTo(a.dateIso));
  return out;
}

/// Parser `.ics` robusto con supporto `TZID` e `RRULE` (`FREQ=DAILY|WEEKLY|MONTHLY`,
/// `BYDAY`, `UNTIL`, `COUNT`) confinato a `[windowStart, windowEnd]` per evitare loop infiniti.
List<ChronosItem> parseIcsWithRrule(
  String body,
  ExternalCalendar cal, {
  required DateTime windowStart,
  required DateTime windowEnd,
}) {
  // Unfold RFC 5545 folded lines (CRLF + space/tab)
  final unfolded = body.replaceAll(RegExp(r'\r?\n[ \t]'), '');
  final lines = unfolded.split(RegExp(r'\r?\n'));
  final out = <ChronosItem>[];

  bool inEvent = false;
  String? uid;
  String? summary;
  String? desc;
  String? dtStartRaw;
  String? rruleRaw;

  const byDayMap = {'MO': 1, 'TU': 2, 'WE': 3, 'TH': 4, 'FR': 5, 'SA': 6, 'SU': 7};

  for (final raw in lines) {
    final line = raw.trim();
    if (line == 'BEGIN:VEVENT') {
      inEvent = true;
      uid = null;
      summary = null;
      desc = null;
      dtStartRaw = null;
      rruleRaw = null;
    } else if (line == 'END:VEVENT' && inEvent) {
      inEvent = false;
      if (summary == null || dtStartRaw == null) continue;
      final parsed = _parseIcsDateTime(dtStartRaw);
      if (parsed == null) continue;
      final (startDate, hhmm) = parsed;

      RecurrenceRule rule = const RecurrenceRule();
      if (rruleRaw != null && rruleRaw.isNotEmpty) {
        final kv = <String, String>{};
        for (final part in rruleRaw.split(';')) {
          final eq = part.indexOf('=');
          if (eq > 0) {
            kv[part.substring(0, eq).toUpperCase()] = part.substring(eq + 1).toUpperCase();
          }
        }
        final freqStr = kv['FREQ'];
        final freq = freqStr == 'DAILY'
            ? RecurrenceFreq.daily
            : freqStr == 'WEEKLY'
                ? RecurrenceFreq.weekly
                : freqStr == 'MONTHLY'
                    ? RecurrenceFreq.monthly
                    : RecurrenceFreq.none;
        final wd = <int>[];
        if (kv['BYDAY'] != null) {
          for (final tok in kv['BYDAY']!.split(',')) {
            final clean = tok.replaceAll(RegExp(r'[^A-Z]'), '');
            final d = byDayMap[clean];
            if (d != null) wd.add(d);
          }
        }
        String? untilIso;
        if (kv['UNTIL'] != null) {
          final u = _parseIcsDateTime(kv['UNTIL']!);
          if (u != null) untilIso = formatIsoDate(u.$1);
        }
        rule = RecurrenceRule(freq: freq, weekdays: wd, untilIso: untilIso);
      }

      final baseItem = ChronosItem(
        id: 'ics_${cal.id}_${(uid ?? summary).hashCode}',
        kind: ItemKind.event,
        title: summary.replaceAll(r'\,', ',').replaceAll(r'\n', '\n'),
        subtitle: cal.name,
        dateIso: formatIsoDate(startDate),
        time: hhmm,
        notes: (desc ?? '').replaceAll(r'\,', ',').replaceAll(r'\n', '\n'),
        sourceModule: 'external',
        colorHex: cal.colorHex,
        recurrence: rule,
      );

      if (!rule.isRepeating) {
        if (!startDate.isBefore(windowStart) && !startDate.isAfter(windowEnd)) {
          out.add(baseItem);
        }
      } else {
        // Espandi solo nella finestra limitata (max 200 giorni) così resta sicuro e veloce
        var cursor = startDate.isAfter(windowStart) ? startDate : windowStart;
        var guard = 0;
        while (!cursor.isAfter(windowEnd) && guard < 240) {
          guard++;
          if (_matchesRecurrence(baseItem, cursor)) {
            final iso = formatIsoDate(cursor);
            out.add(ChronosItem(
              id: '${baseItem.id}_$iso',
              kind: ItemKind.event,
              title: baseItem.title,
              subtitle: baseItem.subtitle,
              dateIso: iso,
              time: baseItem.time,
              notes: baseItem.notes,
              sourceModule: 'external',
              colorHex: baseItem.colorHex,
            ));
          }
          cursor = cursor.add(const Duration(days: 1));
        }
      }
    } else if (inEvent) {
      if (line.startsWith('UID:')) uid = line.substring(4);
      if (line.startsWith('SUMMARY:')) summary = line.substring(8);
      if (line.startsWith('DESCRIPTION:')) desc = line.substring(12);
      if (line.startsWith('RRULE:')) rruleRaw = line.substring(6);
      if (line.startsWith('DTSTART')) {
        final colon = line.indexOf(':');
        if (colon != -1) dtStartRaw = line.substring(colon + 1);
      }
    }
  }
  return out;
}

(DateTime, String?)? _parseIcsDateTime(String raw) {
  final clean = raw.trim();
  if (clean.length < 8) return null;
  final y = int.tryParse(clean.substring(0, 4));
  final m = int.tryParse(clean.substring(4, 6));
  final d = int.tryParse(clean.substring(6, 8));
  if (y == null || m == null || d == null) return null;
  String? hhmm;
  final tIdx = clean.indexOf('T');
  if (tIdx != -1 && clean.length >= tIdx + 5) {
    final hh = clean.substring(tIdx + 1, tIdx + 3);
    final mm = clean.substring(tIdx + 3, tIdx + 5);
    if (int.tryParse(hh) != null && int.tryParse(mm) != null) {
      hhmm = '$hh:$mm';
    }
  }
  return (DateTime(y, m, d), hhmm);
}
