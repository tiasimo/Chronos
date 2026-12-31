import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/glass_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.onNavigate,
  });

  final ChronosStore store;
  final ValueChanged<String> onNavigate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _quickCtrl = TextEditingController();

  @override
  void dispose() {
    _quickCtrl.dispose();
    super.dispose();
  }

  void _quickAdd() {
    final raw = _quickCtrl.text.trim();
    if (raw.isEmpty) return;
    final timeMatch = RegExp(r'\b([01]?\d|2[0-3]):([0-5]\d)\b').firstMatch(raw);
    final time = timeMatch?.group(0);
    final title = time != null ? raw.replaceFirst(time, '').trim() : raw;
    widget.store.addEvent(
      ChronosEvent(
        id: 'ev_${DateTime.now().millisecondsSinceEpoch}',
        title: title.isEmpty ? raw : title,
        subtitle: 'Aggiunto da Oggi',
        dateIso: widget.store.todayIso,
        time: time,
        sourceModule: 'agenda',
        colorHex: 0xFF8C7CFF,
      ),
    );
    _quickCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final isWide = MediaQuery.sizeOf(context).width >= 860;
    final todayEvents = store.todayEvents;
    final doneCount = todayEvents.where((e) => e.done).length;
    final ratio = todayEvents.isEmpty ? 0.0 : doneCount / todayEvents.length;
    final todayAtlas = store.atlasLogs
        .where((a) => ChronosStore.isoOf(a.dateTime) == store.todayIso)
        .toList();

    final eventsCard = ChronosGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: ChronosColors.star, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Missioni & Eventi di Oggi',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                'Tocca per note / modifica',
                style: TextStyle(
                  fontSize: 11,
                  color: ChronosColors.textDim.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickCtrl,
                  onSubmitted: (_) => _quickAdd(),
                  decoration: const InputDecoration(
                    hintText: 'Aggiunta rapida (es. "18:30 Riscaldamento spalle")',
                    prefixIcon: Icon(Icons.add_rounded, size: 19),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ChronosColors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _quickAdd,
                child: const Text('Aggiungi'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (todayEvents.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'Nessun evento per oggi. Aggiungine uno qui sopra o dai moduli.',
                  style: TextStyle(color: ChronosColors.textDim, fontSize: 13),
                ),
              ),
            )
          else
            ...todayEvents.map((ev) => _EventTile(
                  event: ev,
                  onToggle: () => store.toggleEventDone(ev.id),
                  onOpenDetail: () => showEventDetailSheet(context, store, ev),
                )),
        ],
      ),
    );

    final rightColumn = Column(
      children: [
        // Stato Player RPG
        ChronosGlass(
          borderColor: ChronosColors.accent.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [ChronosColors.accent, ChronosColors.sky],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'LV ${store.playerLevel}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.playerTitle.isNotEmpty ? store.playerTitle : 'Giocatore Chronos',
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '${store.playerXp} / ${store.playerXpMax} XP · Serie ${store.streakDays} giorni',
                          style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: (store.playerXp / store.playerXpMax).clamp(0.0, 1.0),
                  backgroundColor: Colors.white10,
                  valueColor: const AlwaysStoppedAnimation(ChronosColors.accent),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: store.stats.entries
                    .map((e) => ChronosPill(
                          label: '${e.key} ${e.value}',
                          color: e.key == 'FOR'
                              ? ChronosColors.sky
                              : e.key == 'INT'
                                  ? ChronosColors.star
                                  : e.key == 'CUL'
                                      ? ChronosColors.accentHot
                                      : ChronosColors.emerald,
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Feed live Atlas
        ChronosGlass(
          borderColor: ChronosColors.star.withValues(alpha: 0.30),
          onTap: () => widget.onNavigate('atlas'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: ChronosColors.star, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Atlas · Visti & Letti Oggi',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  ChronosPill(
                    label: '${todayAtlas.length} elementi',
                    color: ChronosColors.star,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (todayAtlas.isEmpty)
                const Text(
                  'Nessuna attività Atlas registrata oggi.',
                  style: TextStyle(color: ChronosColors.textDim, fontSize: 12.5),
                )
              else
                ...todayAtlas.take(3).map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: item.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                                ),
                                Text(
                                  '${item.type} · ${item.subtitle}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            DateFormat('HH:mm').format(item.dateTime),
                            style: const TextStyle(
                              fontSize: 12,
                              color: ChronosColors.star,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    )),
            ],
          ),
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: DateFormat('EEEE d MMMM').format(DateTime.now()),
          title: 'Ciao ${store.userName}',
          subtitle: doneCount == todayEvents.length && todayEvents.isNotEmpty
              ? 'Tutte le missioni di oggi completate — il cielo risplende!'
              : '$doneCount su ${todayEvents.length} missioni completate oggi · ${store.steps} passi',
          accent: ChronosColors.accent,
        ),
        const SizedBox(height: 16),
        // Barra KPI sintetica
        ChronosGlass(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 5.5,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation(ChronosColors.star),
                    ),
                    Center(
                      child: Text(
                        '${(ratio * 100).round()}%',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChronosPill(
                      label: 'Serie ${store.streakDays}g',
                      icon: Icons.local_fire_department_rounded,
                      color: ChronosColors.star,
                    ),
                    ChronosPill(
                      label: '${store.waterGlasses}/${store.waterGoal} acqua',
                      icon: Icons.water_drop_rounded,
                      color: ChronosColors.sky,
                    ),
                    ChronosPill(
                      label: store.heartRateNow > 0 ? '${store.heartRateNow} bpm' : '-- bpm',
                      icon: Icons.favorite_rounded,
                      color: ChronosColors.rose,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: eventsCard),
              const SizedBox(width: 14),
              Expanded(flex: 2, child: rightColumn),
            ],
          )
        else ...[
          eventsCard,
          const SizedBox(height: 14),
          rightColumn,
        ],
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.onToggle,
    required this.onOpenDetail,
  });

  final ChronosEvent event;
  final VoidCallback onToggle;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: event.done
              ? ChronosColors.emerald.withValues(alpha: 0.28)
              : event.color.withValues(alpha: 0.28),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onOpenDetail,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onToggle,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: event.done ? ChronosColors.emerald : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: event.done ? ChronosColors.emerald : event.color,
                        width: 2,
                      ),
                    ),
                    child: event.done
                        ? const Icon(Icons.check_rounded, size: 15, color: Colors.black)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          decoration: event.done ? TextDecoration.lineThrough : null,
                          color: event.done ? ChronosColors.textDim : ChronosColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (event.subtitle.isNotEmpty)
                            Flexible(
                              child: Text(
                                event.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim),
                              ),
                            ),
                          if (event.notes.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.notes_rounded, size: 13, color: ChronosColors.star),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      event.time ?? 'Giorno',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: event.color,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: ChronosColors.textFaint),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
