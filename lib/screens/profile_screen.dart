import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/glass_card.dart';
import '../widgets/update_dialog.dart';

const _calColors = <int>[
  0xFF8C7CFF,
  0xFF38BDF8,
  0xFFFFC23A,
  0xFF34D399,
  0xFFFB7185,
  0xFFE2C08D,
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.store, required this.onClose});
  final ChronosStore store;
  final VoidCallback onClose;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _tab = 0; // 0=Connessioni & Sync, 1=Moduli & Aspetto, 2=Dati Profilo

  // GitHub Token
  final _tokenCtrl = TextEditingController();
  String? _tokenFeedback;

  // Nuovo Calendario Esterno
  final _newCalNameCtrl = TextEditingController();
  final _newCalUrlCtrl = TextEditingController();
  int _newCalColor = _calColors.first;

  // Profilo dati
  late final TextEditingController _nameCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _uniCtrl;
  late final TextEditingController _workCtrl;
  late final TextEditingController _stepsGoalCtrl;
  late final TextEditingController _waterGoalCtrl;
  late final TextEditingController _proteinGoalCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    _nameCtrl = TextEditingController(text: s.userName);
    _titleCtrl = TextEditingController(text: s.playerTitle);
    _uniCtrl = TextEditingController(text: s.university);
    _workCtrl = TextEditingController(text: s.workRole);
    _stepsGoalCtrl = TextEditingController(text: '${s.stepsGoal}');
    _waterGoalCtrl = TextEditingController(text: '${s.waterGoal}');
    _proteinGoalCtrl = TextEditingController(text: '${s.proteinGoal}');
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _newCalNameCtrl.dispose();
    _newCalUrlCtrl.dispose();
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    _uniCtrl.dispose();
    _workCtrl.dispose();
    _stepsGoalCtrl.dispose();
    _waterGoalCtrl.dispose();
    _proteinGoalCtrl.dispose();
    super.dispose();
  }

  void _addCalendar() {
    final name = _newCalNameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.store.externalCalendars.add(
      ExternalCalendar(
        id: 'cal_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        source: _newCalUrlCtrl.text.trim().isNotEmpty ? 'URL .ics' : 'Personalizzato',
        colorHex: _newCalColor,
        icsUrl: _newCalUrlCtrl.text.trim(),
        enabled: true,
      ),
    );
    _newCalNameCtrl.clear();
    _newCalUrlCtrl.clear();
    widget.store.persist();
  }

  Future<void> _renameCalendarDialog(ExternalCalendar cal) async {
    final ctrl = TextEditingController(text: cal.name);
    final urlCtrl = TextEditingController(text: cal.icsUrl);
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ChronosColors.surface,
        title: const Text('Modifica Calendario'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Nome calendario')),
            const SizedBox(height: 10),
            TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'URL .ics (opzionale)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) cal.name = ctrl.text.trim();
              cal.icsUrl = urlCtrl.text.trim();
              widget.store.persist();
              Navigator.pop(context);
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    urlCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'Santuario Personale · Ossidiana & Oro',
          title: 'Profilo & Impostazioni',
          subtitle: '${store.userName} · ${store.workRole} · ${store.university}',
          accent: ChronosColors.champagne,
          trailing: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: ChronosColors.champagne,
              side: BorderSide(color: ChronosColors.champagne.withValues(alpha: 0.45)),
            ),
            onPressed: widget.onClose,
            icon: const Icon(Icons.close_rounded, size: 17),
            label: const Text('Chiudi'),
          ),
        ),
        const SizedBox(height: 14),

        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Connessioni')),
            ButtonSegment(value: 1, label: Text('Moduli & Watch')),
            ButtonSegment(value: 2, label: Text('Dati Profilo')),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: 14),

        if (_tab == 0) ...[
          // 1. Connessione GitHub Gist (Sync S26 Ultra <-> Tab S10 Ultra + tiasimo/Atlas)
          ChronosGlass(
            borderColor: ChronosColors.champagne.withValues(alpha: 0.40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cloud_sync_rounded, color: ChronosColors.champagne, size: 22),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Sync Dispositivi & tiasimo/Atlas', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                    ChronosPill(
                      label: store.gistSync.isConnected ? 'Connesso' : 'Locale',
                      color: store.gistSync.isConnected ? ChronosColors.emerald : ChronosColors.textDim,
                      filled: store.gistSync.isConnected,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  store.lastSyncMessage,
                  style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                ),
                const SizedBox(height: 12),
                if (!store.gistSync.isConnected) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ChronosColors.champagne.withValues(alpha: 0.25)),
                    ),
                    child: const Text(
                      'Inserisci il tuo GitHub Personal Access Token (classic, inizia con ghp_...) con permesso "gist" — lo stesso token usato su Atlas (lorewatch-sync.json).',
                      style: TextStyle(fontSize: 12, color: ChronosColors.textDim, height: 1.35),
                    ),
                  ),
                  TextField(
                    controller: _tokenCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'GitHub Personal Access Token (scope: gist)',
                      hintText: 'ghp_... (lo stesso token usato su Atlas)',
                    ),
                  ),
                  if (_tokenFeedback != null) ...[
                    const SizedBox(height: 6),
                    Text(_tokenFeedback!, style: const TextStyle(color: ChronosColors.rose, fontSize: 12)),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.champagne, foregroundColor: Colors.black),
                      onPressed: () async {
                        final err = await store.connectGitHubToken(_tokenCtrl.text);
                        setState(() => _tokenFeedback = err);
                        if (err == null) _tokenCtrl.clear();
                      },
                      icon: const Icon(Icons.link_rounded),
                      label: const Text('Collega GitHub Gist & Atlas'),
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: ChronosColors.champagne, foregroundColor: Colors.black),
                          onPressed: store.syncing ? null : () => store.syncAll(),
                          icon: const Icon(Icons.sync_rounded, size: 18),
                          label: const Text('Sincronizza ora'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: ChronosColors.rose),
                        onPressed: () async {
                          await store.gistSync.disconnect();
                          store.persist();
                        },
                        child: const Text('Disconnetti'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Android Health Connect (Galaxy Watch Ultra)
          ChronosGlass(
            borderColor: ChronosColors.emerald.withValues(alpha: 0.35),
            child: Row(
              children: [
                const Icon(Icons.watch_rounded, color: ChronosColors.emerald, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Android Health Connect', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                      Text(
                        store.healthConnectEnabled
                            ? 'Samsung Galaxy Watch Ultra collegato'
                            : 'Autorizza lettura passi, battito, SpO2, HRV, sonno e BIA',
                        style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: ChronosColors.emerald, foregroundColor: Colors.black),
                  onPressed: () async {
                    final ok = await store.syncWatchUltra();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ok ? 'Watch Ultra connesso!' : 'Permessi Health Connect non concessi.')),
                    );
                  },
                  child: Text(store.healthConnectEnabled ? 'Sync' : 'Collega'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2.5 Aggiornamenti Automatici App (GitHub Releases)
          AnimatedBuilder(
            animation: store.updater,
            builder: (context, _) {
              final u = store.updater;
              final upd = u.availableUpdate;
              return ChronosGlass(
                borderColor: (upd != null ? ChronosColors.emerald : ChronosColors.sky)
                    .withValues(alpha: 0.42),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.system_update_rounded,
                          color: upd != null ? ChronosColors.emerald : ChronosColors.sky,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Aggiornamenti Chronos', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                              Text(
                                'Versione installata: ${u.currentLabel}',
                                style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                              ),
                            ],
                          ),
                        ),
                        if (upd != null)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ChronosColors.emerald,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: () => showUpdateDialog(context, u, upd),
                            icon: const Icon(Icons.download_rounded, size: 17),
                            label: Text('v${upd.version}'),
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: u.checking
                                ? null
                                : () async {
                                    final found = await u.checkForUpdates();
                                    if (!context.mounted) return;
                                    if (found != null) {
                                      showUpdateDialog(context, u, found);
                                    }
                                  },
                            icon: u.checking
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text('Controlla'),
                          ),
                      ],
                    ),
                    if (u.statusMessage.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        u.statusMessage,
                        style: TextStyle(
                          fontSize: 12,
                          color: upd != null ? ChronosColors.emerald : ChronosColors.textDim,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Controlla automaticamente all’avvio', style: TextStyle(fontSize: 13)),
                      value: store.autoCheckUpdates,
                      onChanged: (v) {
                        store.autoCheckUpdates = v;
                        store.persist();
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // 3. Gestione Calendari Esterni (Aggiungi, Rinomina, Cambia Colore, Toggle, Elimina)
          ChronosGlass(
            borderColor: ChronosColors.accent.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CALENDARI COLLEGATI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.champagne, letterSpacing: 1.1)),
                const SizedBox(height: 10),
                ...store.externalCalendars.map((cal) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cal.color.withValues(alpha: 0.38)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(color: cal.color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(cal.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text(
                                      cal.icsUrl.isNotEmpty ? '${cal.source} · .ics attivo' : cal.source,
                                      style: const TextStyle(fontSize: 11, color: ChronosColors.textDim),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Rinomina / Modifica URL',
                                onPressed: () => _renameCalendarDialog(cal),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                              Switch(
                                value: cal.enabled,
                                onChanged: (v) {
                                  cal.enabled = v;
                                  store.persist();
                                },
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              const Text('Colore: ', style: TextStyle(fontSize: 11.5, color: ChronosColors.textDim)),
                              ..._calColors.map((hex) => GestureDetector(
                                    onTap: () {
                                      cal.colorHex = hex;
                                      store.persist();
                                    },
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        color: Color(hex),
                                        shape: BoxShape.circle,
                                        border: cal.colorHex == hex
                                            ? Border.all(color: Colors.white, width: 2.2)
                                            : null,
                                      ),
                                    ),
                                  )),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Elimina calendario',
                                onPressed: () {
                                  store.externalCalendars.removeWhere((c) => c.id == cal.id);
                                  store.persist();
                                },
                                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.rose),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )),
                const Divider(height: 20, color: Colors.white12),
                const Text('AGGIUNGI NUOVO CALENDARIO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ChronosColors.textDim)),
                const SizedBox(height: 8),
                TextField(
                  controller: _newCalNameCtrl,
                  decoration: const InputDecoration(hintText: 'Nome calendario (es. Esami, Allenamenti...)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newCalUrlCtrl,
                  decoration: const InputDecoration(hintText: 'URL .ics opzionale (Google / Samsung / Uni)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ..._calColors.map((hex) => GestureDetector(
                          onTap: () => setState(() => _newCalColor = hex),
                          child: Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: Color(hex),
                              shape: BoxShape.circle,
                              border: _newCalColor == hex
                                  ? Border.all(color: Colors.white, width: 2.4)
                                  : null,
                            ),
                          ),
                        )),
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.champagne, foregroundColor: Colors.black),
                      onPressed: _addCalendar,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Aggiungi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else if (_tab == 1) ...[
          ChronosGlass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tema Unico (disattiva Mondi Dinamici)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Se disattivo, ogni modulo ha il proprio mondo vivo dedicato'),
                  value: store.unifiedTheme,
                  onChanged: (v) {
                    store.unifiedTheme = v;
                    store.persist();
                  },
                ),
                const Divider(color: Colors.white12),
                const Text('MODULI VISIBILI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.champagne, letterSpacing: 1.1)),
                for (final entry in const [
                  ('calendar', 'Agenda Stagionale'),
                  ('gym', 'Palestra (Solo Leveling)'),
                  ('study', 'Studio (Biblioteca Arcana)'),
                  ('atlas', 'Atlas (Pirati dei Caraibi)'),
                  ('work', 'Lavoro PT (J.A.R.V.I.S.)'),
                  ('health', 'Salute & Watch Ultra (Pandora)'),
                  ('finances', 'Finanze (Pianeta del Tesoro)'),
                ])
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.$2),
                    value: store.modules[entry.$1] != false,
                    onChanged: (v) {
                      store.modules[entry.$1] = v;
                      store.persist();
                    },
                  ),
                const Divider(color: Colors.white12),
                const Text('SENSORI WATCH ULTRA & WIDGET', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.emerald, letterSpacing: 1.1)),
                for (final entry in const [
                  ('watchHeartRate', 'Grafico Battito Cardiaco (Giorno/Sett/Mese)'),
                  ('watchBiaSpo2', 'Sensori Watch (Energy, SpO2, HRV, BIA, VO2)'),
                  ('watchSteps', 'Passi Giornalieri Watch'),
                  ('watchSleep', 'Sonno & Fasi REM'),
                  ('nutritionMacros', 'Nutrizione & Macro'),
                  ('livingParticles', 'Particelle & Sfondi Animati 60fps'),
                ])
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.$2),
                    value: store.subWidgets[entry.$1] != false,
                    onChanged: (v) {
                      store.subWidgets[entry.$1] = v;
                      store.persist();
                    },
                  ),
              ],
            ),
          ),
        ] else ...[
          ChronosGlass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Nome')),
                const SizedBox(height: 10),
                TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Titolo RPG')),
                const SizedBox(height: 10),
                TextField(controller: _uniCtrl, decoration: const InputDecoration(labelText: 'Università')),
                const SizedBox(height: 10),
                TextField(controller: _workCtrl, decoration: const InputDecoration(labelText: 'Lavoro')),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _stepsGoalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Obiettivo Passi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _waterGoalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Bicchieri Acqua'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _proteinGoalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Proteine (g)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.champagne, foregroundColor: Colors.black),
                    onPressed: () {
                      store.userName = _nameCtrl.text.trim().isEmpty ? 'Mattia' : _nameCtrl.text.trim();
                      store.playerTitle = _titleCtrl.text.trim();
                      store.university = _uniCtrl.text.trim();
                      store.workRole = _workCtrl.text.trim();
                      store.stepsGoal = int.tryParse(_stepsGoalCtrl.text) ?? store.stepsGoal;
                      store.waterGoal = int.tryParse(_waterGoalCtrl.text) ?? store.waterGoal;
                      store.proteinGoal = int.tryParse(_proteinGoalCtrl.text) ?? store.proteinGoal;
                      store.persist();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Dati profilo salvati!')),
                      );
                    },
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Salva Profilo'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: store.reopenOnboarding,
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                    label: const Text('Riapri configurazione guidata iniziale'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
