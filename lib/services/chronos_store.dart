import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chronos_models.dart';
import 'app_updater.dart';
import 'gist_atlas_sync.dart';
import 'health_connect_service.dart';
import 'milan_feed_service.dart';
import 'native_bridge.dart';
import 'recurrence_engine.dart' as rec;
import 'sync_merge.dart';

/// Store centrale di Chronos v2.0 (`chronos.state.v3` locale + `chronos-v2-sync.json` su Gist).
/// - Clean break v2: zero dati demo al primo avvio.
/// - Distinzione netta `ItemKind.task` (va in Arretrati) vs `ItemKind.event` (mai in Arretrati).
/// - Collegamento bidirezionale (`linkedId`) tra `ChronosItem` e `PtBrief`/`StudySession`/`StudyExam`.
/// - Merge per singolo elemento (con tombstones) + propagazione Watch Ultra 2 S26 Ultra → Tab S10 Ultra.
/// - Aggiornamento automatico Widget Android Calendario Mensile + Notifiche locali Android.
class ChronosStore extends ChangeNotifier {
  ChronosStore() {
    _initClean();
  }

  static const _prefsKey = 'chronos.state.v3';

  final GistAtlasSyncService gistSync = GistAtlasSyncService();
  final HealthConnectService healthService = HealthConnectService();
  final MilanFeedService milanService = MilanFeedService();
  final NativeBridgeService nativeBridge = NativeBridgeService();
  final AppUpdaterService updater = AppUpdaterService();

  bool loaded = false;
  bool onboardingCompleted = false;
  bool syncing = false;
  bool autoCheckUpdates = true;
  bool milanCalendarEnabled = true;
  int? milanNotifyBeforeMins = 30;
  int lastMilanSyncMs = 0;
  int lastLocalUpdatedAt = 0;
  String lastSyncMessage = 'Non collegato · Configura GitHub Gist per sync e Atlas';

  // Profilo & RPG (tutto pulito al primo avvio)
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
  String currentSeason = 'winter';
  Map<String, bool> modules = {
    'home': true,
    'calendar': true,
    'gym': true,
    'study': true,
    'work': true,
    'health': true,
    'atlas': true,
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

  // Obiettivi Salute
  int waterGoal = 8;
  int stepsGoal = 10000;
  int caloriesGoal = 2500;
  int proteinGoal = 160;
  int carbsGoal = 280;
  int fatsGoal = 75;
  bool healthConnectEnabled = false;

  // Entità sincronizzate per singolo ID (con updatedAt / deletedAt tombstones)
  List<ExternalCalendar> externalCalendars = [];
  List<ChronosItem> items = [];

  // Palestra (reset settimanale automatico ogni lunedì)
  String lastWorkoutWeekKey = '';
  int activePlanIndex = 0;
  List<WorkoutPlan> workoutPlans = [];

  // Studio
  List<StudyExam> studyExams = [];
  List<StudySession> studySessions = [];

  // Atlas Media Logs
  List<AtlasMediaLog> atlasLogs = [];

  // Lavoro PT operativo (1:N Clienti -> Schede da preparare)
  List<PtClient> ptClients = [];
  List<PtBrief> ptBriefs = [];

  // Salute: storico giornaliero (YYYY-MM-DD -> DailyHealthLog) + serie HR 7g/30g
  Map<String, DailyHealthLog> healthHistory = {};
  List<double> hrWeekSeries = [];
  List<double> hrMonthSeries = [];

  // Finanze (strettamente isolate dall'Agenda!)
  double dailyAllowanceBase = 0;
  double savingsJar = 0;
  double savingsGoal = 1000;
  List<FinanceTransaction> transactions = [];
  List<SharedAdvance> advances = [];

  static String isoOf(DateTime d) => rec.formatIsoDate(d);
  String get todayIso => isoOf(DateTime.now());

  static String _isoWeekKey(DateTime d) {
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return '${monday.year}-W${DateFormat('MM-dd').format(monday)}';
  }

  void _initClean() {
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
  // GETTERS ATTIVI (filtrano automaticamente i tombstones deletedAt != null)
  // =========================================================================
  List<ExternalCalendar> get activeCalendars =>
      externalCalendars.where((c) => !c.isDeleted).toList();
  List<WorkoutPlan> get activeWorkoutPlans =>
      workoutPlans.where((p) => !p.isDeleted).toList();
  List<StudyExam> get activeExams =>
      studyExams.where((e) => !e.isDeleted).toList()
        ..sort((a, b) => a.dateIso.compareTo(b.dateIso));
  List<StudySession> get activeStudySessions =>
      studySessions.where((s) => !s.isDeleted).toList()
        ..sort((a, b) => b.dateIso.compareTo(a.dateIso));
  List<PtClient> get activePtClients =>
      ptClients.where((c) => !c.isDeleted).toList();
  List<PtBrief> get activePtBriefs =>
      ptBriefs.where((b) => !b.isDeleted).toList()
        ..sort((a, b) => a.dueDateIso.compareTo(b.dueDateIso));
  List<FinanceTransaction> get activeTransactions =>
      transactions.where((t) => !t.isDeleted).toList();
  List<SharedAdvance> get activeAdvances =>
      advances.where((a) => !a.isDeleted).toList();

  WorkoutPlan? get currentPlan {
    final list = activeWorkoutPlans;
    if (list.isEmpty) return null;
    return list[activePlanIndex.clamp(0, list.length - 1)];
  }

  /// Record Salute di oggi (reset automatico pulito a mezzanotte mantenendo lo storico!).
  DailyHealthLog get todayHealth => healthHistory.putIfAbsent(
        todayIso,
        () => DailyHealthLog(dateIso: todayIso),
      );

  List<double> hrSeriesFor(String period) {
    if (period == 'day') return todayHealth.hrSamples;
    if (period == 'week') return hrWeekSeries;
    return hrMonthSeries;
  }

  List<ChronosItem> itemsForDate(String dateIso) =>
      rec.itemsForDate(items, dateIso);

  List<ChronosItem> get todayItems => itemsForDate(todayIso);

  /// SOLO `ItemKind.task` scadute e non completate (deduplicate per ricorrenze).
  List<ChronosItem> get overdueTasks => rec.computeOverdueTasks(items, todayIso);

  /// Prossima partita AC Milan in programma e ultimo risultato.
  ChronosItem? get nextMilanMatch {
    final upcoming = items
        .where((i) => !i.isDeleted && i.sourceModule == 'milan' && i.dateIso.compareTo(todayIso) >= 0)
        .toList()
      ..sort((a, b) => '${a.dateIso} ${a.time ?? ''}'.compareTo('${b.dateIso} ${b.time ?? ''}'));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  ChronosItem? get lastMilanResult {
    final past = items
        .where((i) =>
            !i.isDeleted &&
            i.sourceModule == 'milan' &&
            (i.subtitle.contains('Risultato finale') || i.dateIso.compareTo(todayIso) < 0))
        .toList()
      ..sort((a, b) => b.dateIso.compareTo(a.dateIso));
    return past.isEmpty ? null : past.first;
  }

  // =========================================================================
  // INITIALIZE, PERSIST, WIDGET SNAPSHOT & NOTIFICATIONS
  // =========================================================================
  Future<void> initialize() async {
    await gistSync.init();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _applyJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      } catch (e) {
        debugPrint('Chronos v2 load error: $e');
      }
    }
    _checkWeeklyWorkoutReset();
    loaded = true;
    notifyListeners();

    if (onboardingCompleted) {
      pushWidgetSnapshot();
      if (milanCalendarEnabled) syncMilanIfStale();
      if (gistSync.isConnected) syncAll();
    }
    if (autoCheckUpdates) {
      updater.checkForUpdates(silent: true);
    }
  }

  Future<void> completeOnboarding() async {
    onboardingCompleted = true;
    await persist();
    if (milanCalendarEnabled) await syncMilan(force: true);
    if (gistSync.isConnected) await syncAll();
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
        p.updatedAt = DateTime.now().millisecondsSinceEpoch;
      }
    }
  }

  Future<void> persist({bool syncCloud = true}) async {
    lastLocalUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(toJson()));
    } catch (e) {
      debugPrint('Persist local error: $e');
    }
    pushWidgetSnapshot();
    rescheduleNotifications();
    if (syncCloud && onboardingCompleted && gistSync.isConnected) {
      gistSync.pushChronosState(toJson());
    }
  }

  /// Esporta i pallini mensili (±1 mese) per il Widget Android Calendario Mensile nativo.
  Future<void> pushWidgetSnapshot() async {
    final now = DateTime.now();
    final dayDots = <String, List<int>>{};
    final start = DateTime(now.year, now.month - 1, 1);
    final end = DateTime(now.year, now.month + 2, 0);
    var cur = start;
    while (!cur.isAfter(end)) {
      final iso = isoOf(cur);
      final list = itemsForDate(iso);
      if (list.isNotEmpty) {
        dayDots[iso] = list.map((e) => e.colorHex).toSet().take(4).toList();
      }
      cur = cur.add(const Duration(days: 1));
    }
    await nativeBridge.updateMonthWidget({
      'todayIso': todayIso,
      'overdueCount': overdueTasks.length,
      'dayDots': dayDots,
    });
  }

  /// Rischedula le notifiche Android per i prossimi 14 giorni.
  Future<void> rescheduleNotifications() async {
    await nativeBridge.cancelAllNotifications();
    final now = DateTime.now();
    for (var offset = 0; offset < 14; offset++) {
      final day = DateTime(now.year, now.month, now.day + offset);
      final iso = isoOf(day);
      for (final item in itemsForDate(iso)) {
        if (item.kind == ItemKind.task && item.done) continue;
        final minsBefore = item.reminderMinutesBefore;
        if (minsBefore == null) continue;
        final (hh, mm) = _parseTimeOrDefault(item.time);
        final eventDt = DateTime(day.year, day.month, day.day, hh, mm);
        final trigger = eventDt.subtract(Duration(minutes: minsBefore));
        if (trigger.isAfter(now)) {
          await nativeBridge.scheduleNotification(
            id: ('${item.id}_$iso').hashCode & 0x7FFFFFFF,
            title: item.title,
            body: item.subtitle.isNotEmpty
                ? '${item.time ?? 'Oggi'} · ${item.subtitle}'
                : (item.time ?? 'Promemoria Chronos'),
            triggerAtMs: trigger.millisecondsSinceEpoch,
            dateIso: iso,
          );
        }
      }
    }
  }

  static (int, int) _parseTimeOrDefault(String? hhmm) {
    if (hhmm == null || !hhmm.contains(':')) return (9, 0);
    final parts = hhmm.split(':');
    final h = int.tryParse(parts[0]) ?? 9;
    final m = int.tryParse(parts[1]) ?? 0;
    return (h.clamp(0, 23), m.clamp(0, 59));
  }

  // =========================================================================
  // CLOUD SYNC (PER-ENTITY MERGE), ATLAS, AC MILAN & WATCH ULTRA 2
  // =========================================================================
  Future<String?> connectGitHubToken(String token) async {
    syncing = true;
    notifyListeners();
    final err = await gistSync.connectToken(token);
    syncing = false;
    if (err == null) {
      await syncAll(allowPullProfile: !onboardingCompleted);
    } else {
      notifyListeners();
    }
    return err;
  }

  Future<void> syncAll({bool allowPullProfile = false}) async {
    if (!gistSync.isConnected) return;
    syncing = true;
    notifyListeners();

    final remote = await gistSync.pullChronosState();
    if (remote != null) {
      _mergeRemoteState(remote, allowPullProfile: allowPullProfile);
    }

    // 1. Import automatico da tiasimo/Atlas (`lorewatch-sync.json`)
    final atlas = await gistSync.fetchAtlasLogs();
    var addedAtlas = 0;
    if (atlas.isNotEmpty) {
      final known = atlasLogs.map((a) => a.id).toSet();
      for (final log in atlas) {
        if (known.add(log.id)) {
          atlasLogs.insert(0, log);
          addedAtlas++;
          final dt = log.dateTime;
          final iso = isoOf(dt);
          final hhmm = DateFormat('HH:mm').format(dt);
          final evId = 'ev_${log.id}';
          if (!items.any((e) => e.id == evId)) {
            items.add(ChronosItem(
              id: evId,
              kind: ItemKind.event, // MAI in arretrati!
              title: log.title,
              subtitle: 'Atlas · ${log.type} · ${log.subtitle}',
              dateIso: iso,
              time: hhmm,
              notes: 'Sincronizzato automaticamente da tiasimo/Atlas (${log.durationMins} min).',
              sourceModule: 'atlas',
              colorHex: log.accentHex,
              xp: 15,
              stat: 'CUL',
            ));
          }
        }
      }
      atlasLogs.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
    }

    // 2. Import calendari esterni .ics (con RRULE!)
    for (final cal in activeCalendars.where((c) => c.enabled && c.icsUrl.isNotEmpty)) {
      final icsItems = await gistSync.fetchIcsEvents(cal);
      final existingIds = items.map((e) => e.id).toSet();
      for (final item in icsItems) {
        if (existingIds.add(item.id)) items.add(item);
      }
    }

    // 3. AC Milan se abilitato
    if (milanCalendarEnabled) {
      await syncMilanIfStale(persistAfter: false);
    }

    lastSyncMessage = addedAtlas > 0
        ? 'Sync OK · +$addedAtlas nuovi titoli da Atlas'
        : 'Sync Cloud & Atlas aggiornato (${DateFormat('HH:mm').format(DateTime.now())})';

    if (onboardingCompleted) {
      await gistSync.pushChronosState(toJson());
    }
    syncing = false;
    await persist(syncCloud: false);
  }

  Future<void> syncMilanIfStale({bool persistAfter = true}) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - lastMilanSyncMs < const Duration(hours: 6).inMilliseconds) return;
    await syncMilan(force: true, persistAfter: persistAfter);
  }

  Future<void> syncMilan({bool force = false, bool persistAfter = true}) async {
    if (!milanCalendarEnabled && !force) return;
    final matches = await milanService.fetchMilanMatches(
      reminderMinutesBefore: milanNotifyBeforeMins,
    );
    if (matches.isEmpty) return;
    lastMilanSyncMs = DateTime.now().millisecondsSinceEpoch;
    for (final m in matches) {
      final idx = items.indexWhere((e) => e.id == m.id);
      if (idx == -1) {
        items.add(m);
      } else {
        // Aggiorna orario e risultato finale
        items[idx].title = m.title;
        items[idx].subtitle = m.subtitle;
        items[idx].dateIso = m.dateIso;
        items[idx].time = m.time;
        items[idx].reminderMinutesBefore = m.reminderMinutesBefore;
        items[idx].markUpdated();
      }
    }
    if (persistAfter) await persist();
  }

  Future<bool> syncWatchUltra() async {
    final snap = await healthService.syncFromWatch();
    if (snap == null) return false;
    final hasAnyRealData = snap.steps > 0 ||
        snap.heartRateNow > 0 ||
        snap.restingHr > 0 ||
        snap.hrvMs > 0 ||
        snap.spo2Pct > 0 ||
        snap.sleepHours > 0 ||
        snap.activeKcal > 0 ||
        snap.bodyFatPct > 0 ||
        snap.dailyHrSeries.isNotEmpty ||
        snap.weeklyHrSeries.isNotEmpty ||
        snap.monthlyHrSeries.isNotEmpty;
    // Review Focus #2: un dispositivo con Health Connect vuoto (es. Tab S10 Ultra)
    // NON deve mai marcare fromWatch=true né sovrascrivere i dati Watch del Galaxy S26 Ultra!
    if (!hasAnyRealData) return false;

    healthConnectEnabled = true;
    final log = todayHealth;
    if (snap.steps > 0) log.steps = snap.steps;
    if (snap.heartRateNow > 0) log.heartRateNow = snap.heartRateNow;
    if (snap.restingHr > 0) log.restingHr = snap.restingHr;
    if (snap.hrvMs > 0) log.hrvMs = snap.hrvMs;
    if (snap.spo2Pct > 0) log.spo2Pct = snap.spo2Pct;
    if (snap.sleepHours > 0) log.sleepHours = snap.sleepHours;
    if (snap.activeKcal > 0) log.activeKcal = snap.activeKcal;
    if (snap.bodyFatPct > 0) log.bodyFatPct = snap.bodyFatPct;
    if (snap.dailyHrSeries.isNotEmpty) log.hrSamples = snap.dailyHrSeries;
    log.fromWatch = true;
    log.updatedAt = DateTime.now().millisecondsSinceEpoch;
    if (snap.weeklyHrSeries.isNotEmpty) hrWeekSeries = snap.weeklyHrSeries;
    if (snap.monthlyHrSeries.isNotEmpty) hrMonthSeries = snap.monthlyHrSeries;
    await persist();
    return true;
  }

  // =========================================================================
  // UNIFIED ITEM ACTIONS + 2-WAY DOMAIN LINKING (PT Briefs, Study, Exams)
  // =========================================================================
  void addItem(ChronosItem item) {
    final existingIdx = items.indexWhere((e) => e.id == item.id);
    if (existingIdx != -1) {
      items[existingIdx] = item;
    } else {
      items.insert(0, item);
    }
    persist();
  }

  void updateItem(
    String id, {
    String? title,
    String? subtitle,
    String? dateIso,
    String? time,
    String? notes,
    ItemKind? kind,
    RecurrenceRule? recurrence,
    int? reminderMinutesBefore,
    bool clearReminder = false,
  }) {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final item = items[idx];
    if (title != null) item.title = title;
    if (subtitle != null) item.subtitle = subtitle;
    if (dateIso != null) item.dateIso = dateIso;
    if (time != null) item.time = time.trim().isNotEmpty ? time.trim() : null;
    if (notes != null) item.notes = notes;
    if (kind != null) item.kind = kind;
    if (recurrence != null) item.recurrence = recurrence;
    if (clearReminder) {
      item.reminderMinutesBefore = null;
    } else if (reminderMinutesBefore != null) {
      item.reminderMinutesBefore = reminderMinutesBefore;
    }
    item.markUpdated();
    _propagateItemUpdateToDomain(item);
    persist();
  }

  void toggleTaskDone(String id, {String? occurrenceDateIso}) {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final item = items[idx];
    if (item.kind != ItemKind.task) return;

    bool nowDone;
    if (item.recurrence.isRepeating) {
      final key = occurrenceDateIso ?? todayIso;
      if (item.completedDates.contains(key)) {
        item.completedDates.remove(key);
        nowDone = false;
      } else {
        item.completedDates.add(key);
        nowDone = true;
      }
    } else {
      item.done = !item.done;
      nowDone = item.done;
    }
    item.markUpdated();
    if (nowDone) awardXp(item.xp, item.stat);
    _propagateItemUpdateToDomain(item, doneOverride: nowDone);
    persist();
  }

  void postponeTaskToToday(String id, {String? occurrenceDateIso}) {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final item = items[idx];
    if (item.recurrence.isRepeating && occurrenceDateIso != null) {
      // Per task ricorrente: marca saltata/archiviata quella vecchia occorrenza (oggi ha già la sua)
      if (!item.completedDates.contains(occurrenceDateIso)) {
        item.completedDates.add(occurrenceDateIso);
      }
    } else {
      item.dateIso = todayIso;
    }
    item.markUpdated();
    _propagateItemUpdateToDomain(item);
    persist();
  }

  /// Soft-delete (tombstone) dell'elemento.
  /// Review Focus #3: eliminare una Task collegata a un `PtBrief` non elimina MAI `PtClient` né i suoi contatti!
  void deleteItem(String id) {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final item = items[idx];
    item.deletedAt = nowMs;
    item.updatedAt = nowMs;

    if (item.linkedId != null) {
      // Scollega / archivia il brief o la sessione di studio, MAI il cliente PT!
      for (final b in ptBriefs) {
        if (b.id == item.linkedId) {
          b.deletedAt = nowMs;
          b.updatedAt = nowMs;
        }
      }
      for (final s in studySessions) {
        if (s.id == item.linkedId) {
          s.deletedAt = nowMs;
          s.updatedAt = nowMs;
        }
      }
      for (final ex in studyExams) {
        if (ex.id == item.linkedId) {
          ex.deletedAt = nowMs;
          ex.updatedAt = nowMs;
        }
      }
    }
    persist();
  }

  void _propagateItemUpdateToDomain(ChronosItem item, {bool? doneOverride}) {
    if (item.linkedId == null) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final b in ptBriefs) {
      if (b.id == item.linkedId) {
        b.dueDateIso = item.dateIso;
        b.dueTime = item.time;
        if (doneOverride != null) {
          b.status = doneOverride ? 'done' : 'doing';
        }
        b.updatedAt = nowMs;
      }
    }
    for (final s in studySessions) {
      if (s.id == item.linkedId) {
        s.dateIso = item.dateIso;
        s.time = item.time;
        if (doneOverride != null) s.done = doneOverride;
        s.updatedAt = nowMs;
      }
    }
    for (final ex in studyExams) {
      if (ex.id == item.linkedId) {
        ex.dateIso = item.dateIso;
        ex.time = item.time;
        ex.updatedAt = nowMs;
      }
    }
  }

  // =========================================================================
  // PT CLIENTS & BRIEFS (1:N + 2-WAY AGENDA TASK)
  // =========================================================================
  PtClient addPtClient({
    required String name,
    String phone = '',
    String email = '',
    String instagram = '',
    String notes = '',
  }) {
    final c = PtClient(
      id: 'ptc_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      phone: phone,
      email: email,
      instagram: instagram,
      notes: notes,
    );
    ptClients.insert(0, c);
    persist();
    return c;
  }

  PtBrief addPtBrief({
    required String clientId,
    required String title,
    required String dueDateIso,
    String? dueTime,
    int daysPerWeek = 3,
    String split = '',
    int durationMins = 60,
    String notes = '',
    int? reminderMinutesBefore = 60,
  }) {
    final brief = PtBrief(
      id: 'ptb_${DateTime.now().millisecondsSinceEpoch}',
      clientId: clientId,
      title: title,
      dueDateIso: dueDateIso,
      dueTime: dueTime,
      daysPerWeek: daysPerWeek,
      split: split,
      durationMins: durationMins,
      notes: notes,
      status: 'todo',
    );
    ptBriefs.insert(0, brief);

    final matchingClients = ptClients.where((c) => c.id == clientId);
    final clientName = matchingClients.isEmpty ? 'Cliente PT' : matchingClients.first.name;
    final splitText = split.isNotEmpty ? ' · $split' : '';
    items.insert(
      0,
      ChronosItem(
        id: 'task_${brief.id}',
        kind: ItemKind.task, // Scade in "In arretrato" se non consegnata!
        title: 'Scheda $clientName · $title',
        subtitle: '$daysPerWeek gg/sett$splitText · $durationMins min',
        dateIso: dueDateIso,
        time: dueTime,
        notes: notes,
        sourceModule: 'work',
        colorHex: 0xFF3CDDC7,
        xp: 75,
        stat: 'DIS',
        linkedId: brief.id,
        reminderMinutesBefore: reminderMinutesBefore,
      ),
    );
    persist();
    return brief;
  }

  void cyclePtBriefStatus(String briefId) {
    final matches = ptBriefs.where((x) => x.id == briefId);
    if (matches.isEmpty) return;
    final b = matches.first;
    b.status = b.status == 'todo' ? 'doing' : (b.status == 'doing' ? 'done' : 'todo');
    b.updatedAt = DateTime.now().millisecondsSinceEpoch;
    for (final it in items) {
      if (it.linkedId == briefId) {
        it.done = b.status == 'done';
        it.markUpdated();
      }
    }
    if (b.status == 'done') awardXp(75, 'DIS');
    persist();
  }

  void updatePtClient(PtClient client) {
    client.updatedAt = DateTime.now().millisecondsSinceEpoch;
    persist();
  }

  void deletePtClient(String clientId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final c in ptClients) {
      if (c.id == clientId) {
        c.deletedAt = nowMs;
        c.updatedAt = nowMs;
      }
    }
    persist();
  }

  void deletePtBrief(String briefId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final b in ptBriefs) {
      if (b.id == briefId) {
        b.deletedAt = nowMs;
        b.updatedAt = nowMs;
      }
    }
    for (final it in items) {
      if (it.linkedId == briefId) {
        it.deletedAt = nowMs;
        it.updatedAt = nowMs;
      }
    }
    persist();
  }

  // =========================================================================
  // STUDY, GYM & FINANCES HELPERS
  // =========================================================================
  void addStudyExam({
    required String name,
    required String dateIso,
    String? time,
    required int cfu,
    int? reminderMinutesBefore = 1440,
  }) {
    final ex = StudyExam(
      id: 'sx_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      dateIso: dateIso,
      time: time,
      cfu: cfu,
    );
    studyExams.add(ex);
    items.insert(
      0,
      ChronosItem(
        id: 'ev_${ex.id}',
        kind: ItemKind.event,
        title: 'Esame: $name',
        subtitle: 'Scienze Motorie · $cfu CFU',
        dateIso: dateIso,
        time: time,
        notes: 'Appello universitario ($cfu CFU).',
        sourceModule: 'exam',
        colorHex: 0xFFFFB4AB,
        xp: 180,
        stat: 'INT',
        linkedId: ex.id,
        reminderMinutesBefore: reminderMinutesBefore,
      ),
    );
    persist();
  }

  void addStudySession({
    required String course,
    required String topic,
    required int durationMins,
    required String notes,
    required String dateIso,
    String? time,
    int? reminderMinutesBefore = 15,
  }) {
    final ss = StudySession(
      id: 'ss_${DateTime.now().millisecondsSinceEpoch}',
      course: course,
      topic: topic,
      durationMins: durationMins,
      notes: notes,
      dateIso: dateIso,
      time: time,
    );
    studySessions.insert(0, ss);
    items.insert(
      0,
      ChronosItem(
        id: 'task_${ss.id}',
        kind: ItemKind.task,
        title: 'Studio · $course',
        subtitle: '$durationMins min · $topic',
        dateIso: dateIso,
        time: time,
        notes: notes,
        sourceModule: 'study',
        colorHex: 0xFFEEC063,
        xp: 80,
        stat: 'INT',
        linkedId: ss.id,
        reminderMinutesBefore: reminderMinutesBefore,
      ),
    );
    persist();
  }

  void toggleStudySessionDone(String sessionId) {
    final matches = studySessions.where((x) => x.id == sessionId);
    if (matches.isEmpty) return;
    final s = matches.first;
    s.done = !s.done;
    s.updatedAt = DateTime.now().millisecondsSinceEpoch;
    for (final it in items) {
      if (it.linkedId == sessionId) {
        it.done = s.done;
        it.markUpdated();
      }
    }
    if (s.done) awardXp(80, 'INT');
    persist();
  }

  void deleteStudyExam(String examId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final ex in studyExams) {
      if (ex.id == examId) {
        ex.deletedAt = nowMs;
        ex.updatedAt = nowMs;
      }
    }
    for (final it in items) {
      if (it.linkedId == examId) {
        it.deletedAt = nowMs;
        it.updatedAt = nowMs;
      }
    }
    persist();
  }

  void deleteStudySession(String sessionId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final s in studySessions) {
      if (s.id == sessionId) {
        s.deletedAt = nowMs;
        s.updatedAt = nowMs;
      }
    }
    for (final it in items) {
      if (it.linkedId == sessionId) {
        it.deletedAt = nowMs;
        it.updatedAt = nowMs;
      }
    }
    persist();
  }

  void addWorkoutPlan(WorkoutPlan plan) {
    workoutPlans.add(plan);
    activePlanIndex = activeWorkoutPlans.length - 1;
    persist();
  }

  void deleteWorkoutPlan(String planId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final p in workoutPlans) {
      if (p.id == planId) {
        p.deletedAt = nowMs;
        p.updatedAt = nowMs;
      }
    }
    if (activePlanIndex >= activeWorkoutPlans.length) {
      activePlanIndex = activeWorkoutPlans.isEmpty ? 0 : activeWorkoutPlans.length - 1;
    }
    persist();
  }

  void addExternalCalendar(ExternalCalendar cal) {
    externalCalendars.add(cal);
    persist();
  }

  void deleteExternalCalendar(String calId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final c in externalCalendars) {
      if (c.id == calId) {
        c.deletedAt = nowMs;
        c.updatedAt = nowMs;
      }
    }
    persist();
  }

  void addFinanceTransaction(FinanceTransaction tx) {
    transactions.insert(0, tx);
    persist();
  }

  void deleteFinanceTransaction(String txId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final t in transactions) {
      if (t.id == txId) {
        t.deletedAt = nowMs;
        t.updatedAt = nowMs;
      }
    }
    persist();
  }

  void addSharedAdvance(SharedAdvance adv) {
    advances.insert(0, adv);
    persist();
  }

  void toggleAdvanceParticipantPaid(String advId, int participantIndex) {
    final matches = advances.where((a) => a.id == advId);
    if (matches.isEmpty) return;
    final adv = matches.first;
    if (participantIndex < 0 || participantIndex >= adv.participants.length) return;
    adv.participants[participantIndex].paid = !adv.participants[participantIndex].paid;
    adv.updatedAt = DateTime.now().millisecondsSinceEpoch;
    persist();
  }

  void deleteSharedAdvance(String advId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final a in advances) {
      if (a.id == advId) {
        a.deletedAt = nowMs;
        a.updatedAt = nowMs;
      }
    }
    persist();
  }

  void addToSavingsJar(double delta) {
    savingsJar = (savingsJar + delta).clamp(0.0, 9999999.0);
    awardXp(15, 'DIS');
    persist();
  }

  void resetWeeklyWorkouts() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final p in workoutPlans) {
      p.trainedThisWeek = false;
      for (final ex in p.exercises) {
        for (final s in ex.sets) {
          s.done = false;
        }
      }
      p.updatedAt = nowMs;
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

  double get spentToday => activeTransactions
      .where((t) => t.amount < 0 && t.dateIso == todayIso)
      .fold(0.0, (a, t) => a + t.amount.abs());

  double get freeToSpendToday =>
      (dailyAllowanceBase - spentToday).clamp(0.0, 999999.0);

  double get pendingAdvancesTotal =>
      activeAdvances.fold(0.0, (a, d) => a + d.remaining);

  // =========================================================================
  // SERIALIZATION & PER-ENTITY MERGE
  // =========================================================================
  Map<String, dynamic> toJson() => {
        'schemaVersion': 2,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
        'onboardingCompleted': onboardingCompleted,
        'autoCheckUpdates': autoCheckUpdates,
        'milanCalendarEnabled': milanCalendarEnabled,
        'milanNotifyBeforeMins': milanNotifyBeforeMins,
        'lastMilanSyncMs': lastMilanSyncMs,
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
        'waterGoal': waterGoal,
        'stepsGoal': stepsGoal,
        'caloriesGoal': caloriesGoal,
        'proteinGoal': proteinGoal,
        'carbsGoal': carbsGoal,
        'fatsGoal': fatsGoal,
        'lastWorkoutWeekKey': lastWorkoutWeekKey,
        'externalCalendars': externalCalendars.map((c) => c.toJson()).toList(),
        'items': items.map((e) => e.toJson()).toList(),
        'workoutPlans': workoutPlans.map((p) => p.toJson()).toList(),
        'studyExams': studyExams.map((e) => e.toJson()).toList(),
        'studySessions': studySessions.map((s) => s.toJson()).toList(),
        'atlasLogs': atlasLogs.map((a) => a.toJson()).toList(),
        'ptClients': ptClients.map((c) => c.toJson()).toList(),
        'ptBriefs': ptBriefs.map((b) => b.toJson()).toList(),
        'healthHistory': {for (final e in healthHistory.entries) e.key: e.value.toJson()},
        'hrWeekSeries': hrWeekSeries,
        'hrMonthSeries': hrMonthSeries,
        'dailyAllowanceBase': dailyAllowanceBase,
        'savingsJar': savingsJar,
        'savingsGoal': savingsGoal,
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'advances': advances.map((a) => a.toJson()).toList(),
      };

  void _applyJson(Map<String, dynamic> j) {
    lastLocalUpdatedAt = (j['updatedAt'] as num?)?.toInt() ?? lastLocalUpdatedAt;
    onboardingCompleted = j['onboardingCompleted'] == true;
    autoCheckUpdates = j['autoCheckUpdates'] != false;
    milanCalendarEnabled = j['milanCalendarEnabled'] != false;
    milanNotifyBeforeMins = (j['milanNotifyBeforeMins'] as num?)?.toInt();
    lastMilanSyncMs = (j['lastMilanSyncMs'] as num?)?.toInt() ?? 0;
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
    waterGoal = (j['waterGoal'] as num?)?.toInt() ?? waterGoal;
    stepsGoal = (j['stepsGoal'] as num?)?.toInt() ?? stepsGoal;
    caloriesGoal = (j['caloriesGoal'] as num?)?.toInt() ?? caloriesGoal;
    proteinGoal = (j['proteinGoal'] as num?)?.toInt() ?? proteinGoal;
    carbsGoal = (j['carbsGoal'] as num?)?.toInt() ?? carbsGoal;
    fatsGoal = (j['fatsGoal'] as num?)?.toInt() ?? fatsGoal;
    if (j['stats'] is Map) stats = {for (final e in (j['stats'] as Map).entries) '${e.key}': (e.value as num).toInt()};
    if (j['modules'] is Map) modules = {for (final e in (j['modules'] as Map).entries) '${e.key}': e.value == true};
    if (j['subWidgets'] is Map) subWidgets = {for (final e in (j['subWidgets'] as Map).entries) '${e.key}': e.value == true};
    if (j['externalCalendars'] is List) {
      externalCalendars = (j['externalCalendars'] as List).map((x) => ExternalCalendar.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['items'] is List) {
      items = (j['items'] as List).map((x) => ChronosItem.fromJson(Map<String, dynamic>.from(x as Map))).toList();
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
    if (j['ptBriefs'] is List) {
      ptBriefs = (j['ptBriefs'] as List).map((x) => PtBrief.fromJson(Map<String, dynamic>.from(x as Map))).toList();
    }
    if (j['healthHistory'] is Map) {
      healthHistory = {
        for (final e in (j['healthHistory'] as Map).entries)
          '${e.key}': DailyHealthLog.fromJson(Map<String, dynamic>.from(e.value as Map)),
      };
    }
    if (j['hrWeekSeries'] is List) hrWeekSeries = (j['hrWeekSeries'] as List).map((x) => (x as num).toDouble()).toList();
    if (j['hrMonthSeries'] is List) hrMonthSeries = (j['hrMonthSeries'] as List).map((x) => (x as num).toDouble()).toList();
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

  void _mergeRemoteState(Map<String, dynamic> remote, {bool allowPullProfile = false}) {
    final remoteUpdatedAt = (remote['updatedAt'] as num?)?.toInt() ?? 0;

    if (allowPullProfile && remote['onboardingCompleted'] == true) {
      userName = (remote['userName'] ?? userName) as String;
      playerTitle = (remote['playerTitle'] ?? playerTitle) as String;
      university = (remote['university'] ?? university) as String;
      workRole = (remote['workRole'] ?? workRole) as String;
      waterGoal = (remote['waterGoal'] as num?)?.toInt() ?? waterGoal;
      stepsGoal = (remote['stepsGoal'] as num?)?.toInt() ?? stepsGoal;
      proteinGoal = (remote['proteinGoal'] as num?)?.toInt() ?? proteinGoal;
      dailyAllowanceBase = (remote['dailyAllowanceBase'] as num?)?.toDouble() ?? dailyAllowanceBase;
    }

    // Merge RPG progression (mantieni il progresso più alto tra S26 Ultra e Tab S10 Ultra)
    final remLvl = (remote['playerLevel'] as num?)?.toInt() ?? 1;
    final remXp = (remote['playerXp'] as num?)?.toInt() ?? 0;
    if (remLvl > playerLevel || (remLvl == playerLevel && remXp > playerXp)) {
      playerLevel = remLvl;
      playerXp = remXp;
    }
    final remStreak = (remote['streakDays'] as num?)?.toInt() ?? 0;
    if (remStreak > streakDays) streakDays = remStreak;
    if (remote['stats'] is Map) {
      for (final e in (remote['stats'] as Map).entries) {
        final k = '${e.key}';
        final v = (e.value as num).toInt();
        if (v > (stats[k] ?? 0)) stats[k] = v;
      }
    }

    // Merge scalar Finanze quando lo stato remoto è più recente
    if (remoteUpdatedAt > lastLocalUpdatedAt) {
      if (remote['savingsJar'] is num) savingsJar = (remote['savingsJar'] as num).toDouble();
      if (remote['savingsGoal'] is num) savingsGoal = (remote['savingsGoal'] as num).toDouble();
      if (remote['dailyAllowanceBase'] is num) {
        dailyAllowanceBase = (remote['dailyAllowanceBase'] as num).toDouble();
      }
    }

    if (remote['items'] is List) {
      final rem = (remote['items'] as List).map((x) => ChronosItem.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      items = mergeById(items, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['externalCalendars'] is List) {
      final rem = (remote['externalCalendars'] as List).map((x) => ExternalCalendar.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      externalCalendars = mergeById(externalCalendars, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['workoutPlans'] is List) {
      final rem = (remote['workoutPlans'] as List).map((x) => WorkoutPlan.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      workoutPlans = mergeById(workoutPlans, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['studyExams'] is List) {
      final rem = (remote['studyExams'] as List).map((x) => StudyExam.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      studyExams = mergeById(studyExams, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['studySessions'] is List) {
      final rem = (remote['studySessions'] as List).map((x) => StudySession.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      studySessions = mergeById(studySessions, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['ptClients'] is List) {
      final rem = (remote['ptClients'] as List).map((x) => PtClient.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      ptClients = mergeById(ptClients, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['ptBriefs'] is List) {
      final rem = (remote['ptBriefs'] as List).map((x) => PtBrief.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      ptBriefs = mergeById(ptBriefs, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['transactions'] is List) {
      final rem = (remote['transactions'] as List).map((x) => FinanceTransaction.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      transactions = mergeById(transactions, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['advances'] is List) {
      final rem = (remote['advances'] as List).map((x) => SharedAdvance.fromJson(Map<String, dynamic>.from(x as Map))).toList();
      advances = mergeById(advances, rem, idOf: (e) => e.id, updatedAtOf: (e) => e.updatedAt);
    }
    if (remote['healthHistory'] is Map) {
      final rem = {
        for (final e in (remote['healthHistory'] as Map).entries)
          '${e.key}': DailyHealthLog.fromJson(Map<String, dynamic>.from(e.value as Map)),
      };
      healthHistory = mergeHealthLogs(healthHistory, rem);
    }
    if (remote['hrWeekSeries'] is List && (remote['hrWeekSeries'] as List).isNotEmpty) {
      hrWeekSeries = (remote['hrWeekSeries'] as List).map((x) => (x as num).toDouble()).toList();
    }
    if (remote['hrMonthSeries'] is List && (remote['hrMonthSeries'] as List).isNotEmpty) {
      hrMonthSeries = (remote['hrMonthSeries'] as List).map((x) => (x as num).toDouble()).toList();
    }
  }
}
