import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../services/chronos_store.dart';
import '../widgets/glass_card.dart';

class AtlasScreen extends StatefulWidget {
  const AtlasScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<AtlasScreen> createState() => _AtlasScreenState();
}

class _AtlasScreenState extends State<AtlasScreen> {
  bool _onlyToday = true;

  String _fmtDuration(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final logs = _onlyToday
        ? store.atlasLogs.where((a) => ChronosStore.isoOf(a.dateTime) == store.todayIso).toList()
        : store.atlasLogs;

    final watchMins = logs.where((a) => !a.isRead).fold<int>(0, (s, a) => s + a.durationMins);
    final readMins = logs.where((a) => a.isRead).fold<int>(0, (s, a) => s + a.durationMins);
    final readPages = logs.where((a) => a.isRead).fold<int>(0, (s, a) => s + a.pages);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'tiasimo/Atlas · Pirati dei Caraibi',
          title: 'Visti & Letti del Giorno',
          subtitle: 'Diario automatico sincronizzato con lorewatch-sync.json',
          accent: ChronosColors.star,
          trailing: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ChronosColors.star,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: store.syncing ? null : () => store.syncAll(),
            icon: store.syncing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.sync_rounded, size: 17),
            label: const Text('Sync Atlas'),
          ),
        ),
        const SizedBox(height: 14),

        // KPI Grandi: Visione Totale + Lettura Totale
        Row(
          children: [
            Expanded(
              child: ChronosGlass(
                borderColor: ChronosColors.accent.withValues(alpha: 0.40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.play_circle_outline_rounded, color: ChronosColors.accent, size: 18),
                        SizedBox(width: 6),
                        Text('VISIONE TOTALE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: ChronosColors.accent, letterSpacing: 1.0)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _fmtDuration(watchMins),
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      '${logs.where((a) => !a.isRead).length} titoli visti',
                      style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ChronosGlass(
                borderColor: ChronosColors.cyan.withValues(alpha: 0.40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_stories_rounded, color: ChronosColors.cyan, size: 18),
                        SizedBox(width: 6),
                        Text('LETTURA TOTALE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.0)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _fmtDuration(readMins),
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      '$readPages pagine lette',
                      style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Striscia visiva 24 ore (quando durante la giornata ha visto/letto)
        ChronosGlass(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'LINEA TEMPORALE 24 ORE',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.0),
                  ),
                  const Spacer(),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Oggi')),
                      ButtonSegment(value: false, label: Text('Tutti')),
                    ],
                    selected: {_onlyToday},
                    onSelectionChanged: (s) => setState(() => _onlyToday = s.first),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: Row(
                  children: List.generate(24, (hour) {
                    final match = logs.where((a) => a.dateTime.hour == hour).toList();
                    final active = match.isNotEmpty;
                    final col = active ? match.first.accent : Colors.white.withValues(alpha: 0.08);
                    return Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.2),
                        decoration: BoxDecoration(
                          color: active ? col : col,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 6),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('00:00', style: TextStyle(fontSize: 10, color: ChronosColors.textFaint)),
                  Text('06:00', style: TextStyle(fontSize: 10, color: ChronosColors.textFaint)),
                  Text('12:00', style: TextStyle(fontSize: 10, color: ChronosColors.textFaint)),
                  Text('18:00', style: TextStyle(fontSize: 10, color: ChronosColors.textFaint)),
                  Text('23:59', style: TextStyle(fontSize: 10, color: ChronosColors.textFaint)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (logs.isEmpty)
          const ChronosGlass(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Nessun elemento in questo intervallo. Collega il token GitHub nel Profilo per sincronizzare Atlas.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ChronosColors.textDim),
                ),
              ),
            ),
          )
        else
          ...logs.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ChronosGlass(
                  borderColor: item.accent.withValues(alpha: 0.40),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 66,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              item.accent.withValues(alpha: 0.45),
                              item.accent.withValues(alpha: 0.14),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: item.accent.withValues(alpha: 0.55)),
                        ),
                        child: Icon(
                          item.isRead ? Icons.menu_book_rounded : Icons.movie_filter_rounded,
                          color: item.accent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ChronosPill(label: item.type, color: item.accent, filled: true),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat('dd/MM · HH:mm').format(item.dateTime),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: ChronosColors.star,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.title,
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.subtitle} · ${_fmtDuration(item.durationMins)}',
                              style: const TextStyle(fontSize: 12.5, color: ChronosColors.textDim),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }
}
