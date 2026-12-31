import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chronos_models.dart';
import 'app_updater.dart';
import 'gist_atlas_sync.dart';
import 'health_connect_service.dart';

class ChronosStore extends ChangeNotifier {
  ChronosStore() {
    _initCleanState();
  }

  static const _prefsKey = 'chronos.state.v2';

  final GistAtlasSyncService gistSync = GistAtlasSyncService();
  final HealthConnectService healthService = HealthConnectService();
  final AppUpdaterService updater = AppUpdaterService();

  bool autoCheckUpdates = true;

  bool loaded = false;
  bool onboardingCompleted = false;
  bool syncing = false;
  String lastSyncMessage = 'Non collegato · Configura GitHub Gist per sync e Atlas';

  // Profilo & Player RPG (tutto pulito al primo avvio, compilato nel wizard)
  String userName = '';
  String playerTitle = '';
  String university = '';
  String workRole = '';
  int playerLevel = 1;
  int playerXp = 0;
  int playerXpMax = 1000;
  int streakDays = 0;
  Map<String, int> stats = {'FOR': 10, 'RES': 10, 'DIS': 10, 'INT': 10, 'CUL': 10};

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

  // Studio
  List<StudyExam> studyExams = [];
  List<StudySession> studySessions = [];

  // Atlas Media Logs (immutabili, popolati da lorewatch-sync.json)
  List<AtlasMediaLog> atlasLogs = [];

  // Lavoro PT (J.A.R.V.I.S.)
  List<PtClient> ptClients = [];
  List<PtTask> ptTasks = [];

  // Salute & Galaxy Watch Ultra (tutto a 0 finché non sincronizzato o inserito)
  int waterGlasses = 0;
  int waterGoal = 8;
  int steps = 0;
  int stepsGoal = 10000;
  int heartRateNow = 0;
  int restingHr = 0;
  int hrvMs = 0;
  int spo2Pct = 0;
  int stressLevel = 0;
  int readiness = 0;
  double vo2Max = 0;
  double sleepHours = 0;
  int activeKcal = 0;
  double bodyFatPct = 0;
  double musclePct = 0;
  int calories = 0;
  int caloriesGoal = 2500;
  int protein = 0;
  int proteinGoal = 160;
  int carbs = 0;
  int carbsGoal = 280;
  int fats = 0;
  int fatsGoal = 75;
  int mood = 3;
  double energy = 50;
  List<double> hrDaySeries = [];
  List<double> hrWeekSeries = [];
  List<double> hrMonthSeries = [];

  // Finanze (strettamente isolate dall'Agenda! Tutto pulito da zero)
  double monthlyIncome = 0;
  double fixedBills = 0;
  double savingsMonthly = 0;
  double dailyAllowanceBase = 0;
  double savingsJar = 0;
  double savingsGoal = 1000;
  List<FinanceTransaction> transactions = [];
  List<SharedAdvance> advances = [];

  static String isoOf(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  String get todayIso => isoOf(DateTime.now());

  static String _isoWeekKey(DateTime d) {
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return '${monday.year}-W${DateFormat('MM-dd').format(monday)}';
  }

  void _initCleanState() {
    final now = DateTime.now();
    lastWorkoutWeekKey = _isoWeekKey(now);
    currentSeason = _seasonFromMonth(now.month);
  }

  static String _seasonFromMonth(int m) {
    if (m >= 3 && m <= 5) return 'spring';
    if (m >= 6 && m <= 8) return 'summer';
    if (m >= 9 && m <= 11) return 'autumn';
    return 'winter';
  }

  // =========================================================================
  // PERSISTENCE, ONBOARDING, WEEKLY RESET & CLOUD SYNC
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
    if (onboardingCompleted && gistSync.isConnected) {
      syncAll();
    }
    if (autoCheckUpdates) {
      updater.checkForUpdates(silent: true);
    }
  }

  Future<void> completeOnboarding() async {
    onboardingCompleted = true;
    await persist();
    if (gistSync.isConnected) {
      await syncAll();
    }
  }

  void reopenOnboarding() {
    onboardingCompleted = false;
    notifyListeners();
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
    if (onboardingCompleted && gistSync.isConnected) {
      gistSync.pushChronosState(toJson());
    }
  }

  Future<String?> connectGitHubToken(String token) async {
    syncing = true;
    notifyListeners();
    final err = await gistSync.connectToken(token);
    syncing = false;
    if (err == null) {
      await syncAll(allowPullRemoteProfile: !onboardingCompleted);
    } else {
      notifyListeners();
    }
    return err;
  }

  Future<void> syncAll({bool allowPullRemoteProfile = false}) async {
    if (!gistSync.isConnected) return;
    syncing = true;
    notifyListeners();

    // 1) Ripristina da Gist se questo è un secondo dispositivo (es. Tab S10 Ultra dopo S26 Ultra)
    final remote = await gistSync.pullChronosState();
    if (remote != null && remote['onboardingCompleted'] == true) {
      final localEmpty = events.isEmpty && workoutPlans.isEmpty && studyExams.isEmpty;
      if (allowPullRemoteProfile || localEmpty) {
        _applyJson(remote);
      }
    }

    // 2) Import automatico da tiasimo/Atlas (`lorewatch-sync.json`)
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
          final evId = 'ev_${item.id}';
          if (!events.any((e) => e.id == evId)) {
            events.add(ChronosEvent(
              id: evId,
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
      }
      atlasLogs.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
      lastSyncMessage = added > 0
          ? 'Sync OK · +$added elementi importati da Atlas'
          : 'Sync Atlas & Gist aggiornato (${DateFormat('HH:mm').format(DateTime.now())})';
    } else {
      lastSyncMessage = gistSync.hasAtlasGist
          ? 'Atlas collegato · Nessun nuovo log (${DateFormat('HH:mm').format(DateTime.now())})'
          : 'Gist Chronos collegato · lorewatch-sync.json non trovato sull’account';
    }

    // 3) Import da calendari .ics abilitati
    for (final cal in externalCalendars.where((c) => c.enabled && c.icsUrl.isNotEmpty)) {
      final icsEvents = await gistSync.fetchIcsEvents(cal);
      final existingIds = events.map((e) => e.id).toSet();
      for (final e in icsEvents) {
        if (existingIds.add(e.id)) events.add(e);
      }
    }

    if (onboardingCompleted) {
      await gistSync.pushChronosState(toJson());
    }
    syncing = false;
    await persist();
  }

  Future<bool> syncWatchUltra() async {
    final snap = await healthService.syncFromWatch();
    if (snap == null) return false;
    healthConnectEnabled = true;
    steps = snap.steps;
    heartRateNow = snap.heartRateNow;
    restingHr = snap.restingHr;
    hrvMs = snap.hrvMs;
    spo2Pct = snap.spo2Pct;
    sleepHours = snap.sleepHours;
    activeKcal = snap.activeKcal;
    bodyFatPct = snap.bodyFatPct;
    hrDaySeries = snap.dailyHrSeries;
    if (hrWeekSeries.isEmpty && snap.heartRateNow > 0) {
      hrWeekSeries = [snap.restingHr.toDouble(), snap.heartRateNow.toDouble()];
    }
    if (hrMonthSeries.isEmpty && snap.heartRateNow > 0) {
      hrMonthSeries = [snap.restingHr.toDouble(), snap.heartRateNow.toDouble()];
    }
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
    while (playerXp >= playerXpMax) {
      playerXp -= playerXpMax;
      playerLevel += 1;
    }
    stats[stat] = ((stats[stat] ?? 10) + 1).clamp(1, 99);
  }

  // Gym actions
  WorkoutPlan? get currentPlan => workoutPlans.isEmpty
      ? null
      : workoutPlans[activePlanIndex.clamp(0, workoutPlans.length - 1)];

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

  double get freeToSpendToday => (dailyAllowanceBase - spentToday).clamp(0.0, 999999.0);

  double get pendingAdvancesTotal => advances.fold(0.0, (a, d) => a + d.remaining);

  // Serialization
  Map<String, dynamic> toJson() => {
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
        'onboardingCompleted': onboardingCompleted,
        'userName': userName,
        'playerTitle': playerTitle,
        'university': university,
        'workRole': workRole,
        'playerLevel': playerLevel,
        'playerXp': playerXp,
        'streakDays': streakDays,
        'stats': stats,
        'unifiedTheme': unifiedTheme,
        'autoCheckUpdates': autoCheckUpdates,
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
        'activeKcal': activeKcal,
        'bodyFatPct': bodyFatPct,
        'musclePct': musclePct,
        'calories': calories,
        'caloriesGoal': caloriesGoal,
        'protein': protein,
        'proteinGoal': proteinGoal,
        'carbs': carbs,
        'carbsGoal': carbsGoal,
        'fats': fats,
        'fatsGoal': fatsGoal,
        'mood': mood,
        'energy': energy,
        'hrDaySeries': hrDaySeries,
        'hrWeekSeries': hrWeekSeries,
        'hrMonthSeries': hrMonthSeries,
        'monthlyIncome': monthlyIncome,
        'dailyAllowanceBase': dailyAllowanceBase,
        'savingsJar': savingsJar,
        'savingsGoal': savingsGoal,
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'advances': advances.map((a) => a.toJson()).toList(),
      };

  void _applyJson(Map<String, dynamic> j) {
    onboardingCompleted = j['onboardingCompleted'] == true;
    userName = (j['userName'] ?? userName) as String;
    playerTitle = (j['playerTitle'] ?? playerTitle) as String;
    university = (j['university'] ?? university) as String;
    workRole = (j['workRole'] ?? workRole) as String;
    playerLevel = (j['playerLevel'] as num?)?.toInt() ?? playerLevel;
    playerXp = (j['playerXp'] as num?)?.toInt() ?? playerXp;
    streakDays = (j['streakDays'] as num?)?.toInt() ?? streakDays;
    unifiedTheme = j['unifiedTheme'] == true;
    autoCheckUpdates = j['autoCheckUpdates'] != false;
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
    activeKcal = (j['activeKcal'] as num?)?.toInt() ?? activeKcal;
    bodyFatPct = (j['bodyFatPct'] as num?)?.toDouble() ?? bodyFatPct;
    musclePct = (j['musclePct'] as num?)?.toDouble() ?? musclePct;
    calories = (j['calories'] as num?)?.toInt() ?? calories;
    caloriesGoal = (j['caloriesGoal'] as num?)?.toInt() ?? caloriesGoal;
    protein = (j['protein'] as num?)?.toInt() ?? protein;
    proteinGoal = (j['proteinGoal'] as num?)?.toInt() ?? proteinGoal;
    carbs = (j['carbs'] as num?)?.toInt() ?? carbs;
    carbsGoal = (j['carbsGoal'] as num?)?.toInt() ?? carbsGoal;
    fats = (j['fats'] as num?)?.toInt() ?? fats;
    fatsGoal = (j['fatsGoal'] as num?)?.toInt() ?? fatsGoal;
    mood = (j['mood'] as num?)?.toInt() ?? mood;
    energy = (j['energy'] as num?)?.toDouble() ?? energy;
    if (j['hrDaySeries'] is List) hrDaySeries = (j['hrDaySeries'] as List).map((x) => (x as num).toDouble()).toList();
    if (j['hrWeekSeries'] is List) hrWeekSeries = (j['hrWeekSeries'] as List).map((x) => (x as num).toDouble()).toList();
    if (j['hrMonthSeries'] is List) hrMonthSeries = (j['hrMonthSeries'] as List).map((x) => (x as num).toDouble()).toList();
    monthlyIncome = (j['monthlyIncome'] as num?)?.toDouble() ?? monthlyIncome;
    dailyAllowanceBase = (j['dailyAllowanceBase'] as num?)?.toDouble() ?? dailyAllowanceBase;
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
