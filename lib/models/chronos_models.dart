import 'package:flutter/material.dart';

enum ItemKind { task, event }

enum RecurrenceFreq { none, daily, weekly, monthly }

class RecurrenceRule {
  const RecurrenceRule({
    this.freq = RecurrenceFreq.none,
    this.weekdays = const [], // 1=Lun .. 7=Dom
    this.untilIso,
  });

  final RecurrenceFreq freq;
  final List<int> weekdays;
  final String? untilIso;

  bool get isRepeating => freq != RecurrenceFreq.none;

  String get label {
    switch (freq) {
      case RecurrenceFreq.none:
        return '';
      case RecurrenceFreq.daily:
        return 'Ogni giorno';
      case RecurrenceFreq.weekly:
        if (weekdays.isEmpty) return 'Ogni settimana';
        const names = {1: 'Lun', 2: 'Mar', 3: 'Mer', 4: 'Gio', 5: 'Ven', 6: 'Sab', 7: 'Dom'};
        return weekdays.map((d) => names[d] ?? '').where((s) => s.isNotEmpty).join('/');
      case RecurrenceFreq.monthly:
        return 'Ogni mese';
    }
  }

  Map<String, dynamic> toJson() => {
        'freq': freq.name,
        if (weekdays.isNotEmpty) 'weekdays': weekdays,
        if (untilIso != null && untilIso!.isNotEmpty) 'untilIso': untilIso,
      };

  static RecurrenceRule fromJson(Map<String, dynamic>? j) {
    if (j == null) return const RecurrenceRule();
    final fStr = (j['freq'] ?? 'none').toString();
    final freq = RecurrenceFreq.values.firstWhere(
      (e) => e.name == fStr,
      orElse: () => RecurrenceFreq.none,
    );
    final wd = ((j['weekdays'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .where((d) => d >= 1 && d <= 7)
        .toList();
    return RecurrenceRule(
      freq: freq,
      weekdays: wd,
      untilIso: j['untilIso'] as String?,
    );
  }
}

/// Voce unificata in Home e Agenda.
/// - `ItemKind.task`: ha spunta di completamento; se scade prima di oggi e non è
///   completata, appare automaticamente in "In arretrato" sulla Home.
/// - `ItemKind.event`: evento informativo/storico (lavoro, partita AC Milan,
///   esame, log Atlas, calendario esterno); non entra mai negli arretrati.
class ChronosItem {
  ChronosItem({
    required this.id,
    required this.kind,
    required this.title,
    this.subtitle = '',
    required this.dateIso, // YYYY-MM-DD
    this.time, // HH:mm opzionale
    this.endTime,
    this.notes = '',
    required this.sourceModule, // agenda | reminder | gym | study | exam | work | atlas | milan | external
    required this.colorHex,
    this.done = false,
    List<String>? completedDates,
    this.xp = 45,
    this.stat = 'DIS',
    this.linkedId,
    this.reminderMinutesBefore,
    this.recurrence = const RecurrenceRule(),
    int? updatedAt,
    this.deletedAt,
  })  : completedDates = completedDates ?? <String>[],
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  ItemKind kind;
  String title;
  String subtitle;
  String dateIso;
  String? time;
  String? endTime;
  String notes;
  final String sourceModule;
  int colorHex;
  bool done;
  final List<String> completedDates; // Per task ricorrenti completate in date specifiche
  final int xp;
  final String stat;
  final String? linkedId; // Collegamento 2-way a PtBrief / StudySession / StudyExam
  int? reminderMinutesBefore; // null=nessuna, 0, 15, 30, 60, 1440
  RecurrenceRule recurrence;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;
  Color get color => Color(colorHex);

  bool isDoneOn(String iso) {
    if (!recurrence.isRepeating) return done;
    return completedDates.contains(iso);
  }

  void markUpdated() {
    updatedAt = DateTime.now().millisecondsSinceEpoch;
  }

  ChronosItem copyForOccurrence(String occurrenceDateIso) => ChronosItem(
        id: id,
        kind: kind,
        title: title,
        subtitle: subtitle,
        dateIso: occurrenceDateIso,
        time: time,
        endTime: endTime,
        notes: notes,
        sourceModule: sourceModule,
        colorHex: colorHex,
        done: isDoneOn(occurrenceDateIso),
        completedDates: List<String>.from(completedDates),
        xp: xp,
        stat: stat,
        linkedId: linkedId,
        reminderMinutesBefore: reminderMinutesBefore,
        recurrence: recurrence,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'subtitle': subtitle,
        'dateIso': dateIso,
        if (time != null && time!.isNotEmpty) 'time': time,
        if (endTime != null && endTime!.isNotEmpty) 'endTime': endTime,
        if (notes.isNotEmpty) 'notes': notes,
        'sourceModule': sourceModule,
        'colorHex': colorHex,
        'done': done,
        if (completedDates.isNotEmpty) 'completedDates': completedDates,
        'xp': xp,
        'stat': stat,
        if (linkedId != null) 'linkedId': linkedId,
        if (reminderMinutesBefore != null) 'reminderMinutesBefore': reminderMinutesBefore,
        if (recurrence.isRepeating) 'recurrence': recurrence.toJson(),
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static ChronosItem fromJson(Map<String, dynamic> j) => ChronosItem(
        id: j['id'] as String,
        kind: (j['kind'] == 'event') ? ItemKind.event : ItemKind.task,
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '') as String,
        dateIso: (j['dateIso'] ?? '') as String,
        time: j['time'] as String?,
        endTime: j['endTime'] as String?,
        notes: (j['notes'] ?? '') as String,
        sourceModule: (j['sourceModule'] ?? 'agenda') as String,
        colorHex: (j['colorHex'] as num?)?.toInt() ?? 0xFF7C83FF,
        done: j['done'] == true,
        completedDates: ((j['completedDates'] as List?) ?? const []).map((e) => '$e').toList(),
        xp: (j['xp'] as num?)?.toInt() ?? 45,
        stat: (j['stat'] ?? 'DIS') as String,
        linkedId: j['linkedId'] as String?,
        reminderMinutesBefore: (j['reminderMinutesBefore'] as num?)?.toInt(),
        recurrence: RecurrenceRule.fromJson(
          j['recurrence'] is Map ? Map<String, dynamic>.from(j['recurrence'] as Map) : null,
        ),
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

class ExternalCalendar {
  ExternalCalendar({
    required this.id,
    required this.name,
    required this.source,
    required this.colorHex,
    this.icsUrl = '',
    this.enabled = true,
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  String name;
  String source;
  int colorHex;
  String icsUrl;
  bool enabled;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;
  Color get color => Color(colorHex);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source': source,
        'colorHex': colorHex,
        'icsUrl': icsUrl,
        'enabled': enabled,
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static ExternalCalendar fromJson(Map<String, dynamic> j) => ExternalCalendar(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        source: (j['source'] ?? 'URL .ics') as String,
        colorHex: (j['colorHex'] as num?)?.toInt() ?? 0xFF7C83FF,
        icsUrl: (j['icsUrl'] ?? '') as String,
        enabled: j['enabled'] != false,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

class WorkoutSet {
  WorkoutSet({required this.weight, required this.reps, this.done = false});
  double weight;
  int reps;
  bool done;

  Map<String, dynamic> toJson() => {'w': weight, 'r': reps, 'done': done};
  static WorkoutSet fromJson(Map<String, dynamic> j) => WorkoutSet(
        weight: (j['w'] as num).toDouble(),
        reps: (j['r'] as num).toInt(),
        done: j['done'] == true,
      );
}

class WorkoutExercise {
  WorkoutExercise({
    required this.id,
    required this.name,
    required this.muscle,
    required this.muscleLabel,
    required this.sets,
    this.isCardio = false,
    this.lastPr = 0,
  });

  final String id;
  final String name;
  final String muscle;
  final String muscleLabel;
  final List<WorkoutSet> sets;
  final bool isCardio;
  final double lastPr;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'muscle': muscle,
        'muscleLabel': muscleLabel,
        'isCardio': isCardio,
        'lastPr': lastPr,
        'sets': sets.map((s) => s.toJson()).toList(),
      };

  static WorkoutExercise fromJson(Map<String, dynamic> j) => WorkoutExercise(
        id: j['id'] as String,
        name: j['name'] as String,
        muscle: j['muscle'] as String,
        muscleLabel: j['muscleLabel'] as String,
        isCardio: j['isCardio'] == true,
        lastPr: (j['lastPr'] as num?)?.toDouble() ?? 0,
        sets: ((j['sets'] as List?) ?? const [])
            .map((x) => WorkoutSet.fromJson(Map<String, dynamic>.from(x as Map)))
            .toList(),
      );
}

class WorkoutPlan {
  WorkoutPlan({
    required this.id,
    required this.name,
    required this.tag,
    required this.exercises,
    this.trainedThisWeek = false,
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  String name;
  String tag;
  final List<WorkoutExercise> exercises;
  bool trainedThisWeek;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tag': tag,
        'trainedThisWeek': trainedThisWeek,
        'exercises': exercises.map((e) => e.toJson()).toList(),
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static WorkoutPlan fromJson(Map<String, dynamic> j) => WorkoutPlan(
        id: j['id'] as String,
        name: j['name'] as String,
        tag: (j['tag'] ?? '') as String,
        trainedThisWeek: j['trainedThisWeek'] == true,
        exercises: ((j['exercises'] as List?) ?? const [])
            .map((x) => WorkoutExercise.fromJson(Map<String, dynamic>.from(x as Map)))
            .toList(),
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

class StudyExam {
  StudyExam({
    required this.id,
    required this.name,
    required this.dateIso,
    this.time,
    required this.cfu,
    this.progress = 0.2,
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  String name;
  String dateIso;
  String? time;
  int cfu;
  double progress;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dateIso': dateIso,
        if (time != null) 'time': time,
        'cfu': cfu,
        'progress': progress,
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static StudyExam fromJson(Map<String, dynamic> j) => StudyExam(
        id: j['id'] as String,
        name: j['name'] as String,
        dateIso: j['dateIso'] as String,
        time: j['time'] as String?,
        cfu: (j['cfu'] as num?)?.toInt() ?? 9,
        progress: (j['progress'] as num?)?.toDouble() ?? 0.2,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

class StudySession {
  StudySession({
    required this.id,
    required this.course,
    required this.topic,
    required this.durationMins,
    required this.notes,
    required this.dateIso,
    this.time,
    this.done = false,
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  String course;
  String topic;
  int durationMins;
  String notes;
  String dateIso;
  String? time;
  bool done;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'course': course,
        'topic': topic,
        'durationMins': durationMins,
        'notes': notes,
        'dateIso': dateIso,
        if (time != null) 'time': time,
        'done': done,
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static StudySession fromJson(Map<String, dynamic> j) => StudySession(
        id: j['id'] as String,
        course: j['course'] as String,
        topic: j['topic'] as String,
        durationMins: (j['durationMins'] as num?)?.toInt() ?? 45,
        notes: (j['notes'] ?? '') as String,
        dateIso: j['dateIso'] as String,
        time: j['time'] as String?,
        done: j['done'] == true,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

class AtlasMediaLog {
  AtlasMediaLog({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type, // Anime | Film | Serie | Manga
    required this.isRead,
    required this.timestampMs,
    required this.durationMins,
    this.pages = 0,
    this.accentHex = 0xFF7C83FF,
  });

  final String id;
  final String title;
  final String subtitle;
  final String type;
  final bool isRead;
  final int timestampMs;
  final int durationMins;
  final int pages;
  final int accentHex;

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestampMs);
  Color get accent => Color(accentHex);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'type': type,
        'isRead': isRead,
        'timestampMs': timestampMs,
        'durationMins': durationMins,
        'pages': pages,
        'accentHex': accentHex,
      };

  static AtlasMediaLog fromJson(Map<String, dynamic> j) => AtlasMediaLog(
        id: j['id'] as String,
        title: j['title'] as String,
        subtitle: (j['subtitle'] ?? '') as String,
        type: (j['type'] ?? 'Anime') as String,
        isRead: j['isRead'] == true,
        timestampMs: (j['timestampMs'] as num).toInt(),
        durationMins: (j['durationMins'] as num?)?.toInt() ?? 24,
        pages: (j['pages'] as num?)?.toInt() ?? 0,
        accentHex: (j['accentHex'] as num?)?.toInt() ?? 0xFF7C83FF,
      );
}

/// Anagrafica Cliente PT (1:N con PtBrief — i contatti non vengono mai persi eliminando una task!).
class PtClient {
  PtClient({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.instagram = '',
    this.notes = '',
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  String name;
  String phone;
  String email;
  String instagram;
  String notes;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'instagram': instagram,
        'notes': notes,
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static PtClient fromJson(Map<String, dynamic> j) => PtClient(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
        email: (j['email'] ?? '') as String,
        instagram: (j['instagram'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

/// Scheda da preparare per un cliente PT (collegata 2-way a una Task in Agenda/Oggi).
class PtBrief {
  PtBrief({
    required this.id,
    required this.clientId,
    required this.title,
    required this.dueDateIso,
    this.dueTime,
    this.daysPerWeek = 3,
    this.split = '',
    this.durationMins = 60,
    this.notes = '',
    this.status = 'todo', // todo | doing | done
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  final String clientId;
  String title;
  String dueDateIso;
  String? dueTime;
  int daysPerWeek;
  String split;
  int durationMins;
  String notes;
  String status;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'clientId': clientId,
        'title': title,
        'dueDateIso': dueDateIso,
        if (dueTime != null) 'dueTime': dueTime,
        'daysPerWeek': daysPerWeek,
        'split': split,
        'durationMins': durationMins,
        'notes': notes,
        'status': status,
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static PtBrief fromJson(Map<String, dynamic> j) => PtBrief(
        id: j['id'] as String,
        clientId: (j['clientId'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        dueDateIso: (j['dueDateIso'] ?? '') as String,
        dueTime: j['dueTime'] as String?,
        daysPerWeek: (j['daysPerWeek'] as num?)?.toInt() ?? 3,
        split: (j['split'] ?? '') as String,
        durationMins: (j['durationMins'] as num?)?.toInt() ?? 60,
        notes: (j['notes'] ?? '') as String,
        status: (j['status'] ?? 'todo') as String,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

/// Snapshot giornaliero Salute (indicizzato per data ISO, reset a mezzanotte,
/// e propagato dal Galaxy S26 Ultra + Watch Ultra 2 verso il Galaxy Tab S10 Ultra).
class DailyHealthLog {
  DailyHealthLog({
    required this.dateIso,
    this.steps = 0,
    this.heartRateNow = 0,
    this.restingHr = 0,
    this.hrvMs = 0,
    this.spo2Pct = 0,
    this.stressLevel = 0,
    this.readiness = 0,
    this.vo2Max = 0,
    this.sleepHours = 0,
    this.activeKcal = 0,
    this.bodyFatPct = 0,
    this.musclePct = 0,
    this.waterGlasses = 0,
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fats = 0,
    this.mood = 3,
    this.energy = 50,
    List<double>? hrSamples,
    this.fromWatch = false,
    int? updatedAt,
  })  : hrSamples = hrSamples ?? <double>[],
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String dateIso;
  int steps;
  int heartRateNow;
  int restingHr;
  int hrvMs;
  int spo2Pct;
  int stressLevel;
  int readiness;
  double vo2Max;
  double sleepHours;
  int activeKcal;
  double bodyFatPct;
  double musclePct;
  int waterGlasses;
  int calories;
  int protein;
  int carbs;
  int fats;
  int mood;
  double energy;
  List<double> hrSamples;
  bool fromWatch;
  int updatedAt;

  bool get hasWatchMetrics =>
      fromWatch || steps > 0 || heartRateNow > 0 || restingHr > 0 || sleepHours > 0;

  Map<String, dynamic> toJson() => {
        'dateIso': dateIso,
        'steps': steps,
        'heartRateNow': heartRateNow,
        'restingHr': restingHr,
        'hrvMs': hrvMs,
        'spo2Pct': spo2Pct,
        'stressLevel': stressLevel,
        'readiness': readiness,
        'vo2Max': vo2Max,
        'sleepHours': sleepHours,
        'activeKcal': activeKcal,
        'bodyFatPct': bodyFatPct,
        'musclePct': musclePct,
        'waterGlasses': waterGlasses,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fats': fats,
        'mood': mood,
        'energy': energy,
        'hrSamples': hrSamples,
        'fromWatch': fromWatch,
        'updatedAt': updatedAt,
      };

  static DailyHealthLog fromJson(Map<String, dynamic> j) => DailyHealthLog(
        dateIso: (j['dateIso'] ?? '') as String,
        steps: (j['steps'] as num?)?.toInt() ?? 0,
        heartRateNow: (j['heartRateNow'] as num?)?.toInt() ?? 0,
        restingHr: (j['restingHr'] as num?)?.toInt() ?? 0,
        hrvMs: (j['hrvMs'] as num?)?.toInt() ?? 0,
        spo2Pct: (j['spo2Pct'] as num?)?.toInt() ?? 0,
        stressLevel: (j['stressLevel'] as num?)?.toInt() ?? 0,
        readiness: (j['readiness'] as num?)?.toInt() ?? 0,
        vo2Max: (j['vo2Max'] as num?)?.toDouble() ?? 0,
        sleepHours: (j['sleepHours'] as num?)?.toDouble() ?? 0,
        activeKcal: (j['activeKcal'] as num?)?.toInt() ?? 0,
        bodyFatPct: (j['bodyFatPct'] as num?)?.toDouble() ?? 0,
        musclePct: (j['musclePct'] as num?)?.toDouble() ?? 0,
        waterGlasses: (j['waterGlasses'] as num?)?.toInt() ?? 0,
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        protein: (j['protein'] as num?)?.toInt() ?? 0,
        carbs: (j['carbs'] as num?)?.toInt() ?? 0,
        fats: (j['fats'] as num?)?.toInt() ?? 0,
        mood: (j['mood'] as num?)?.toInt() ?? 3,
        energy: (j['energy'] as num?)?.toDouble() ?? 50,
        hrSamples: ((j['hrSamples'] as List?) ?? const [])
            .map((e) => (e as num).toDouble())
            .toList(),
        fromWatch: j['fromWatch'] == true,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class FinanceTransaction {
  FinanceTransaction({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.dateIso,
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  final String title;
  final String category;
  final double amount;
  final String dateIso;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'dateIso': dateIso,
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static FinanceTransaction fromJson(Map<String, dynamic> j) => FinanceTransaction(
        id: j['id'] as String,
        title: j['title'] as String,
        category: j['category'] as String,
        amount: (j['amount'] as num).toDouble(),
        dateIso: j['dateIso'] as String,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}

class DebtParticipant {
  DebtParticipant({required this.name, required this.share, this.paid = false});
  final String name;
  final double share;
  bool paid;

  Map<String, dynamic> toJson() => {'name': name, 'share': share, 'paid': paid};
  static DebtParticipant fromJson(Map<String, dynamic> j) => DebtParticipant(
        name: j['name'] as String,
        share: (j['share'] as num).toDouble(),
        paid: j['paid'] == true,
      );
}

class SharedAdvance {
  SharedAdvance({
    required this.id,
    required this.reason,
    required this.total,
    required this.dateIso,
    required this.splitEqual,
    required this.participants,
    int? updatedAt,
    this.deletedAt,
  }) : updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  final String reason;
  final double total;
  final String dateIso;
  final bool splitEqual;
  final List<DebtParticipant> participants;
  int updatedAt;
  int? deletedAt;

  bool get isDeleted => deletedAt != null;

  double get remaining =>
      participants.where((p) => !p.paid).fold(0.0, (a, p) => a + p.share);

  Map<String, dynamic> toJson() => {
        'id': id,
        'reason': reason,
        'total': total,
        'dateIso': dateIso,
        'splitEqual': splitEqual,
        'participants': participants.map((p) => p.toJson()).toList(),
        'updatedAt': updatedAt,
        if (deletedAt != null) 'deletedAt': deletedAt,
      };

  static SharedAdvance fromJson(Map<String, dynamic> j) => SharedAdvance(
        id: j['id'] as String,
        reason: j['reason'] as String,
        total: (j['total'] as num).toDouble(),
        dateIso: j['dateIso'] as String,
        splitEqual: j['splitEqual'] != false,
        participants: ((j['participants'] as List?) ?? const [])
            .map((p) => DebtParticipant.fromJson(Map<String, dynamic>.from(p as Map)))
            .toList(),
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
        deletedAt: (j['deletedAt'] as num?)?.toInt(),
      );
}
