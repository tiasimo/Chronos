import 'package:chronos/models/chronos_models.dart';
import 'package:chronos/services/chronos_store.dart';
import 'package:chronos/services/milan_feed_service.dart';
import 'package:chronos/services/recurrence_engine.dart';
import 'package:chronos/services/sync_merge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Task vs Event overdue engine', () {
    test('returns uncompleted past Tasks and strictly excludes Events and done Tasks', () {
      final items = [
        ChronosItem(
          id: 't1',
          kind: ItemKind.task,
          title: 'Scheda Luca B.',
          dateIso: '2027-01-01',
          sourceModule: 'work',
          colorHex: 0xFF3CDDC7,
          done: false,
        ),
        ChronosItem(
          id: 't2',
          kind: ItemKind.task,
          title: 'Push Day',
          dateIso: '2027-01-01',
          sourceModule: 'gym',
          colorHex: 0xFF7C83FF,
          done: true,
        ),
        ChronosItem(
          id: 'ev1',
          kind: ItemKind.event,
          title: 'Turno Sala Pesi',
          dateIso: '2027-01-01',
          sourceModule: 'work',
          colorHex: 0xFF3CDDC7,
        ),
        ChronosItem(
          id: 'ev2',
          kind: ItemKind.event,
          title: 'AC Milan 2 - 1 Napoli',
          dateIso: '2027-01-01',
          sourceModule: 'milan',
          colorHex: 0xFFEF4444,
        ),
      ];

      final overdue = computeOverdueTasks(items, '2027-01-02');
      expect(overdue.map((e) => e.id).toList(), ['t1']);
    });

    test('Review Focus #1: missed daily recurring Task collapses to 1 latest overdue entry', () {
      final recurring = ChronosItem(
        id: 't_rec',
        kind: ItemKind.task,
        title: 'Stretching mobilità',
        dateIso: '2026-12-20',
        sourceModule: 'gym',
        colorHex: 0xFF7C83FF,
        recurrence: const RecurrenceRule(freq: RecurrenceFreq.daily),
      );

      final overdue = computeOverdueTasks([recurring], '2027-01-02');
      expect(overdue.length, 1);
      expect(overdue.first.dateIso, '2027-01-01');
    });

    test('itemsForDate expands weekly recurrence accurately and respects deletedAt', () {
      final weekly = ChronosItem(
        id: 'w1',
        kind: ItemKind.event,
        title: 'Lezione Biomeccanica',
        dateIso: '2027-01-04', // Lunedì
        sourceModule: 'study',
        colorHex: 0xFFEEC063,
        recurrence: const RecurrenceRule(
          freq: RecurrenceFreq.weekly,
          weekdays: [1, 3], // Lun e Mer
          untilIso: '2027-01-20',
        ),
      );

      expect(itemsForDate([weekly], '2027-01-04').length, 1); // Lun
      expect(itemsForDate([weekly], '2027-01-05').length, 0); // Mar
      expect(itemsForDate([weekly], '2027-01-06').length, 1); // Mer
      expect(itemsForDate([weekly], '2027-01-25').length, 0); // Dopo untilIso
    });
  });

  group('Review Focus #4: .ics parser with TZID and RRULE', () {
    test('expands WEEKLY BYDAY=MO,WE bounded cleanly inside window', () {
      const ics = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:uni-bio-1
SUMMARY:Lezione Biomeccanica
DTSTART;TZID=Europe/Rome:20270104T093000
RRULE:FREQ=WEEKLY;BYDAY=MO,WE
DESCRIPTION:Aula 3
END:VEVENT
BEGIN:VEVENT
UID:malformed-1
SUMMARY:Evento Malformato
DTSTART:20270105T120000
RRULE:GARBAGE_INVALID
END:VEVENT
END:VCALENDAR
''';
      final cal = ExternalCalendar(id: 'uni', name: 'Uni', source: 'URL .ics', colorHex: 0xFFEEC063);
      final parsed = parseIcsWithRrule(
        ics,
        cal,
        windowStart: DateTime(2027, 1, 1),
        windowEnd: DateTime(2027, 1, 15),
      );

      final bioDates = parsed.where((e) => e.title == 'Lezione Biomeccanica').map((e) => e.dateIso).toList();
      expect(bioDates, ['2027-01-04', '2027-01-06', '2027-01-11', '2027-01-13']);
      expect(parsed.firstWhere((e) => e.title == 'Lezione Biomeccanica').time, '09:30');
      expect(parsed.any((e) => e.title == 'Evento Malformato'), isTrue);
    });
  });

  group('Multi-device Sync Merge & Watch Ultra propagation', () {
    test('mergeById preserves concurrent edits and tombstones without resurrection', () {
      final phoneItems = [
        ChronosItem(id: 'a', kind: ItemKind.task, title: 'Phone Edit', dateIso: '2027-01-02', sourceModule: 'agenda', colorHex: 0xFF7C83FF, updatedAt: 200),
        ChronosItem(id: 'b', kind: ItemKind.task, title: 'Deleted on Phone', dateIso: '2027-01-02', sourceModule: 'agenda', colorHex: 0xFF7C83FF, updatedAt: 300, deletedAt: 300),
      ];
      final tabletItems = [
        ChronosItem(id: 'a', kind: ItemKind.task, title: 'Old Tablet', dateIso: '2027-01-02', sourceModule: 'agenda', colorHex: 0xFF7C83FF, updatedAt: 100),
        ChronosItem(id: 'b', kind: ItemKind.task, title: 'Old Alive', dateIso: '2027-01-02', sourceModule: 'agenda', colorHex: 0xFF7C83FF, updatedAt: 150),
        ChronosItem(id: 'c', kind: ItemKind.task, title: 'New on Tablet', dateIso: '2027-01-02', sourceModule: 'study', colorHex: 0xFFEEC063, updatedAt: 250),
      ];

      final merged = mergeById(phoneItems, tabletItems, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
      expect(merged.length, 3);
      expect(merged.firstWhere((e) => e.id == 'a').title, 'Phone Edit');
      expect(merged.firstWhere((e) => e.id == 'b').isDeleted, isTrue);
      expect(merged.firstWhere((e) => e.id == 'c').title, 'New on Tablet');
    });

    test('Review Focus #2: empty Tab S10 Ultra health log never overwrites S26 Ultra Watch Ultra 2 data', () {
      final s26 = {
        '2027-01-02': DailyHealthLog(
          dateIso: '2027-01-02',
          steps: 9420,
          heartRateNow: 62,
          restingHr: 48,
          hrvMs: 74,
          spo2Pct: 98,
          sleepHours: 7.5,
          waterGlasses: 4,
          fromWatch: true,
          updatedAt: 1000,
        ),
      };
      final tabS10 = {
        '2027-01-02': DailyHealthLog(
          dateIso: '2027-01-02',
          steps: 0,
          heartRateNow: 0,
          waterGlasses: 6, // Mattia ha aggiunto 2 bicchieri dal tablet!
          fromWatch: false,
          updatedAt: 2000,
        ),
      };

      final merged = mergeHealthLogs(tabS10, s26);
      final day = merged['2027-01-02']!;
      expect(day.steps, 9420);
      expect(day.heartRateNow, 62);
      expect(day.spo2Pct, 98);
      expect(day.waterGlasses, 6);
      expect(day.fromWatch, isTrue);
    });
  });

  group('AC Milan ESPN Feed Parser', () {
    test('parses finished score and upcoming fixture as Events (never Tasks)', () {
      const sample = '''
{
  "events": [
    {
      "id": "701",
      "date": "2027-01-01T19:45Z",
      "competitions": [{
        "venue": {"fullName": "San Siro"},
        "status": {"type": {"completed": true, "state": "post"}},
        "competitors": [
          {"homeAway": "home", "team": {"shortDisplayName": "AC Milan"}, "score": {"displayValue": "2"}},
          {"homeAway": "away", "team": {"shortDisplayName": "Napoli"}, "score": {"displayValue": "1"}}
        ]
      }]
    },
    {
      "id": "702",
      "date": "2027-01-05T19:45Z",
      "competitions": [{
        "venue": {"fullName": "San Siro"},
        "status": {"type": {"completed": false, "state": "pre"}},
        "competitors": [
          {"homeAway": "home", "team": {"shortDisplayName": "Inter"}, "score": null},
          {"homeAway": "away", "team": {"shortDisplayName": "AC Milan"}, "score": null}
        ]
      }]
    }
  ]
}
''';
      final matches = MilanFeedService.parseEspnScheduleJson(sample, leagueName: 'Serie A', reminderMinutesBefore: 30);
      expect(matches.length, 2);
      expect(matches[0].kind, ItemKind.event);
      expect(matches[0].title, 'AC Milan 2 – 1 Napoli');
      expect(matches[0].reminderMinutesBefore, isNull);
      expect(matches[1].title, 'Inter – AC Milan');
      expect(matches[1].reminderMinutesBefore, 30);
    });
  });

  group('Review Focus #3: 2-Way PT Brief linking & Client preservation', () {
    test('completing, postponing, or deleting a linked PT Task never deletes PtClient contacts', () {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final store = ChronosStore();
      final client = store.addPtClient(
        name: 'Marco Rossi',
        phone: '+39 347 123 4567',
        instagram: '@marcorossi',
      );
      final brief = store.addPtBrief(
        clientId: client.id,
        title: 'Mesociclo 3',
        dueDateIso: '2026-12-30',
        daysPerWeek: 4,
        split: 'Upper / Lower',
        durationMins: 60,
        notes: 'Panca inclinata 4x8',
      );

      final linkedTask = store.items.firstWhere((e) => e.linkedId == brief.id);
      expect(linkedTask.kind, ItemKind.task);

      // Sposta a oggi -> aggiorna anche PtBrief.dueDateIso
      store.postponeTaskToToday(linkedTask.id);
      expect(brief.dueDateIso, store.todayIso);

      // Completa task -> aggiorna anche PtBrief.status = done
      store.toggleTaskDone(linkedTask.id);
      expect(brief.status, 'done');

      // Elimina task -> elimina solo brief/task, MAI il cliente e i suoi contatti!
      store.deleteItem(linkedTask.id);
      expect(store.activePtClients.length, 1);
      expect(store.activePtClients.first.phone, '+39 347 123 4567');
      expect(store.activePtBriefs.isEmpty, isTrue);
    });
  });
}
