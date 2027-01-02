import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.store, required this.onClose});

  final ChronosStore store;
  final VoidCallback onClose;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _tab = 'connections'; // connections | modules | profile
  final TextEditingController _tokenCtrl = TextEditingController();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _uniCtrl;
  late final TextEditingController _roleCtrl;
  late final TextEditingController _waterCtrl;
  late final TextEditingController _stepsCtrl;
  late final TextEditingController _budgetCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    _nameCtrl = TextEditingController(text: s.userName);
    _titleCtrl = TextEditingController(text: s.playerTitle);
    _uniCtrl = TextEditingController(text: s.university);
    _roleCtrl = TextEditingController(text: s.workRole);
    _waterCtrl = TextEditingController(text: '${s.waterGoal}');
    _stepsCtrl = TextEditingController(text: '${s.stepsGoal}');
    _budgetCtrl = TextEditingController(text: s.dailyAllowanceBase.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    _uniCtrl.dispose();
    _roleCtrl.dispose();
    _waterCtrl.dispose();
    _stepsCtrl.dispose();
    _budgetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'profile',
          title: s.userName.isEmpty ? 'Profilo & Impostazioni' : s.userName,
          subtitle: 'Connessioni, Moduli, Watch Ultra 2 e Aggiornamenti',
          unifiedTheme: s.unifiedTheme,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: 'LVL ${s.playerLevel}',
          actions: [
            ChronosPill(
              label: 'Indietro',
              icon: Icons.arrow_back_rounded,
              color: ChronosColors.textSecondary,
              onTap: widget.onClose,
            ),
          ],
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: 'Connessioni & Sync',
                  color: ChronosColors.primaryLight,
                  filled: _tab == 'connections',
                  onTap: () => setState(() => _tab = 'connections'),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: 'Moduli & Watch',
                  color: ChronosColors.teal,
                  filled: _tab == 'modules',
                  onTap: () => setState(() => _tab = 'modules'),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: 'Dati Profilo',
                  color: ChronosColors.gold,
                  filled: _tab == 'profile',
                  onTap: () => setState(() => _tab = 'profile'),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (_tab == 'connections') _buildConnectionsTab(context, s),
              if (_tab == 'modules') _buildModulesTab(s),
              if (_tab == 'profile') _buildProfileTab(context, s),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildConnectionsTab(BuildContext context, ChronosStore s) {
    return Column(
      children: [
        // 1. GitHub Gist Cloud Sync & tiasimo/Atlas
        BentoCard(
          accent: ChronosColors.gold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.cloud_sync_rounded, color: ChronosColors.gold, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'GitHub Gist & tiasimo/Atlas',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ChronosText.serif(17),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChronosPill(
                    label: s.gistSync.isConnected ? 'Collegato' : 'Non collegato',
                    color: s.gistSync.isConnected ? ChronosColors.teal : ChronosColors.textMuted,
                    filled: s.gistSync.isConnected,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                s.lastSyncMessage,
                style: ChronosText.sans(12.5, color: ChronosColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (!s.gistSync.isConnected) ...[
                TextField(
                  controller: _tokenCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'GitHub Personal Access Token (scope: gist)',
                    hintText: 'ghp_...',
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: s.syncing
                        ? null
                        : () async {
                            final err = await s.connectGitHubToken(_tokenCtrl.text);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  err ?? 'Collegato a GitHub Gist e Atlas (${s.gistSync.githubLogin})!',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: const Text('Collega GitHub & Atlas'),
                  ),
                ),
              ] else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: s.syncing ? null : () => s.syncAll(),
                      icon: const Icon(Icons.sync_rounded, size: 17),
                      label: Text(s.syncing ? 'Sincronizzo...' : 'Sincronizza ora'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await s.gistSync.disconnect();
                        s.lastSyncMessage = 'Disconnesso da GitHub Gist.';
                        s.persist(syncCloud: false);
                      },
                      icon: const Icon(Icons.link_off_rounded, size: 17),
                      label: const Text('Disconnetti'),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. AC Milan Calendario & Notifiche
        BentoCard(
          accent: ChronosColors.milanRed,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.milanCalendarEnabled,
                onChanged: (v) {
                  s.milanCalendarEnabled = v;
                  s.persist();
                  if (v) s.syncMilan(force: true);
                },
                title: Text('Calendario & Risultati AC Milan', style: ChronosText.serif(17)),
                subtitle: Text(
                  'Partite Serie A e Champions aggiunte automaticamente in Agenda come eventi',
                  style: ChronosText.sans(12, color: ChronosColors.textMuted),
                ),
              ),
              if (s.milanCalendarEnabled) ...[
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  initialValue: s.milanNotifyBeforeMins,
                  decoration: const InputDecoration(labelText: 'Notifica pre-partita'),
                  items: const [
                    DropdownMenuItem<int?>(value: null, child: Text('Nessuna notifica')),
                    DropdownMenuItem<int?>(value: 15, child: Text('15 minuti prima')),
                    DropdownMenuItem<int?>(value: 30, child: Text('30 minuti prima')),
                    DropdownMenuItem<int?>(value: 60, child: Text('1 ora prima')),
                  ],
                  onChanged: (v) {
                    s.milanNotifyBeforeMins = v;
                    s.persist();
                    s.syncMilan(force: true);
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => s.syncMilan(force: true),
                  icon: const Icon(Icons.sports_soccer_rounded, size: 17),
                  label: const Text('Aggiorna calendario Milan ora'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Watch Ultra 2 + Notifiche Android + Widget Mensile
        BentoCard(
          accent: ChronosColors.teal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Samsung Watch, Notifiche & Widget', style: ChronosText.serif(17)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await s.syncWatchUltra();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Health Connect sincronizzato con Watch Ultra 2!'
                                : 'Nessuna nuova lettura locale da Health Connect.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.watch_rounded, size: 17),
                    label: const Text('Sync Watch Ultra 2'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final granted = await s.nativeBridge.requestNotificationPermission();
                      await s.rescheduleNotifications();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            granted
                                ? 'Notifiche Android attive e rischedulate.'
                                : 'Consenti le notifiche nelle impostazioni di sistema Android.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.notifications_active_outlined, size: 17),
                    label: const Text('Abilita Notifiche'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await s.pushWidgetSnapshot();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Widget Android Calendario Mensile aggiornato!'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.widgets_outlined, size: 17),
                    label: const Text('Aggiorna Widget Home'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Aggiornamenti Automatici In-App
        AnimatedBuilder(
          animation: s.updater,
          builder: (_, __) {
            final u = s.updater;
            final avail = u.availableUpdate;
            return BentoCard(
              accent: ChronosColors.primary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.system_update_rounded, color: ChronosColors.primaryLight, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Aggiornamenti Chronos',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChronosText.serif(17),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(u.currentLabel, style: ChronosText.mono(11, color: ChronosColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: s.autoCheckUpdates,
                    onChanged: (v) {
                      s.autoCheckUpdates = v;
                      s.persist();
                    },
                    title: const Text('Controllo automatico all’avvio', style: TextStyle(fontSize: 13)),
                  ),
                  if (u.statusMessage.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(u.statusMessage, style: ChronosText.sans(12, color: ChronosColors.textSecondary)),
                    ),
                  if (u.downloading)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LinearProgressIndicator(value: u.downloadProgress),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: u.checking ? null : () => u.checkForUpdates(silent: false),
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: Text(u.checking ? 'Controllo...' : 'Controlla ora'),
                      ),
                      if (avail != null)
                        FilledButton.icon(
                          onPressed: u.downloading
                              ? null
                              : () async {
                                  final err = await u.downloadAndInstall(avail);
                                  if (err != null && context.mounted) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(content: Text(err)));
                                  }
                                },
                          icon: const Icon(Icons.download_rounded, size: 17),
                          label: Text('Installa v${avail.version}'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 5. Calendari Esterni (.ics) — Aggiungi, Rinomina, Colore, Attiva/Disattiva
        _buildExternalCalendarsCard(context, s),
      ],
    );
  }

  Widget _buildExternalCalendarsCard(BuildContext context, ChronosStore s) {
    final cals = s.activeCalendars;
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Calendari Esterni (.ics)',
            subtitle: 'Google Calendar, Università, Lavoro (con supporto RRULE)',
            trailing: IconButton.outlined(
              onPressed: () => _showCalendarDialog(context, s),
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 10),
          if (cals.isEmpty)
            Text(
              'Nessun calendario esterno configurato. Tocca + per aggiungere un URL .ics.',
              style: ChronosText.sans(12.5, color: ChronosColors.textMuted),
            )
          else
            for (final cal in cals)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: cal.color, radius: 10),
                title: Text(cal.name, style: ChronosText.sans(14, weight: FontWeight.w600)),
                subtitle: Text(
                  cal.icsUrl.isEmpty ? cal.source : cal.icsUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChronosText.sans(11.5, color: ChronosColors.textMuted),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: cal.enabled,
                      onChanged: (v) {
                        cal.enabled = v;
                        cal.updatedAt = DateTime.now().millisecondsSinceEpoch;
                        s.persist();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () => _showCalendarDialog(context, s, existing: cal),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.rose),
                      onPressed: () => s.deleteExternalCalendar(cal.id),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildModulesTab(ChronosStore s) {
    const modLabels = {
      'home': 'Oggi (Home)',
      'calendar': 'Agenda & Calendario',
      'gym': 'Palestra (Solo Leveling)',
      'study': 'Studio (Biblioteca Arcana)',
      'work': 'Lavoro PT',
      'health': 'Salute & Watch Ultra 2',
      'atlas': 'Atlas (Film, Anime, Manga)',
      'finances': 'Finanze (Pianeta del Tesoro)',
    };
    const watchLabels = {
      'watchHeartRate': 'Grafico Battito Cardiaco (G/S/M)',
      'watchBiaSpo2': 'Sensori BIA, SpO2, HRV & Kcal',
      'watchSteps': 'Contapassi giornaliero',
      'watchSleep': 'Arco Sonno & Recupero',
      'livingParticles': 'Particelle e animazioni diorama 60fps',
    };

    return Column(
      children: [
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Moduli Visibili', style: ChronosText.serif(17)),
              const SizedBox(height: 8),
              for (final entry in modLabels.entries)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.modules[entry.key] != false,
                  onChanged: entry.key == 'home'
                      ? null
                      : (v) {
                          s.modules[entry.key] = v;
                          s.persist();
                        },
                  title: Text(entry.value, style: ChronosText.sans(13.5)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sensori Watch & Stile Visivo', style: ChronosText.serif(17)),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.unifiedTheme,
                onChanged: (v) {
                  s.unifiedTheme = v;
                  s.persist();
                },
                title: Text('Sfondo unificato su tutti i moduli', style: ChronosText.sans(13.5)),
              ),
              for (final entry in watchLabels.entries)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.subWidgets[entry.key] != false,
                  onChanged: (v) {
                    s.subWidgets[entry.key] = v;
                    s.persist();
                  },
                  title: Text(entry.value, style: ChronosText.sans(13.5)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileTab(BuildContext context, ChronosStore s) {
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dati Personali & Obiettivi', style: ChronosText.serif(17)),
          const SizedBox(height: 12),
          TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Nome')),
          const SizedBox(height: 10),
          TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Titolo RPG (opzionale)')),
          const SizedBox(height: 10),
          TextField(controller: _uniCtrl, decoration: const InputDecoration(labelText: 'Università / Corso')),
          const SizedBox(height: 10),
          TextField(controller: _roleCtrl, decoration: const InputDecoration(labelText: 'Lavoro')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _waterCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Bicchieri/giorno'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _stepsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Passi/giorno'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Budget €/gg'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    s.userName = _nameCtrl.text.trim();
                    s.playerTitle = _titleCtrl.text.trim();
                    s.university = _uniCtrl.text.trim();
                    s.workRole = _roleCtrl.text.trim();
                    s.waterGoal = int.tryParse(_waterCtrl.text) ?? s.waterGoal;
                    s.stepsGoal = int.tryParse(_stepsCtrl.text) ?? s.stepsGoal;
                    s.dailyAllowanceBase =
                        double.tryParse(_budgetCtrl.text.replaceAll(',', '.')) ?? s.dailyAllowanceBase;
                    s.persist();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Profilo salvato.')),
                    );
                  },
                  icon: const Icon(Icons.save_rounded, size: 17),
                  label: const Text('Salva Profilo'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => s.reopenOnboarding(),
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: const Text('Riapri configurazione guidata'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCalendarDialog(
    BuildContext context,
    ChronosStore s, {
    ExternalCalendar? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final urlCtrl = TextEditingController(text: existing?.icsUrl ?? '');
    int colorHex = existing?.colorHex ?? 0xFF7C83FF;
    const colors = [0xFF7C83FF, 0xFF3CDDC7, 0xFFEEC063, 0xFFFFB4AB, 0xFF60A5FA, 0xFFE11D48];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Aggiungi Calendario' : 'Modifica Calendario',
              style: ChronosText.serif(19)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nome calendario')),
              const SizedBox(height: 10),
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'URL .ics (Google / Apple / Uni)')),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: colors.map((hex) {
                  final sel = colorHex == hex;
                  return GestureDetector(
                    onTap: () => setS(() => colorHex = hex),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sel ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                if (existing != null) {
                  existing.name = nameCtrl.text.trim();
                  existing.icsUrl = urlCtrl.text.trim();
                  existing.colorHex = colorHex;
                  existing.updatedAt = DateTime.now().millisecondsSinceEpoch;
                  s.persist();
                } else {
                  s.addExternalCalendar(
                    ExternalCalendar(
                      id: 'cal_${DateTime.now().millisecondsSinceEpoch}',
                      name: nameCtrl.text.trim(),
                      source: 'URL .ics',
                      colorHex: colorHex,
                      icsUrl: urlCtrl.text.trim(),
                    ),
                  );
                }
                Navigator.pop(ctx);
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }
}
