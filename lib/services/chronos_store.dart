import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chronos_models.dart';
import 'gist_atlas_sync.dart';
import 'health_connect_service.dart';

class ChronosStore extends ChangeNotifier {
  ChronosStore() {
    _seedDefaults();
  }

  static const _prefsKey = 'chronos.state.v1';

  final GistAtlasSyncService gistSync = GistAtlasSyncService();
  final HealthConnectService healthService = HealthConnectService();

  bool loaded = false;
  bool syncing = false;
  String lastSyncMessage = 'Locale · Pronto per sync GitHub Gist';

  // Profilo & Player RPG
  String userName = 'Mattia';
  String playerTitle = 'Monarca del Ferro';
  String university = 'Scienze Motorie · 3° Anno';
  String workRole = 'Personal Trainer';
  int playerLevel = 14;
  int playerXp = 720;
  int playerXpMax = 1000;
  int streakDays = 21;
  Map<String, int> stats = {'FOR': 86, 'RES': 78, 'DIS': 82, 'INT': 74, 'CUL': 91};

  // Aspetto & Moduli
  bool unifiedTheme = false;
  String currentSeason = 'winter'; // spring | summer | autumn | winter
  Map<String, bool> modules = {
    'home': true,
    'calendar': true,
    'gym': true,
    'study': true,
    'atlas': true,
    'work': true,
    'health': true,
    'finances': true,
  };
  Map<String, bool> subWidgets = {
    'watchHeartRate': true,
    'watchBiaSpo2': true,
    'watchSteps': true,
    'watchSleep': true,
    'nutritionMacros': true,
    'livingParticles': true,
  };

  // Connessioni & Calendari esterni
  bool healthConnectEnabled = false;
  List<ExternalCalendar> externalCalendars = [];

  // Motore unificato Eventi (Agenda + Oggi)
  List<ChronosEvent> events = [];

  // Palestra (con reset settimanale automatico!)
  String lastWorkoutWeekKey = '';
  int activePlanIndex = 0;
  List<WorkoutPlan> workoutPlans = [];

  // Studio Scienze Motorie
  List<StudyExam> studyExams = [];
  List<StudySession> studySessions = [];

  // Atlas Media Logs (immutabili)
  List<AtlasMediaLog> atlasLogs = [];

  // Lavoro PT (J.A.R.V.I.S.)
  List<PtClient> ptClients = [];
  List<PtTask> ptTasks = [];

  // Salute & Galaxy Watch Ultra
  int waterGlasses = 6;
  int waterGoal = 8;
  int steps = 9420;
  int stepsGoal = 10000;
  int heartRateNow = 62;
  int restingHr = 48;
  int hrvMs = 74;
  int spo2Pct = 98;
  int stressLevel = 24;
  int readiness = 88;
  double vo2Max = 54.2;
  double sleepHours = 7.7;
  int activeKcal = 540;
  double bodyFatPct = 11.8;
  double musclePct = 44.2;
  int calories = 2480;
  int caloriesGoal = 2800;
  int protein = 178;
  int proteinGoal = 195;
  int carbs = 268;
  int carbsGoal = 310;
  int fats = 71;
  int fatsGoal = 80;
  int mood = 4;
  double energy = 82;
  List<double> hrDaySeries = [52, 48, 66, 158, 72, 94, 82, 62];
  List<double> hrWeekSeries = [68, 76, 74, 62, 79, 71, 65];
  List<double> hrMonthSeries = [74, 72, 71, 70, 69, 68, 67, 66];

  // Finanze (strettamente isolate dall'Agenda!)
  double monthlyIncome = 2150;
  double fixedBills = 780;
  double savingsMonthly = 500;
  double dailyAllowanceBase = 63;
  double savingsJar = 1950;
  double savingsGoal = 3000;
  List<FinanceTransaction> transactions = [];
  List<SharedAdvance> advances = [];

  static String isoOf(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  String get todayIso => isoOf(DateTime.now());

  static String _isoWeekKey(DateTime d) {
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return '${monday.year}-W${DateFormat('MM-dd').format(monday)}';
  }

  void _seedDefaults() {
    final now = DateTime.now();
    final today = isoOf(now);
    lastWorkoutWeekKey = _isoWeekKey(now);
    currentSeason = _seasonFromMonth(now.month);

    externalCalendars = [
      ExternalCalendar(id: 'c1', name: 'Google Calendar (Personale)', source: 'Google', colorHex: 0xFF8C7CFF, enabled: true),
      ExternalCalendar(id: 'c2', name: 'Samsung Calendar (One UI)', source: 'Samsung', colorHex: 0xFF38BDF8, enabled: false),
      ExternalCalendar(id: 'c3', name: 'Università · Scienze Motorie', source: 'URL .ics', colorHex: 0xFFFFC23A, enabled: true),
      ExternalCalendar(id: 'c4', name: 'Sala Pesi & Clienti PT', source: 'Google', colorHex: 0xFF34D399, enabled: true),
    ];

    events = [
      ChronosEvent(
        id: 'e1',
        title: 'Push Day · Dominio del Ferro',
        subtitle: 'Palestra · Forza & Ipertrofia',
        dateIso: today,
        time: '09:30',
        notes: 'Obiettivo 105 kg × 5 su Panca Piana. Attenzione al fermo al petto.',
        sourceModule: 'gym',
        colorHex: 0xFF38BDF8,
        done: true,
        xp: 85,
        stat: 'FOR',
      ),
      ChronosEvent(
        id: 'e2',
        title: 'Studio Scienze Motorie · Biomeccanica',
        subtitle: '45 min · Leve articolari',
        dateIso: today,
        time: '15:00',
        notes: 'Ripassare momenti torcenti e leva di 3° genere.',
        sourceModule: 'study',
        colorHex: 0xFFFFC23A,
        done: false,
        xp: 100,
        stat: 'INT',
      ),
      ChronosEvent(
        id: 'e3',
        title: 'Sessioni Personal Trainer in sala',
        subtitle: 'Marco R., Giulia V., Luca B.',
        dateIso: today,
        time: '16:30',
        notes: 'Portare metro e tablet per analisi video squat di Luca.',
        sourceModule: 'work',
        colorHex: 0xFF34D399,
        done: true,
        xp: 75,
        stat: 'DIS',
      ),
      ChronosEvent(
        id: 'e4',
        title: 'Prenotare appello Fisiologia',
        subtitle: 'Promemoria',
        dateIso: today,
        time: '19:30',
        notes: 'Controllare finestra iscrizioni sul portale universitario.',
        sourceModule: 'reminder',
        colorHex: 0xFFFFC23A,
        done: false,
        xp: 40,
        stat: 'DIS',
      ),
    ];

    workoutPlans = [
      WorkoutPlan(
        id: 'p1',
        name: 'Push Day · Dominio del Ferro',
        tag: 'Forza & Ipertrofia',
        trainedThisWeek: true,
        exercises: [
          WorkoutExercise(
            id: 'ex1',
            name: 'Panca Piana Bilanciere',
            muscle: 'chest',
            muscleLabel: 'Pettorali',
            lastPr: 105,
            sets: [
              WorkoutSet(weight: 95, reps: 6, done: true),
              WorkoutSet(weight: 100, reps: 5, done: true),
              WorkoutSet(weight: 105, reps: 5, done: false),
              WorkoutSet(weight: 107.5, reps: 5, done: false),
            ],
          ),
          WorkoutExercise(
            id: 'ex2',
            name: 'Spinte Manubri Inclinata 30°',
            muscle: 'shoulders',
            muscleLabel: 'Spalle / Deltoidi',
            lastPr: 36,
            sets: [
              WorkoutSet(weight: 32, reps: 8, done: true),
              WorkoutSet(weight: 34, reps: 8, done: false),
              WorkoutSet(weight: 36, reps: 8, done: false),
            ],
          ),
          WorkoutExercise(
            id: 'ex3',
            name: 'Dip Parallele Zavorrate',
            muscle: 'triceps',
            muscleLabel: 'Tricipiti',
            lastPr: 25,
            sets: [
              WorkoutSet(weight: 20, reps: 8),
              WorkoutSet(weight: 22.5, reps: 8),
              WorkoutSet(weight: 25, reps: 6),
            ],
          ),
        ],
      ),
      WorkoutPlan(
        id: 'p2',
        name: 'Pull Day · Ombra del Dorso',
        tag: 'Trazione & Spessore',
        exercises: [
          WorkoutExercise(
            id: 'ex4',
            name: 'Trazioni Zavorrate',
            muscle: 'back',
            muscleLabel: 'Dorsali & Trapezi',
            lastPr: 22.5,
            sets: [WorkoutSet(weight: 15, reps: 8), WorkoutSet(weight: 20, reps: 6), WorkoutSet(weight: 22.5, reps: 5)],
          ),
          WorkoutExercise(
            id: 'ex5',
            name: 'Curl Manubri Alternato',
            muscle: 'biceps',
            muscleLabel: 'Bicipiti',
            lastPr: 20,
            sets: [WorkoutSet(weight: 16, reps: 10), WorkoutSet(weight: 18, reps: 10), WorkoutSet(weight: 18, reps: 8)],
          ),
        ],
      ),
      WorkoutPlan(
        id: 'p3',
        name: 'Leg Day · Pilastri',
        tag: 'Forza Gambe',
        exercises: [
          WorkoutExercise(
            id: 'ex6',
            name: 'Back Squat High Bar',
            muscle: 'quads',
            muscleLabel: 'Quadricipiti',
            lastPr: 135,
            sets: [WorkoutSet(weight: 115, reps: 6), WorkoutSet(weight: 125, reps: 5), WorkoutSet(weight: 135, reps: 5)],
          ),
          WorkoutExercise(
            id: 'ex7',
            name: 'Romanian Deadlift (RDL)',
            muscle: 'hamstrings',
            muscleLabel: 'Femorali',
            lastPr: 115,
            sets: [WorkoutSet(weight: 95, reps: 8), WorkoutSet(weight: 105, reps: 8), WorkoutSet(weight: 110, reps: 8)],
          ),
          WorkoutExercise(
            id: 'ex8',
            name: 'Calf Raise in Piedi',
            muscle: 'calves',
            muscleLabel: 'Polpacci',
            lastPr: 80,
            sets: [WorkoutSet(weight: 70, reps: 15), WorkoutSet(weight: 75, reps: 15)],
          ),
        ],
      ),
    ];

    studyExams = [
      StudyExam(id: 'sx1', name: 'Fisiologia dell’Esercizio', dateIso: isoOf(now.add(const Duration(days: 19))), cfu: 12, progress: 0.80),
      StudyExam(id: 'sx2', name: 'Biomeccanica & Chinesiologia', dateIso: isoOf(now.add(const Duration(days: 30))), cfu: 9, progress: 0.64),
      StudyExam(id: 'sx3', name: 'Metodologia dell’Allenamento', dateIso: isoOf(now.add(const Duration(days: 44))), cfu: 10, progress: 0.92),
    ];

    studySessions = [
      StudySession(
        id: 'ss1',
        course: 'Biomeccanica & Chinesiologia',
        topic: 'Leve articolari & Momenti torcenti',
        durationMins: 45,
        notes: 'Rivedere leva di 3° genere sul bicipite brachiale e formule di momento resistente.',
        dateIso: today,
        time: '15:00',
      ),
      StudySession(
        id: 'ss2',
        course: 'Fisiologia dell’Esercizio',
        topic: 'Sistemi energetici · Soglia lattacida',
        durationMins: 50,
        notes: 'Focus su glicolisi anaerobica, lattato ematico (4 mmol/L) e recupero EPOC.',
        dateIso: today,
        time: '16:00',
      ),
    ];

    atlasLogs = [
      AtlasMediaLog(
        id: 'al1',
        title: 'Solo Leveling: Ragnarok',
        subtitle: 'Cap. 44 · 38 pagine lette',
        type: 'Manga',
        isRead: true,
        timestampMs: DateTime(now.year, now.month, now.day, 13, 20).millisecondsSinceEpoch,
        durationMins: 18,
        pages: 38,
        accentHex: 0xFF38BDF8,
      ),
      AtlasMediaLog(
        id: 'al2',
        title: 'Re:Zero − Starting Life in Another World',
        subtitle: 'S3 · Ep. 12 — La voce oltre la nebbia',
        type: 'Anime',
        isRead: false,
        timestampMs: DateTime(now.year, now.month, now.day, 21, 15).millisecondsSinceEpoch,
        durationMins: 24,
        accentHex: 0xFF8C7CFF,
      ),
      AtlasMediaLog(
        id: 'al3',
        title: 'Il Signore degli Anelli · Le Due Torri',
        subtitle: 'Extended Edition · 1h 52m visti',
        type: 'Film',
        isRead: false,
        timestampMs: DateTime(now.year, now.month, now.day, 22, 00).millisecondsSinceEpoch,
        durationMins: 112,
        accentHex: 0xFFFFC23A,
      ),
    ];

    ptClients = [
      PtClient(
        id: 'pt1',
        name: 'Marco R.',
        code: 'MK-01',
        time: '16:30',
        block: 'Ipertrofia Upper · Mesociclo 2',
        nextGoal: 'Panca 85kg × 6',
        targetKg: 85,
        readiness: 92,
        volumeDelta: '+6.8%',
        notes: 'Stabilizzazione scapolare ottimale; +2.5kg su panca piana senza perdita di velocità.',
        trend: [62, 68, 71, 76, 82, 86],
        done: true,
      ),
      PtClient(
        id: 'pt2',
        name: 'Giulia V.',
        code: 'MK-02',
        time: '17:30',
        block: 'Lower Body & Mobilità Caviglia',
        nextGoal: 'RDL 70kg × 8',
        targetKg: 70,
        readiness: 86,
        volumeDelta: '+4.2%',
        notes: 'Dorsiflessione caviglia SX +12%. Controllo eccentrico 3-1-1 su Bulgarian Split Squat.',
        trend: [54, 58, 60, 65, 69, 74],
        done: true,
      ),
      PtClient(
        id: 'pt3',
        name: 'Luca B.',
        code: 'MK-03',
        time: '18:30',
        block: 'Valutazione Posturale & Squat',
        nextGoal: 'Squat 90kg × 5',
        targetKg: 90,
        readiness: 79,
        volumeDelta: '+3.1%',
        notes: 'Registrare clip laterale in accosciata completa; mobilità toracica 8 min pre-carico.',
        trend: [48, 52, 51, 57, 61, 64],
      ),
    ];

    ptTasks = [
      PtTask(
        id: 'ptk1',
        client: 'Marco R.',
        title: 'Scheda Mesociclo 3 · Upper Focus',
        note: 'Inserire panca inclinata 30° manubri 4×8 RIR 2, sostituire croci cavi con chest fly.',
        dateIso: today,
        status: 'doing',
      ),
      PtTask(
        id: 'ptk2',
        client: 'Luca B.',
        title: 'Scheda Mobilità + Squat Progression',
        note: 'Box squat 3×6 fermo 2s per correggere butt-wink in buca.',
        dateIso: today,
        status: 'todo',
      ),
    ];

    transactions = [
      FinanceTransaction(id: 'f1', title: 'Whey Isolate & Creatina', category: 'Palestra & Integratori', amount: -42.0, dateIso: today),
      FinanceTransaction(id: 'f2', title: 'Pranzo Poke Bowl', category: 'Cibo & Spesa', amount: -14.5, dateIso: today),
      FinanceTransaction(id: 'f3', title: 'Pacchetto 10 lezioni PT · Marco', category: 'Entrata PT', amount: 350.0, dateIso: isoOf(now.subtract(const Duration(days: 1)))),
    ];

    advances = [
      SharedAdvance(
        id: 'ad1',
        reason: 'Cena pizzeria gruppo',
        total: 60.0,
        dateIso: today,
        splitEqual: true,
        participants: [
          DebtParticipant(name: 'Luca', share: 20.0),
          DebtParticipant(name: 'Ale', share: 20.0),
          DebtParticipant(name: 'Fede', share: 20.0, paid: true),
        ],
      ),
      SharedAdvance(
        id: 'ad2',
        reason: 'Biglietti cinema IMAX',
        total: 24.5,
        dateIso: isoOf(now.subtract(const Duration(days: 2))),
        splitEqual: false,
        participants: [DebtParticipant(name: 'Marco', share: 24.5)],
      ),
    ];
  }

  static String _seasonFromMonth(int m) {
    if (m >= 3 && m <= 5) return 'spring';
    if (m >= 6 && m <= 8) return 'summer';
    if (m >= 9 && m <= 11) return 'autumn';
    return 'winter';
  }

  // =========================================================================
  // PERSISTENCE, WEEKLY RESET & CLOUD SYNC
  // =========================================================================
  Future<void> initialize() async {
    await gistSync.init();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _applyJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      } catch (e) {
        debugPrint('Chronos load local error: $e');
      }
    }
    _checkWeeklyWorkoutReset();
    loaded = true;
    notifyListeners();
    if (gistSync.isConnected) {
      syncAll();
    }
  }

  void _checkWeeklyWorkoutReset() {
    final currentWeek = _isoWeekKey(DateTime.now());
    if (lastWorkoutWeekKey != currentWeek) {
      lastWorkoutWeekKey = currentWeek;
      for (final p in workoutPlans) {
        p.trainedThisWeek = false;
        for (final ex in p.exercises) {
          for (final s in ex.sets) {
            s.done = false;
          }
        }
      }
    }
  }

  Future<void> persist() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(toJson()));
    if (gistSync.isConnected) {
      gistSync.pushChronosState(toJson());
    }
  }

  Future<String?> connectGitHubToken(String token) async {
    syncing = true;
    notifyListeners();
    final err = await gistSync.connectToken(token);
    syncing = false;
    if (err == null) {
      await syncAll();
    } else {
      notifyListeners();
    }
    return err;
  }

  Future<void> syncAll() async {
    if (!gistSync.isConnected) return;
    syncing = true;
    notifyListeners();

    final remote = await gistSync.pullChronosState();
    if (remote != null) {
      final remoteTs = (remote['updatedAt'] as num?)?.toInt() ?? 0;
      if (remoteTs > 0 && events.length <= 4) {
        _applyJson(remote);
      }
    }

    // 1) Import automatico da tiasimo/Atlas!
    final atlas = await gistSync.fetchAtlasLogs();
    if (atlas.isNotEmpty) {
      final known = atlasLogs.map((a) => a.id).toSet();
      var added = 0;
      for (final item in atlas) {
        if (known.add(item.id)) {
          atlasLogs.insert(0, item);
          added++;
          final dt = item.dateTime;
          final iso = isoOf(dt);
          final hhmm = DateFormat('HH:mm').format(dt);
          events.add(ChronosEvent(
            id: 'ev_${item.id}',
            title: item.title,
            subtitle: 'Atlas · ${item.type} · ${item.subtitle}',
            dateIso: iso,
            time: hhmm,
            notes: 'Sincronizzato automaticamente da tiasimo/Atlas (${item.durationMins} min).',
            sourceModule: 'atlas',
            colorHex: item.accentHex,
            done: true,
            xp: 15,
            stat: 'CUL',
          ));
        }
      }
      atlasLogs.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
      lastSyncMessage = added > 0
          ? 'Sync OK · +$added nuovi elementi da Atlas'
          : 'Sync Gist & Atlas aggiornato (${DateFormat('HH:mm').format(DateTime.now())})';
    } else {
      lastSyncMessage = 'Sync Gist aggiornato (${DateFormat('HH:mm').format(DateTime.now())})';
    }

    // 2) Import da calendari .ics abilitati
    for (final cal in externalCalendars.where((c) => c.enabled && c.icsUrl.isNotEmpty)) {
      final icsEvents = await gistSync.fetchIcsEvents(cal);
      final existingIds = events.map((e) => e.id).toSet();
      for (final e in icsEvents) {
        if (existingIds.add(e.id)) events.add(e);
      }
    }

    await gistSync.pushChronosState(toJson());
    syncing = false;
    await persist();
  }

  Future<bool> syncWatchUltra() async {
    final snap = await healthService.syncFromWatch();
    if (snap == null) return false;
    healthConnectEnabled = true;
    steps = snap.steps > 0 ? snap.steps : steps;
    heartRateNow = snap.heartRateNow;
    restingHr = snap.restingHr;
    hrvMs = snap.hrvMs;
    spo2Pct = snap.spo2Pct;
    sleepHours = snap.sleepHours;
    activeKcal = snap.activeKcal;
    bodyFatPct = snap.bodyFatPct;
    hrDaySeries = snap.dailyHrSeries;
    await persist();
    return true;
  }

  // =========================================================================
  // UNIFIED EVENT ENGINE (View Notes, Add, Edit, Delete, Toggle across Oggi & Agenda!)
  // =========================================================================
  List<ChronosEvent> eventsForDate(String dateIso) {
    final list = events.where((e) => e.dateIso == dateIso).toList();
    list.sort((a, b) => (a.time ?? '00:00').compareTo(b.time ?? '00:00'));
    return list;
  }

  List<ChronosEvent> get todayEvents => eventsForDate(todayIso);

  void addEvent(ChronosEvent ev) {
    events.insert(0, ev);
    persist();
  }

  void updateEvent(String id, {String? title, String? subtitle, String? dateIso, String? time, String? notes}) {
    final idx = events.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final ev = events[idx];
    if (title != null) ev.title = title;
    if (subtitle != null) ev.subtitle = subtitle;
    if (dateIso != null) ev.dateIso = dateIso;
    ev.time = (time != null && time.trim().isNotEmpty) ? time.trim() : null;
    if (notes != null) ev.notes = notes;
    persist();
  }

  void deleteEvent(String id) {
    events.removeWhere((e) => e.id == id);
    persist();
  }

  void toggleEventDone(String id) {
    final idx = events.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final ev = events[idx];
    ev.done = !ev.done;
    if (ev.done) {
      awardXp(ev.xp, ev.stat);
    }
    persist();
  }

  void awardXp(int xp, String stat) {
    playerXp += xp;
    if (playerXp >= playerXpMax) {
      playerXp -= playerXpMax;
      playerLevel += 1;
    }
    stats[stat] = ((stats[stat] ?? 70) + 1).clamp(1, 99);
  }

  // Gym actions
  WorkoutPlan get currentPlan =>
      workoutPlans.isEmpty ? WorkoutPlan(id: 'empty', name: 'Nuova Scheda', tag: '', exercises: []) : workoutPlans[activePlanIndex.clamp(0, workoutPlans.length - 1)];

  void resetWeeklyWorkouts() {
    for (final p in workoutPlans) {
      p.trainedThisWeek = false;
      for (final ex in p.exercises) {
        for (final s in ex.sets) {
          s.done = false;
        }
      }
    }
    persist();
  }

  // Finances calculations (strictly inside Finanze)
  double get spentToday => transactions
      .where((t) => t.amount < 0 && t.dateIso == todayIso)
      .fold(0.0, (a, t) => a + t.amount.abs());

  double get freeToSpendToday => (dailyAllowanceBase - spentToday).clamp(0.0, 99999.0);

  double get pendingAdvancesTotal => advances.fold(0.0, (a, d) => a + d.remaining);

  // Serialization
  Map<String, dynamic> toJson() => {
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
        'userName': userName,
        'playerTitle': playerTitle,
        'university': university,
        'workRole': workRole,
        'playerLevel': playerLevel,
        'playerXp': playerXp,
        'streakDays': streakDays,
        'stats': stats,
        'unifiedTheme': unifiedTheme,
        'currentSeason': currentSeason,
        'modules': modules,
        'subWidgets': subWidgets,
        'lastWorkoutWeekKey': lastWorkoutWeekKey,
        'externalCalendars': externalCalendars.map((c) => c.toJson()).toList(),
        'events': events.map((e) => e.toJson()).toList(),
        'workoutPlans': workoutPlans.map((p) => p.toJson()).toList(),
        'studyExams': studyExams.map((e) => e.toJson()).toList(),
        'studySessions': studySessions.map((s) => s.toJson()).toList(),
        'atlasLogs': atlasLogs.map((a) => a.toJson()).toList(),
        'ptClients': ptClients.map((c) => c.toJson()).toList(),
        'ptTasks': ptTasks.map((t) => t.toJson()).toList(),
        'waterGlasses': waterGlasses,
        'waterGoal': waterGoal,
        'steps': steps,
        'stepsGoal': stepsGoal,
        'heartRateNow': heartRateNow,
        'restingHr': restingHr,
        'hrvMs': hrvMs,
        'spo2Pct': spo2Pct,
        'sleepHours': sleepHours,
        'calories': calories,
        'protein': protein,
        'proteinGoal': proteinGoal,
        'mood': mood,
        'energy': energy,
        'monthlyIncome': monthlyIncome,
        'savingsJar': savingsJar,
        'savingsGoal': savingsGoal,
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'advances': advances.map((a) => a.toJson()).toList(),
      };

  void _applyJson(Map<String, dynamic> j) {
    userName = (j['userName'] ?? userName) as String;
    playerTitle = (j['playerTitle'] ?? playerTitle) as String;
    university = (j['university'] ?? university) as String;
    workRole = (j['workRole'] ?? workRole) as String;
    playerLevel = (j['playerLevel'] as num?)?.toInt() ?? playerLevel;
    playerXp = (j['playerXp'] as num?)?.toInt() ?? playerXp;
    streakDays = (j['streakDays'] as num?)?.toInt() ?? streakDays;
    unifiedTheme = j['unifiedTheme'] == true;
    currentSeason = (j['currentSeason'] ?? currentSeason) as String;
    lastWorkoutWeekKey = (j['lastWorkoutWeekKey'] ?? lastWorkoutWeekKey) as String;
    if (j['stats'] is Map) stats = {for (final e in (j['stats'] as Map).entries) '${e.key}': (e.value as num).toInt()};
    if (j['modules'] is Map) modules = {for (final e in (j['modules'] as Map).entries) '${e.key}': e.value == true};
    if (j['subWidgets'] is Map) subWidgets = {for (final e in (j['subWidgets'] as Map).entries) '${e.key}': e.value == true};
    if (j['externalCalendars'] is List) {
      externalCalendars = (j['externalCalendars'] as List).map((x) => ExternalCalendar.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['events'] is List) {
      events = (j['events'] as List).map((x) => ChronosEvent.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['workoutPlans'] is List) {
      workoutPlans = (j['workoutPlans'] as List).map((x) => WorkoutPlan.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['studyExams'] is List) {
      studyExams = (j['studyExams'] as List).map((x) => StudyExam.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['studySessions'] is List) {
      studySessions = (j['studySessions'] as List).map((x) => StudySession.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['atlasLogs'] is List) {
      atlasLogs = (j['atlasLogs'] as List).map((x) => AtlasMediaLog.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['ptClients'] is List) {
      ptClients = (j['ptClients'] as List).map((x) => PtClient.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['ptTasks'] is List) {
      ptTasks = (j['ptTasks'] as List).map((x) => PtTask.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    waterGlasses = (j['waterGlasses'] as num?)?.toInt() ?? waterGlasses;
    waterGoal = (j['waterGoal'] as num?)?.toInt() ?? waterGoal;
    steps = (j['steps'] as num?)?.toInt() ?? steps;
    stepsGoal = (j['stepsGoal'] as num?)?.toInt() ?? stepsGoal;
    heartRateNow = (j['heartRateNow'] as num?)?.toInt() ?? heartRateNow;
    restingHr = (j['restingHr'] as num?)?.toInt() ?? restingHr;
    hrvMs = (j['hrvMs'] as num?)?.toInt() ?? hrvMs;
    spo2Pct = (j['spo2Pct'] as num?)?.toInt() ?? spo2Pct;
    sleepHours = (j['sleepHours'] as num?)?.toDouble() ?? sleepHours;
    calories = (j['calories'] as num?)?.toInt() ?? calories;
    protein = (j['protein'] as num?)?.toInt() ?? protein;
    proteinGoal = (j['proteinGoal'] as num?)?.toInt() ?? proteinGoal;
    mood = (j['mood'] as num?)?.toInt() ?? mood;
    energy = (j['energy'] as num?)?.toDouble() ?? energy;
    monthlyIncome = (j['monthlyIncome'] as num?)?.toDouble() ?? monthlyIncome;
    savingsJar = (j['savingsJar'] as num?)?.toDouble() ?? savingsJar;
    savingsGoal = (j['savingsGoal'] as num?)?.toDouble() ?? savingsGoal;
    if (j['transactions'] is List) {
      transactions = (j['transactions'] as List).map((x) => FinanceTransaction.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['advances'] is List) {
      advances = (j['advances'] as List).map((x) => SharedAdvance.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
  }
}
