import 'package:flutter/material.dart';

/// Ogni elemento schedulato da qualsiasi modulo (Agenda, Palestra, Studio, Lavoro, Atlas)
/// converge qui per apparire in Agenda e in Oggi nel giorno corrispondente.
class ChronosEvent {
  ChronosEvent({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.dateIso, // YYYY-MM-DD
    this.time, // HH:mm opzionale
    this.notes = '',
    required this.sourceModule, // agenda | reminder | gym | study | exam | work | atlas
    required this.colorHex,
    this.done = false,
    this.xp = 45,
    this.stat = 'DIS',
  });

  final String id;
  String title;
  String subtitle;
  String dateIso;
  String? time;
  String notes;
  final String sourceModule;
  int colorHex;
  bool done;
  final int xp;
  final String stat;

  Color get color => Color(colorHex);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'dateIso': dateIso,
        if (time != null && time!.isNotEmpty) 'time': time,
        if (notes.isNotEmpty) 'notes': notes,
        'sourceModule': sourceModule,
        'colorHex': colorHex,
        'done': done,
        'xp': xp,
        'stat': stat,
      };

  static ChronosEvent fromJson(Map<String, dynamic> j) => ChronosEvent(
        id: j['id'] as String,
        title: j['title'] as String,
        subtitle: (j['subtitle'] ?? '') as String,
        dateIso: j['dateIso'] as String,
        time: j['time'] as String?,
        notes: (j['notes'] ?? '') as String,
        sourceModule: (j['sourceModule'] ?? 'agenda') as String,
        colorHex: (j['colorHex'] as num?)?.toInt() ?? 0xFF8C7CFF,
        done: j['done'] == true,
        xp: (j['xp'] as num?)?.toInt() ?? 45,
        stat: (j['stat'] ?? 'DIS') as String,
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
  });

  final String id;
  String name;
  String source;
  int colorHex;
  String icsUrl;
  bool enabled;

  Color get color => Color(colorHex);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source': source,
        'colorHex': colorHex,
        'icsUrl': icsUrl,
        'enabled': enabled,
      };

  static ExternalCalendar fromJson(Map<String, dynamic> j) => ExternalCalendar(
        id: j['id'] as String,
        name: j['name'] as String,
        source: (j['source'] ?? 'Locale') as String,
        colorHex: (j['colorHex'] as num?)?.toInt() ?? 0xFF8C7CFF,
        icsUrl: (j['icsUrl'] ?? '') as String,
        enabled: j['enabled'] != false,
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
  });

  final String id;
  String name;
  String tag;
  final List<WorkoutExercise> exercises;
  bool trainedThisWeek;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tag': tag,
        'trainedThisWeek': trainedThisWeek,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  static WorkoutPlan fromJson(Map<String, dynamic> j) => WorkoutPlan(
        id: j['id'] as String,
        name: j['name'] as String,
        tag: (j['tag'] ?? '') as String,
        trainedThisWeek: j['trainedThisWeek'] == true,
        exercises: ((j['exercises'] as List?) ?? const [])
            .map((x) => WorkoutExercise.fromJson(Map<String, dynamic>.from(x as Map)))
            .toList(),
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
  });

  final String id;
  final String name;
  final String dateIso;
  final String? time;
  final int cfu;
  double progress;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dateIso': dateIso,
        if (time != null) 'time': time,
        'cfu': cfu,
        'progress': progress,
      };

  static StudyExam fromJson(Map<String, dynamic> j) => StudyExam(
        id: j['id'] as String,
        name: j['name'] as String,
        dateIso: j['dateIso'] as String,
        time: j['time'] as String?,
        cfu: (j['cfu'] as num?)?.toInt() ?? 9,
        progress: (j['progress'] as num?)?.toDouble() ?? 0.2,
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
  });

  final String id;
  final String course;
  final String topic;
  final int durationMins;
  final String notes;
  final String dateIso;
  final String? time;
  bool done;

  Map<String, dynamic> toJson() => {
        'id': id,
        'course': course,
        'topic': topic,
        'durationMins': durationMins,
        'notes': notes,
        'dateIso': dateIso,
        if (time != null) 'time': time,
        'done': done,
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
    this.accentHex = 0xFF8C7CFF,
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
        accentHex: (j['accentHex'] as num?)?.toInt() ?? 0xFF8C7CFF,
      );
}

class PtClient {
  PtClient({
    required this.id,
    required this.name,
    required this.code,
    required this.time,
    required this.block,
    required this.nextGoal,
    required this.targetKg,
    required this.readiness,
    required this.volumeDelta,
    required this.notes,
    required this.trend,
    this.done = false,
  });

  final String id;
  final String name;
  final String code;
  final String time;
  final String block;
  String nextGoal;
  double targetKg;
  final int readiness;
  final String volumeDelta;
  final String notes;
  final List<double> trend;
  bool done;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'code': code,
        'time': time,
        'block': block,
        'nextGoal': nextGoal,
        'targetKg': targetKg,
        'readiness': readiness,
        'volumeDelta': volumeDelta,
        'notes': notes,
        'trend': trend,
        'done': done,
      };

  static PtClient fromJson(Map<String, dynamic> j) => PtClient(
        id: j['id'] as String,
        name: j['name'] as String,
        code: j['code'] as String,
        time: j['time'] as String,
        block: j['block'] as String,
        nextGoal: j['nextGoal'] as String,
        targetKg: (j['targetKg'] as num?)?.toDouble() ?? 80,
        readiness: (j['readiness'] as num?)?.toInt() ?? 85,
        volumeDelta: (j['volumeDelta'] ?? '+4.0%') as String,
        notes: (j['notes'] ?? '') as String,
        trend: ((j['trend'] as List?) ?? const [60, 65, 70, 74, 78, 82])
            .map((e) => (e as num).toDouble())
            .toList(),
        done: j['done'] == true,
      );
}

class PtTask {
  PtTask({
    required this.id,
    required this.client,
    required this.title,
    required this.note,
    required this.dateIso,
    this.time,
    this.status = 'todo', // todo | doing | done
  });

  final String id;
  final String client;
  final String title;
  final String note;
  final String dateIso;
  final String? time;
  String status;

  Map<String, dynamic> toJson() => {
        'id': id,
        'client': client,
        'title': title,
        'note': note,
        'dateIso': dateIso,
        if (time != null) 'time': time,
        'status': status,
      };

  static PtTask fromJson(Map<String, dynamic> j) => PtTask(
        id: j['id'] as String,
        client: j['client'] as String,
        title: j['title'] as String,
        note: (j['note'] ?? '') as String,
        dateIso: (j['dateIso'] ?? '') as String,
        time: j['time'] as String?,
        status: (j['status'] ?? 'todo') as String,
      );
}

class FinanceTransaction {
  FinanceTransaction({
    required this.id,
    required this.title,
    required this.category,
    required this.amount, // negativo = uscita, positivo = entrata
    required this.dateIso,
  });

  final String id;
  final String title;
  final String category;
  final double amount;
  final String dateIso;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'dateIso': dateIso,
      };

  static FinanceTransaction fromJson(Map<String, dynamic> j) => FinanceTransaction(
        id: j['id'] as String,
        title: j['title'] as String,
        category: j['category'] as String,
        amount: (j['amount'] as num).toDouble(),
        dateIso: j['dateIso'] as String,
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
  });

  final String id;
  final String reason;
  final double total;
  final String dateIso;
  final bool splitEqual;
  final List<DebtParticipant> participants;

  double get remaining =>
      participants.where((p) => !p.paid).fold(0.0, (a, p) => a + p.share);

  Map<String, dynamic> toJson() => {
        'id': id,
        'reason': reason,
        'total': total,
        'dateIso': dateIso,
        'splitEqual': splitEqual,
        'participants': participants.map((p) => p.toJson()).toList(),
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
      );
}
