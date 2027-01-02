import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/anatomy_and_charts.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/glass_card.dart';
import '../widgets/item_creator_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, required this.onNavigate});

  final ChronosStore store;
  final ValueChanged<String> onNavigate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _quickCtrl = TextEditingController();

  @override
  void dispose() {
    _quickCtrl.dispose();
    super.dispose();
  }

  String _greeting(String name) {
    final h = DateTime.now().hour;
    final prefix = h < 12 ? 'Buongiorno' : (h < 18 ? 'Buon pomeriggio' : 'Buonasera');
    return name.trim().isEmpty ? prefix : '$prefix, ${name.trim()}';
  }

  Map<String, int> _buildActivityMap(ChronosStore s) {
    final map = <String, int>{};
    for (final it in s.items) {
      if (it.isDeleted) continue;
      if (it.recurrence.isRepeating) {
        for (final d in it.completedDates) {
          map[d] = (map[d] ?? 0) + 1;
        }
      } else if (it.kind == ItemKind.task && it.done) {
        map[it.dateIso] = (map[it.dateIso] ?? 0) + 1;
      } else if (it.sourceModule == 'gym' || it.sourceModule == 'atlas') {
        map[it.dateIso] = (map[it.dateIso] ?? 0) + 1;
      }
    }
    for (final ss in s.activeStudySessions.where((x) => x.done)) {
      map[ss.dateIso] = (map[ss.dateIso] ?? 0) + 1;
    }
    return map;
  }

  void _quickAddTask() {
    final text = _quickCtrl.text.trim();
    if (text.isEmpty) return;
    widget.store.addItem(
      ChronosItem(
        id: 'it_${DateTime.now().millisecondsSinceEpoch}',
        kind: ItemKind.task,
        title: text,
        subtitle: 'Oggi',
        dateIso: widget.store.todayIso,
        sourceModule: 'agenda',
        colorHex: 0xFF7C83FF,
      ),
    );
    _quickCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final todayList = s.todayItems;
    final overdue = s.overdueTasks;
    final todayTasks = todayList.where((i) => i.kind == ItemKind.task).toList();
    final doneTasks = todayTasks.where((i) => i.done).length;
    final progress = todayTasks.isEmpty ? 0.0 : doneTasks / todayTasks.length;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;
    final dateStr = DateFormat('EEEE d MMMM', 'it_IT').format(DateTime.now());
    final capDate = dateStr.isEmpty ? '' : dateStr[0].toUpperCase() + dateStr.substring(1);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'home',
          title: _greeting(s.userName),
          subtitle: '$capDate · ${currentTimeOfDayLabel()}',
          unifiedTheme: s.unifiedTheme,
          progress: progress,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: todayTasks.isEmpty
              ? 'Giornata libera'
              : '$doneTasks/${todayTasks.length} attività',
          onHotspotTap: () {
            final next = todayTasks.where((t) => !t.done).toList();
            if (next.isNotEmpty) {
              s.toggleTaskDone(next.first.id, occurrenceDateIso: s.todayIso);
            }
          },
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: '+ Nuova voce',
                  icon: Icons.add_rounded,
                  color: ChronosColors.primary,
                  filled: true,
                  onTap: () => showItemCreatorSheet(context, s),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: 'Agenda',
                  icon: Icons.calendar_month_rounded,
                  color: ChronosColors.primaryLight,
                  onTap: () => widget.onNavigate('calendar'),
                ),
                if (s.gistSync.isConnected) ...[
                  const SizedBox(width: 8),
                  ChronosPill(
                    label: s.syncing ? 'Sincronizzo...' : 'Sync',
                    icon: Icons.sync_rounded,
                    color: ChronosColors.teal,
                    onTap: s.syncing ? null : () => s.syncAll(),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // 1. SEZIONE CONDIZIONALE "IN ARRETRATO" (SOLO Task scadute, MAI Eventi!)
              if (overdue.isNotEmpty) ...[
                _buildOverdueCard(context, s, overdue),
                const SizedBox(height: 16),
              ],

              // 2. GRIGLIA BENTO PRINCIPALE (2 colonne su Tab S10 Ultra, 1 su S26 Ultra)
              if (isTablet)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        children: [
                          _buildTodayCard(context, s, todayList),
                          const SizedBox(height: 14),
                          DayWaveCard(items: todayList),
                          const SizedBox(height: 14),
                          ConsistencyHeatmapCard(activityByIso: _buildActivityMap(s)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 4,
                      child: Column(
                        children: [
                          PouringWaterCard(
                            glasses: s.todayHealth.waterGlasses,
                            goal: s.waterGoal,
                            animate: s.subWidgets['livingParticles'] != false,
                            onAdd: () {
                              s.todayHealth.waterGlasses += 1;
                              s.todayHealth.updatedAt = DateTime.now().millisecondsSinceEpoch;
                              s.awardXp(10, 'RES');
                              s.persist();
                            },
                            onRemove: () {
                              if (s.todayHealth.waterGlasses > 0) {
                                s.todayHealth.waterGlasses -= 1;
                                s.todayHealth.updatedAt = DateTime.now().millisecondsSinceEpoch;
                                s.persist();
                              }
                            },
                          ),
                          if (s.milanCalendarEnabled &&
                              (s.nextMilanMatch != null || s.lastMilanResult != null)) ...[
                            const SizedBox(height: 14),
                            _buildMilanMiniCard(context, s),
                          ],
                          const SizedBox(height: 14),
                          RpgEvolutionCard(
                            level: s.playerLevel,
                            xp: s.playerXp,
                            xpMax: s.playerXpMax,
                            streakDays: s.streakDays,
                            stats: s.stats,
                          ),
                          const SizedBox(height: 14),
                          LifeBalanceCard(stats: s.stats),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    _buildTodayCard(context, s, todayList),
                    const SizedBox(height: 14),
                    PouringWaterCard(
                      glasses: s.todayHealth.waterGlasses,
                      goal: s.waterGoal,
                      animate: s.subWidgets['livingParticles'] != false,
                      onAdd: () {
                        s.todayHealth.waterGlasses += 1;
                        s.todayHealth.updatedAt = DateTime.now().millisecondsSinceEpoch;
                        s.awardXp(10, 'RES');
                        s.persist();
                      },
                      onRemove: () {
                        if (s.todayHealth.waterGlasses > 0) {
                          s.todayHealth.waterGlasses -= 1;
                          s.todayHealth.updatedAt = DateTime.now().millisecondsSinceEpoch;
                          s.persist();
                        }
                      },
                    ),
                    if (s.milanCalendarEnabled &&
                        (s.nextMilanMatch != null || s.lastMilanResult != null)) ...[
                      const SizedBox(height: 14),
                      _buildMilanMiniCard(context, s),
                    ],
                    const SizedBox(height: 14),
                    DayWaveCard(items: todayList),
                    const SizedBox(height: 14),
                    RpgEvolutionCard(
                      level: s.playerLevel,
                      xp: s.playerXp,
                      xpMax: s.playerXpMax,
                      streakDays: s.streakDays,
                      stats: s.stats,
                    ),
                    const SizedBox(height: 14),
                    LifeBalanceCard(stats: s.stats),
                    const SizedBox(height: 14),
                    ConsistencyHeatmapCard(activityByIso: _buildActivityMap(s)),
                  ],
                ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildOverdueCard(BuildContext context, ChronosStore s, List<ChronosItem> overdue) {
    return BentoCard(
      accent: ChronosColors.rose,
      surfaceColor: const Color(0xFF231828).withValues(alpha: 0.92),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_toggle_off_rounded, color: ChronosColors.rose, size: 19),
              const SizedBox(width: 8),
              Text('In arretrato', style: ChronosText.serif(18, color: ChronosColors.rose)),
              const SizedBox(width: 8),
              ChronosPill(
                label: '${overdue.length}',
                color: ChronosColors.rose,
                filled: true,
              ),
              const Spacer(),
              Text(
                'Solo attività',
                style: ChronosText.sans(11, color: ChronosColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < overdue.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _overdueRow(context, s, overdue[i]),
          ],
        ],
      ),
    );
  }

  Widget _overdueRow(BuildContext context, ChronosStore s, ChronosItem task) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => showItemDetailSheet(context, s, task),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: ChronosColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ChronosColors.rose.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ChronosText.sans(13.5, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Scaduta il ${task.dateIso}${task.subtitle.isNotEmpty ? ' · ${task.subtitle}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ChronosText.mono(11, color: ChronosColors.rose),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ChronosPill(
              label: 'Fatto',
              icon: Icons.check_rounded,
              color: ChronosColors.teal,
              onTap: () => s.toggleTaskDone(task.id, occurrenceDateIso: task.dateIso),
            ),
            const SizedBox(width: 6),
            ChronosPill(
              label: 'Oggi',
              icon: Icons.today_rounded,
              color: ChronosColors.gold,
              onTap: () => s.postponeTaskToToday(task.id, occurrenceDateIso: task.dateIso),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayCard(BuildContext context, ChronosStore s, List<ChronosItem> todayList) {
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Oggi',
            subtitle: '${todayList.length} voci in programma',
            trailing: IconButton.outlined(
              onPressed: () => showItemCreatorSheet(context, s),
              tooltip: 'Nuova voce',
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickCtrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _quickAddTask(),
                  decoration: const InputDecoration(
                    hintText: 'Aggiungi attività rapida per oggi...',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _quickAddTask,
                child: const Text('Aggiungi'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (todayList.isEmpty)
            EmptyStateCard(
              icon: Icons.wb_twilight_rounded,
              title: 'Giornata pulita',
              subtitle: 'Aggiungi una task qui sopra oppure pianifica da Agenda, Studio o Lavoro PT.',
              actionLabel: 'Crea voce',
              onAction: () => showItemCreatorSheet(context, s),
            )
          else
            Column(
              children: [
                for (var i = 0; i < todayList.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  HabitTile(
                    item: todayList[i],
                    onToggle: () => s.toggleTaskDone(
                      todayList[i].id,
                      occurrenceDateIso: s.todayIso,
                    ),
                    onTap: () => showItemDetailSheet(context, s, todayList[i]),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMilanMiniCard(BuildContext context, ChronosStore s) {
    final next = s.nextMilanMatch;
    final last = s.lastMilanResult;
    return BentoCard(
      accent: ChronosColors.milanRed,
      onTap: () => widget.onNavigate('calendar'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: ChronosColors.milanRed.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.sports_soccer_rounded, size: 16, color: ChronosColors.milanRed),
              ),
              const SizedBox(width: 10),
              Text('AC Milan', style: ChronosText.serif(16)),
              const Spacer(),
              const ChronosPill(label: 'Agenda', color: ChronosColors.milanRed),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 10),
            Text('Prossima partita', style: ChronosText.sans(11, color: ChronosColors.textMuted)),
            const SizedBox(height: 2),
            Text(next.title, style: ChronosText.sans(14, weight: FontWeight.w700)),
            Text(
              '${next.dateIso}${next.time != null ? ' · ${next.time}' : ''} · ${next.subtitle}',
              style: ChronosText.mono(11.5, color: ChronosColors.rose),
            ),
          ],
          if (last != null) ...[
            const SizedBox(height: 10),
            Text('Ultimo risultato', style: ChronosText.sans(11, color: ChronosColors.textMuted)),
            const SizedBox(height: 2),
            Text(last.title, style: ChronosText.sans(13, weight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}
