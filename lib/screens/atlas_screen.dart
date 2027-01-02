import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class AtlasScreen extends StatefulWidget {
  const AtlasScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<AtlasScreen> createState() => _AtlasScreenState();
}

class _AtlasScreenState extends State<AtlasScreen> {
  String _range = 'week'; // 'today' | 'week' | 'all'

  List<AtlasMediaLog> _filteredLogs(ChronosStore s) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 6));
    return s.atlasLogs.where((log) {
      if (_range == 'all') return true;
      final dt = log.dateTime;
      if (_range == 'today') return !dt.isBefore(todayStart);
      return !dt.isBefore(weekStart);
    }).toList();
  }

  String _formatMins(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '$m min';
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final logs = _filteredLogs(s);
    final watched = logs.where((l) => !l.isRead).toList();
    final read = logs.where((l) => l.isRead).toList();
    final watchMins = watched.fold<int>(0, (a, b) => a + b.durationMins);
    final readMins = read.fold<int>(0, (a, b) => a + b.durationMins);
    final isTablet = MediaQuery.sizeOf(context).width >= 840;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'atlas', // Solo sfondo Pirati dei Caraibi!
          title: 'Atlas',
          subtitle: s.gistSync.isConnected
              ? 'Sincronizzato con tiasimo/Atlas · ${logs.length} titoli'
              : 'Collega il token GitHub Gist nel Profilo per sincronizzare Atlas',
          unifiedTheme: s.unifiedTheme,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: '${watched.length} visti · ${read.length} letti',
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: s.syncing ? 'Sincronizzo...' : 'Sync Atlas',
                  icon: Icons.sync_rounded,
                  color: ChronosColors.gold,
                  filled: true,
                  onTap: s.syncing ? null : () => s.syncAll(),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: 'Oggi',
                  color: ChronosColors.gold,
                  filled: _range == 'today',
                  onTap: () => setState(() => _range = 'today'),
                ),
                const SizedBox(width: 6),
                ChronosPill(
                  label: 'Settimana',
                  color: ChronosColors.gold,
                  filled: _range == 'week',
                  onTap: () => setState(() => _range = 'week'),
                ),
                const SizedBox(width: 6),
                ChronosPill(
                  label: 'Tutti',
                  color: ChronosColors.gold,
                  filled: _range == 'all',
                  onTap: () => setState(() => _range = 'all'),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // KPI Visione Totale + Lettura Totale
              Row(
                children: [
                  Expanded(
                    child: BentoCard(
                      accent: ChronosColors.primary,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.movie_filter_rounded, size: 17, color: ChronosColors.primaryLight),
                              const SizedBox(width: 6),
                              Text('Visione Totale', style: ChronosText.sans(12, color: ChronosColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(_formatMins(watchMins), style: ChronosText.mono(22, color: ChronosColors.text)),
                          const SizedBox(height: 2),
                          Text('${watched.length} episodi / film', style: ChronosText.sans(12, color: ChronosColors.primaryLight)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: BentoCard(
                      accent: ChronosColors.gold,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.auto_stories_rounded, size: 17, color: ChronosColors.gold),
                              const SizedBox(width: 6),
                              Text('Lettura Totale', style: ChronosText.sans(12, color: ChronosColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(_formatMins(readMins), style: ChronosText.mono(22, color: ChronosColors.text)),
                          const SizedBox(height: 2),
                          Text('${read.length} capitoli / manga', style: ChronosText.sans(12, color: ChronosColors.gold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (logs.isEmpty)
                EmptyStateCard(
                  icon: Icons.explore_outlined,
                  title: 'Nessun log Atlas in questo periodo',
                  subtitle: s.gistSync.isConnected
                      ? 'Prova a cambiare filtro in "Settimana" o "Tutti", oppure premi Sync Atlas.'
                      : 'Inserisci il tuo GitHub Token (scope gist) nel Profilo per importare automaticamente ciò che guardi e leggi su Atlas.',
                  accent: ChronosColors.gold,
                  actionLabel: s.gistSync.isConnected ? 'Sync Atlas ora' : null,
                  onAction: s.gistSync.isConnected ? () => s.syncAll() : null,
                )
              else if (isTablet)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _mediaColumn('Visti', Icons.play_circle_outline_rounded, ChronosColors.primaryLight, watched)),
                    const SizedBox(width: 16),
                    Expanded(child: _mediaColumn('Letti', Icons.menu_book_rounded, ChronosColors.gold, read)),
                  ],
                )
              else ...[
                _mediaColumn('Visti', Icons.play_circle_outline_rounded, ChronosColors.primaryLight, watched),
                const SizedBox(height: 14),
                _mediaColumn('Letti', Icons.menu_book_rounded, ChronosColors.gold, read),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _mediaColumn(
    String title,
    IconData icon,
    Color accent,
    List<AtlasMediaLog> list,
  ) {
    return BentoCard(
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(title, style: ChronosText.serif(18)),
              const Spacer(),
              ChronosPill(label: '${list.length}', color: accent),
            ],
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Text('Nessun elemento in questo periodo.',
                style: ChronosText.sans(12.5, color: ChronosColors.textMuted))
          else
            for (final log in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ChronosColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: log.accent.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 36,
                        decoration: BoxDecoration(
                          color: log.accent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(log.title, style: ChronosText.sans(14, weight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              '${log.type} · ${log.subtitle}',
                              style: ChronosText.sans(12, color: ChronosColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            DateFormat('dd/MM HH:mm').format(log.dateTime),
                            style: ChronosText.mono(11, color: accent),
                          ),
                          Text(
                            '${log.durationMins} min',
                            style: ChronosText.mono(11, color: ChronosColors.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
