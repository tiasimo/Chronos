import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/glass_card.dart';
import '../widgets/living_backdrop.dart';

const _onboardingCalColors = <int>[
  0xFF8C7CFF,
  0xFF38BDF8,
  0xFFFFC23A,
  0xFF34D399,
  0xFFFB7185,
  0xFFE2C08D,
];

/// Wizard di Primo Avvio di Chronos:
/// guida l'utente passo passo a impostare Profilo, Moduli/Stile,
/// Connessioni (GitHub Gist / Atlas, Galaxy Watch Ultra Health Connect, Calendari)
/// senza alcun dato finto precaricato.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0; // 0=Profilo, 1=Moduli & Stile, 2=Connessioni & Sync, 3=Pronto!

  late final TextEditingController _nameCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _uniCtrl;
  late final TextEditingController _workCtrl;
  late final TextEditingController _stepsCtrl;
  late final TextEditingController _waterCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _budgetCtrl;

  final _tokenCtrl = TextEditingController();
  String? _tokenStatus;
  bool _tokenError = false;
  bool _connectingToken = false;
  bool _connectingWatch = false;
  String? _watchStatus;

  final _calNameCtrl = TextEditingController();
  final _calUrlCtrl = TextEditingController();
  int _calColor = _onboardingCalColors.first;

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    _nameCtrl = TextEditingController(text: s.userName);
    _titleCtrl = TextEditingController(text: s.playerTitle);
    _uniCtrl = TextEditingController(text: s.university);
    _workCtrl = TextEditingController(text: s.workRole);
    _stepsCtrl = TextEditingController(text: '${s.stepsGoal}');
    _waterCtrl = TextEditingController(text: '${s.waterGoal}');
    _proteinCtrl = TextEditingController(text: '${s.proteinGoal}');
    _budgetCtrl = TextEditingController(
      text: s.dailyAllowanceBase > 0 ? s.dailyAllowanceBase.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _titleCtrl.dispose();
    _uniCtrl.dispose();
    _workCtrl.dispose();
    _stepsCtrl.dispose();
    _waterCtrl.dispose();
    _proteinCtrl.dispose();
    _budgetCtrl.dispose();
    _tokenCtrl.dispose();
    _calNameCtrl.dispose();
    _calUrlCtrl.dispose();
    super.dispose();
  }

  void _applyProfileStep() {
    final s = widget.store;
    s.userName = _nameCtrl.text.trim();
    s.playerTitle = _titleCtrl.text.trim();
    s.university = _uniCtrl.text.trim();
    s.workRole = _workCtrl.text.trim();
    s.stepsGoal = int.tryParse(_stepsCtrl.text) ?? 10000;
    s.waterGoal = int.tryParse(_waterCtrl.text) ?? 8;
    s.proteinGoal = int.tryParse(_proteinCtrl.text) ?? 160;
    s.dailyAllowanceBase = double.tryParse(_budgetCtrl.text.replaceAll(',', '.')) ?? 0;
  }

  Future<void> _connectToken() async {
    setState(() {
      _connectingToken = true;
      _tokenStatus = null;
      _tokenError = false;
    });
    final err = await widget.store.connectGitHubToken(_tokenCtrl.text);
    if (!mounted) return;
    setState(() {
      _connectingToken = false;
      if (err != null) {
        _tokenError = true;
        _tokenStatus = err;
      } else {
        _tokenError = false;
        _tokenStatus = widget.store.lastSyncMessage;
        // Se dal Gist è stato recuperato un profilo già salvato sull'altro dispositivo, aggiorna i campi
        if (widget.store.userName.isNotEmpty && _nameCtrl.text.isEmpty) {
          _nameCtrl.text = widget.store.userName;
        }
        _tokenCtrl.clear();
      }
    });
  }

  Future<void> _connectWatch() async {
    setState(() {
      _connectingWatch = true;
      _watchStatus = null;
    });
    final ok = await widget.store.syncWatchUltra();
    if (!mounted) return;
    setState(() {
      _connectingWatch = false;
      _watchStatus = ok
          ? 'Galaxy Watch Ultra collegato via Health Connect!'
          : 'Permessi Health Connect non concessi (puoi collegarlo anche dopo dal Profilo).';
    });
  }

  void _addCalendar() {
    final name = _calNameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.store.externalCalendars.add(
      ExternalCalendar(
        id: 'cal_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        source: _calUrlCtrl.text.trim().isNotEmpty ? 'URL .ics' : 'Locale',
        colorHex: _calColor,
        icsUrl: _calUrlCtrl.text.trim(),
        enabled: true,
      ),
    );
    _calNameCtrl.clear();
    _calUrlCtrl.clear();
    setState(() {});
  }

  Future<void> _finish() async {
    _applyProfileStep();
    if (widget.store.userName.isEmpty) {
      widget.store.userName = 'Utente';
    }
    await widget.store.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final stepTitles = const [
      '1 · Il tuo Profilo',
      '2 · Moduli & Stile',
      '3 · Sync, Atlas & Watch',
      '4 · Tutto Pronto',
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: LivingBackdrop(section: 'profile', store: store),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [ChronosColors.accent, ChronosColors.sky],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'BENVENUTO IN CHRONOS',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.5,
                                        color: ChronosColors.champagne,
                                      ),
                                    ),
                                    Text(
                                      stepTitles[_step],
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${_step + 1}/4',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: ChronosColors.champagne,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              minHeight: 5,
                              value: (_step + 1) / 4,
                              backgroundColor: Colors.white12,
                              valueColor: const AlwaysStoppedAnimation(ChronosColors.champagne),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                        children: [
                          if (_step == 0) _buildProfileStep(),
                          if (_step == 1) _buildModulesStep(store),
                          if (_step == 2) _buildConnectionsStep(store),
                          if (_step == 3) _buildReadyStep(store),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                      child: Row(
                        children: [
                          if (_step > 0)
                            OutlinedButton.icon(
                              onPressed: () => setState(() => _step--),
                              icon: const Icon(Icons.arrow_back_rounded, size: 18),
                              label: const Text('Indietro'),
                            ),
                          const Spacer(),
                          if (_step < 3)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: ChronosColors.champagne,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: () {
                                if (_step == 0) _applyProfileStep();
                                setState(() => _step++);
                              },
                              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                              label: const Text('Continua'),
                            )
                          else
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: ChronosColors.emerald,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onPressed: _finish,
                              icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                              label: const Text('Entra in Chronos'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileStep() {
    return ChronosGlass(
      borderColor: ChronosColors.champagne.withValues(alpha: 0.38),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Configura i tuoi dati personali e i tuoi obiettivi giornalieri. Nessun dato finto verrà caricato.',
            style: TextStyle(color: ChronosColors.textDim, fontSize: 13),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Come vuoi essere chiamato?',
              hintText: 'Es. Mattia',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Titolo RPG (opzionale)',
              hintText: 'Es. Monarca del Ferro',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _uniCtrl,
            decoration: const InputDecoration(
              labelText: 'Studio / Università (opzionale)',
              hintText: 'Es. Scienze Motorie',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _workCtrl,
            decoration: const InputDecoration(
              labelText: 'Lavoro / Ruolo (opzionale)',
              hintText: 'Es. Personal Trainer',
            ),
          ),
          const Divider(height: 28, color: Colors.white12),
          const Text(
            'OBIETTIVI GIORNALIERI',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.champagne, letterSpacing: 1.1),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _stepsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Passi / giorno'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _waterCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Bicchieri acqua'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _proteinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Proteine (g)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _budgetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Budget giornaliero (€)',
                    hintText: 'Es. 50',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModulesStep(ChronosStore store) {
    return ChronosGlass(
      borderColor: ChronosColors.accent.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mondi Dinamici per ogni sezione', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Sfondi vivi (Stagioni, Solo Leveling, Biblioteca Arcana, Pirati, J.A.R.V.I.S., Pandora, Pianeta del Tesoro)'),
            value: !store.unifiedTheme,
            onChanged: (v) => setState(() => store.unifiedTheme = !v),
          ),
          const Divider(color: Colors.white12),
          const Text(
            'SCEGLI I MODULI DA MOSTRARE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.champagne, letterSpacing: 1.1),
          ),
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
              onChanged: (v) => setState(() => store.modules[entry.$1] = v),
            ),
          const Divider(color: Colors.white12),
          const Text(
            'SENSORI GALAXY WATCH ULTRA',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.emerald, letterSpacing: 1.1),
          ),
          for (final entry in const [
            ('watchHeartRate', 'Grafico Battito Cardiaco (Giorno/Sett/Mese)'),
            ('watchBiaSpo2', 'Energy Score, SpO2, HRV, BIA, VO2 Max'),
            ('watchSteps', 'Passi Giornalieri'),
            ('watchSleep', 'Sonno & Fasi'),
            ('nutritionMacros', 'Nutrizione & Macro'),
          ])
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.$2),
              value: store.subWidgets[entry.$1] != false,
              onChanged: (v) => setState(() => store.subWidgets[entry.$1] = v),
            ),
        ],
      ),
    );
  }

  Widget _buildConnectionsStep(ChronosStore store) {
    return Column(
      children: [
        // 1. GitHub Gist + Atlas
        ChronosGlass(
          borderColor: ChronosColors.star.withValues(alpha: 0.42),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.cloud_sync_rounded, color: ChronosColors.star, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Sync Dispositivi & tiasimo/Atlas', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  ),
                  ChronosPill(
                    label: store.gistSync.isConnected ? 'Connesso ✓' : 'Opzionale',
                    color: store.gistSync.isConnected ? ChronosColors.emerald : ChronosColors.textDim,
                    filled: store.gistSync.isConnected,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ChronosColors.star.withValues(alpha: 0.25)),
                ),
                child: const Text(
                  'Quale codice inserire?\n'
                  'Usa il tuo GitHub Personal Access Token (classic, inizia con ghp_...) con il permesso "gist" — lo stesso identico token che usi su Atlas per il Gist privato lorewatch-sync.json.\n'
                  'Se non lo hai salvato: github.com/settings/tokens → Generate new token (classic) → spunta "gist".',
                  style: TextStyle(fontSize: 12, color: ChronosColors.textDim, height: 1.4),
                ),
              ),
              const SizedBox(height: 10),
              if (!store.gistSync.isConnected) ...[
                TextField(
                  controller: _tokenCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'GitHub Token (ghp_...)',
                    hintText: 'Incolla qui il token GitHub con scope gist',
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.star, foregroundColor: Colors.black),
                    onPressed: _connectingToken ? null : _connectToken,
                    icon: _connectingToken
                        ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : const Icon(Icons.link_rounded),
                    label: const Text('Collega Atlas & Sync Cloud'),
                  ),
                ),
              ],
              if (_tokenStatus != null) ...[
                const SizedBox(height: 8),
                Text(
                  _tokenStatus!,
                  style: TextStyle(
                    fontSize: 12,
                    color: _tokenError ? ChronosColors.rose : ChronosColors.emerald,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Samsung Galaxy Watch Ultra (Health Connect)
        ChronosGlass(
          borderColor: ChronosColors.emerald.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.watch_rounded, color: ChronosColors.emerald, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Samsung Galaxy Watch Ultra', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.emerald, foregroundColor: Colors.black),
                    onPressed: _connectingWatch ? null : _connectWatch,
                    child: Text(store.healthConnectEnabled ? 'Collegato ✓' : 'Autorizza'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _watchStatus ?? 'Collega Android Health Connect (con Samsung Health abilitato) per importare passi, battito, SpO2, HRV, sonno e BIA.',
                style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Calendari Esterni
        ChronosGlass(
          borderColor: ChronosColors.sky.withValues(alpha: 0.35),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('CALENDARI ESTERNI (OPZIONALE)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.sky, letterSpacing: 1.1)),
              const SizedBox(height: 8),
              if (store.externalCalendars.isNotEmpty)
                ...store.externalCalendars.map((c) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(radius: 7, backgroundColor: c.color),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: c.icsUrl.isNotEmpty ? Text(c.icsUrl, maxLines: 1, overflow: TextOverflow.ellipsis) : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.rose),
                        onPressed: () => setState(() => store.externalCalendars.removeWhere((x) => x.id == c.id)),
                      ),
                    )),
              TextField(
                controller: _calNameCtrl,
                decoration: const InputDecoration(hintText: 'Nome calendario (es. Google Personale, Università)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _calUrlCtrl,
                decoration: const InputDecoration(hintText: 'URL .ics opzionale'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ..._onboardingCalColors.map((hex) => GestureDetector(
                        onTap: () => setState(() => _calColor = hex),
                        child: Container(
                          width: 22,
                          height: 22,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: Color(hex),
                            shape: BoxShape.circle,
                            border: _calColor == hex ? Border.all(color: Colors.white, width: 2.2) : null,
                          ),
                        ),
                      )),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _addCalendar,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Aggiungi'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReadyStep(ChronosStore store) {
    final activeModules = store.modules.entries.where((e) => e.value).length;
    return ChronosGlass(
      borderColor: ChronosColors.emerald.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.verified_rounded, color: ChronosColors.emerald, size: 38),
          const SizedBox(height: 10),
          Text(
            'Tutto pronto, ${_nameCtrl.text.trim().isEmpty ? 'campione' : _nameCtrl.text.trim()}!',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'Chronos partirà completamente pulito con le tue impostazioni. Potrai cambiare ogni opzione in qualsiasi momento dall’icona del Profilo in alto a destra.',
            style: TextStyle(color: ChronosColors.textDim, fontSize: 13.5, height: 1.45),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChronosPill(label: '$activeModules moduli attivi', color: ChronosColors.accent),
              ChronosPill(
                label: store.gistSync.isConnected ? 'Atlas & Cloud connessi' : 'Sync locale',
                color: store.gistSync.isConnected ? ChronosColors.emerald : ChronosColors.textDim,
              ),
              ChronosPill(
                label: store.healthConnectEnabled ? 'Watch Ultra attivo' : 'Watch da collegare',
                color: store.healthConnectEnabled ? ChronosColors.emerald : ChronosColors.textDim,
              ),
              ChronosPill(
                label: '${store.externalCalendars.length} calendari',
                color: ChronosColors.sky,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
