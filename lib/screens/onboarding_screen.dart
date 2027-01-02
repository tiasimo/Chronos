import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

/// Configurazione iniziale pulita in 4 step (zero dati demo preimpostati).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _uniCtrl = TextEditingController(text: 'Scienze Motorie');
  final TextEditingController _roleCtrl = TextEditingController(text: 'Personal Trainer');
  final TextEditingController _waterCtrl = TextEditingController(text: '8');
  final TextEditingController _stepsCtrl = TextEditingController(text: '10000');
  final TextEditingController _budgetCtrl = TextEditingController(text: '25');
  final TextEditingController _tokenCtrl = TextEditingController();
  bool _connecting = false;
  String? _connectNote;

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    if (s.userName.isNotEmpty) _nameCtrl.text = s.userName;
    if (s.university.isNotEmpty) _uniCtrl.text = s.university;
    if (s.workRole.isNotEmpty) _roleCtrl.text = s.workRole;
    _waterCtrl.text = '${s.waterGoal}';
    _stepsCtrl.text = '${s.stepsGoal}';
    if (s.dailyAllowanceBase > 0) {
      _budgetCtrl.text = s.dailyAllowanceBase.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _uniCtrl.dispose();
    _roleCtrl.dispose();
    _waterCtrl.dispose();
    _stepsCtrl.dispose();
    _budgetCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  void _saveStep1() {
    final s = widget.store;
    s.userName = _nameCtrl.text.trim();
    s.university = _uniCtrl.text.trim();
    s.workRole = _roleCtrl.text.trim();
    s.waterGoal = int.tryParse(_waterCtrl.text) ?? 8;
    s.stepsGoal = int.tryParse(_stepsCtrl.text) ?? 10000;
    s.dailyAllowanceBase = double.tryParse(_budgetCtrl.text.replaceAll(',', '.')) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return Scaffold(
      body: BackdropImageLayer(
        asset: 'assets/backgrounds/profile_sanctuary.jpg',
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('CHRONOS', style: ChronosText.mono(13, color: ChronosColors.gold, letterSpacing: 2.2)),
                        const Spacer(),
                        ChronosPill(
                          label: 'Step ${_step + 1} di 4',
                          color: ChronosColors.primaryLight,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (_step + 1) / 4,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(99),
                      backgroundColor: ChronosColors.surfaceHigh,
                      valueColor: const AlwaysStoppedAnimation(ChronosColors.primary),
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: SingleChildScrollView(
                        child: _buildStepBody(s),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (_step > 0)
                          OutlinedButton(
                            onPressed: () => setState(() => _step -= 1),
                            child: const Text('Indietro'),
                          ),
                        const Spacer(),
                        if (_step < 3)
                          FilledButton.icon(
                            onPressed: () {
                              if (_step == 0) _saveStep1();
                              setState(() => _step += 1);
                            },
                            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                            label: const Text('Continua'),
                          )
                        else
                          FilledButton.icon(
                            onPressed: () async {
                              _saveStep1();
                              await s.completeOnboarding();
                            },
                            icon: const Icon(Icons.rocket_launch_rounded, size: 17),
                            label: const Text('Entra in Chronos'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(ChronosStore s) {
    switch (_step) {
      case 0:
        return BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Benvenuto in Chronos', style: ChronosText.serif(26)),
              const SizedBox(height: 6),
              Text(
                'Configuriamo il tuo profilo pulito da zero. Potrai cambiare tutto in qualsiasi momento dal Profilo.',
                style: ChronosText.sans(13, color: ChronosColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Come vuoi essere chiamato?')),
              const SizedBox(height: 10),
              TextField(controller: _roleCtrl, decoration: const InputDecoration(labelText: 'Lavoro')),
              const SizedBox(height: 10),
              TextField(controller: _uniCtrl, decoration: const InputDecoration(labelText: 'Studio / Università')),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _waterCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Acqua (bicch.)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _stepsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Passi/gg'),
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
            ],
          ),
        );
      case 1:
        const labels = {
          'calendar': 'Agenda & Calendario 4 Stagioni',
          'gym': 'Palestra (Solo Leveling · 11 muscoli + Cardio)',
          'study': 'Studio (Esami & Sessioni con note)',
          'work': 'Lavoro PT (Clienti, WhatsApp & Schede)',
          'health': 'Salute & Samsung Watch Ultra 2',
          'atlas': 'Atlas (Diario Film, Anime & Manga)',
          'finances': 'Finanze (Budget, Salvadanaio & Anticipi)',
        };
        return BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Scegli i tuoi Moduli', style: ChronosText.serif(24)),
              const SizedBox(height: 6),
              Text(
                'Attiva solo ciò che vuoi usare ogni giorno.',
                style: ChronosText.sans(13, color: ChronosColors.textSecondary),
              ),
              const SizedBox(height: 10),
              for (final entry in labels.entries)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.modules[entry.key] != false,
                  onChanged: (v) => setState(() => s.modules[entry.key] = v),
                  title: Text(entry.value, style: ChronosText.sans(13.5)),
                ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.milanCalendarEnabled,
                onChanged: (v) => setState(() => s.milanCalendarEnabled = v),
                title: Text('Calendario e risultati AC Milan in Agenda', style: ChronosText.sans(13.5, weight: FontWeight.w600)),
                subtitle: Text('Partite Serie A & Champions automatiche', style: ChronosText.sans(12, color: ChronosColors.textMuted)),
              ),
            ],
          ),
        );
      case 2:
        return BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Connessioni & Permessi', style: ChronosText.serif(24)),
              const SizedBox(height: 6),
              Text(
                'Collega GitHub Gist per sincronizzare S26 Ultra, Tab S10 Ultra e tiasimo/Atlas. Se hai già usato Chronos, il token importa subito i tuoi dati.',
                style: ChronosText.sans(13, color: ChronosColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _tokenCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'GitHub Token (scope: gist) · opzionale',
                  hintText: 'ghp_...',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _connecting
                        ? null
                        : () async {
                            setState(() {
                              _connecting = true;
                              _connectNote = null;
                            });
                            final err = await s.connectGitHubToken(_tokenCtrl.text);
                            if (!mounted) return;
                            setState(() {
                              _connecting = false;
                              _connectNote = err ?? 'Collegato a GitHub & Atlas (${s.gistSync.githubLogin})!';
                              if (s.userName.isNotEmpty) _nameCtrl.text = s.userName;
                            });
                          },
                    icon: const Icon(Icons.cloud_sync_rounded, size: 17),
                    label: Text(_connecting ? 'Collegamento...' : 'Collega Gist & Atlas'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => s.nativeBridge.requestNotificationPermission(),
                    icon: const Icon(Icons.notifications_active_outlined, size: 17),
                    label: const Text('Notifiche Android'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => s.syncWatchUltra(),
                    icon: const Icon(Icons.watch_rounded, size: 17),
                    label: const Text('Watch Ultra 2'),
                  ),
                ],
              ),
              if (_connectNote != null) ...[
                const SizedBox(height: 10),
                Text(_connectNote!, style: ChronosText.sans(12.5, color: ChronosColors.teal)),
              ],
            ],
          ),
        );
      default:
        return BentoCard(
          accent: ChronosColors.gold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tutto pronto', style: ChronosText.serif(26)),
              const SizedBox(height: 8),
              Text(
                'Chronos v2.0 è configurato per te. Puoi aggiungere subito il Widget Android del Calendario Mensile dalla schermata Home del telefono o del tablet.',
                style: ChronosText.sans(13.5, color: ChronosColors.textSecondary, height: 1.45),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChronosPill(label: _nameCtrl.text.trim().isEmpty ? 'Profilo pronto' : _nameCtrl.text.trim(), color: ChronosColors.primaryLight),
                  ChronosPill(label: s.milanCalendarEnabled ? 'AC Milan attivo' : 'AC Milan off', color: ChronosColors.milanRed),
                  ChronosPill(label: s.gistSync.isConnected ? 'Cloud & Atlas attivi' : 'Modalità locale', color: ChronosColors.teal),
                ],
              ),
            ],
          ),
        );
    }
  }
}
