import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/anatomy_and_charts.dart';
import '../widgets/glass_card.dart';

class WorkScreen extends StatefulWidget {
  const WorkScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends State<WorkScreen>
    with SingleTickerProviderStateMixin {
  int _selectedClientIdx = 0;
  bool _showNewTask = false;
  bool _showNewClient = false;
  late final AnimationController _arcCtrl;

  final _clientCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _taskDateIso = ChronosStore.isoOf(DateTime.now());
  String? _taskTime;

  final _newClientNameCtrl = TextEditingController();
  final _newClientBlockCtrl = TextEditingController();
  final _newClientGoalCtrl = TextEditingController();
  final _newClientNotesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _arcCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 12))
      ..repeat();
  }

  @override
  void dispose() {
    _arcCtrl.dispose();
    _clientCtrl.dispose();
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _newClientNameCtrl.dispose();
    _newClientBlockCtrl.dispose();
    _newClientGoalCtrl.dispose();
    _newClientNotesCtrl.dispose();
    super.dispose();
  }

  void _addClient() {
    final name = _newClientNameCtrl.text.trim();
    if (name.isEmpty) return;
    final idx = widget.store.ptClients.length + 1;
    widget.store.ptClients.add(
      PtClient(
        id: 'pt_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        code: 'MK-${idx.toString().padLeft(2, '0')}',
        time: '--:--',
        block: _newClientBlockCtrl.text.trim().isEmpty
            ? 'Programma Personalizzato'
            : _newClientBlockCtrl.text.trim(),
        nextGoal: _newClientGoalCtrl.text.trim().isEmpty
            ? 'Obiettivo da definire'
            : _newClientGoalCtrl.text.trim(),
        targetKg: 60,
        readiness: 85,
        volumeDelta: '+0.0%',
        notes: _newClientNotesCtrl.text.trim(),
        trend: [50, 55, 58, 60, 62, 65],
      ),
    );
    _selectedClientIdx = widget.store.ptClients.length - 1;
    _newClientNameCtrl.clear();
    _newClientBlockCtrl.clear();
    _newClientGoalCtrl.clear();
    _newClientNotesCtrl.clear();
    setState(() => _showNewClient = false);
    widget.store.persist();
  }

  void _addTask() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final client = _clientCtrl.text.trim().isNotEmpty
        ? _clientCtrl.text.trim()
        : (widget.store.ptClients.isNotEmpty
            ? widget.store.ptClients[_selectedClientIdx].name
            : 'Cliente PT');
    final note = _noteCtrl.text.trim();

    final task = PtTask(
      id: 'ptk_${DateTime.now().millisecondsSinceEpoch}',
      client: client,
      title: title,
      note: note,
      dateIso: _taskDateIso,
      time: _taskTime,
      status: 'todo',
    );
    widget.store.ptTasks.insert(0, task);
    widget.store.addEvent(
      ChronosEvent(
        id: 'ev_${task.id}',
        title: 'PT · $title',
        subtitle: 'Cliente: $client',
        dateIso: _taskDateIso,
        time: _taskTime,
        notes: note.isNotEmpty ? note : 'Scheda cliente $client.',
        sourceModule: 'work',
        colorHex: 0xFF22D3EE,
        xp: 70,
        stat: 'DIS',
      ),
    );
    _titleCtrl.clear();
    _noteCtrl.clear();
    _clientCtrl.clear();
    setState(() {
      _taskTime = null;
      _showNewTask = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final clients = store.ptClients;
    final activeClient = clients.isEmpty
        ? null
        : clients[_selectedClientIdx.clamp(0, clients.length - 1)];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'J.A.R.V.I.S. · STARK PT HUD',
          title: 'Console Personal Trainer',
          subtitle: 'Telemetria clienti, schede in corso e note sempre visibili',
          accent: ChronosColors.cyan,
          trailing: Wrap(
            spacing: 6,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ChronosColors.cyan,
                  side: BorderSide(color: ChronosColors.cyan.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => setState(() {
                  _showNewClient = !_showNewClient;
                  if (_showNewClient) _showNewTask = false;
                }),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                label: const Text('Cliente'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ChronosColors.cyan,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => setState(() {
                  _showNewTask = !_showNewTask;
                  if (_showNewTask) _showNewClient = false;
                }),
                icon: Icon(_showNewTask ? Icons.close_rounded : Icons.add_rounded, size: 17),
                label: Text(_showNewTask ? 'Chiudi' : 'Scheda'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_showNewClient) ...[
          StarkHoloCard(
            accent: ChronosColors.cyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NUOVO CLIENTE PT',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.1),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newClientNameCtrl,
                  decoration: const InputDecoration(hintText: 'Nome cliente (es. Marco R.)'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newClientBlockCtrl,
                        decoration: const InputDecoration(hintText: 'Blocco / Mesociclo'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _newClientGoalCtrl,
                        decoration: const InputDecoration(hintText: 'Obiettivo (es. Squat 90kg)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newClientNotesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(hintText: 'Note posturali / anamnesi iniziale...'),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.cyan, foregroundColor: Colors.black),
                    onPressed: _addClient,
                    child: const Text('Aggiungi Cliente'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        if (_showNewTask) ...[
          StarkHoloCard(
            accent: ChronosColors.star,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NUOVA SCHEDA & NOTE CLIENTE (SYNC IN AGENDA)',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.1),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _clientCtrl,
                        decoration: InputDecoration(
                          hintText: activeClient != null ? 'Cliente (${activeClient.name})' : 'Nome cliente',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _titleCtrl,
                        decoration: const InputDecoration(hintText: 'Titolo scheda o compito...'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Note tecniche (es. carichi, RIR, compensi posturali, esercizi da cambiare)...',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(_taskDateIso) ?? DateTime.now(),
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2032),
                        );
                        if (d != null) setState(() => _taskDateIso = ChronosStore.isoOf(d));
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 15),
                      label: Text(_taskDateIso),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                        if (t != null) setState(() => _taskTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                      },
                      icon: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text(_taskTime ?? 'Ora (opz.)'),
                    ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: ChronosColors.cyan, foregroundColor: Colors.black),
                      onPressed: _addTask,
                      child: const Text('Salva Scheda'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Core Arc Reactor + Selettore Clienti
        StarkHoloCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 58,
                    height: 58,
                    child: AnimatedBuilder(
                      animation: _arcCtrl,
                      builder: (_, __) => CustomPaint(
                        painter: _ArcReactorPainter(_arcCtrl.value),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'STARK BIOMETRIC INTERFACE · ONLINE',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.2),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${clients.where((c) => c.done).length}/${clients.length} sessioni completate oggi · ${store.ptTasks.where((t) => t.status != 'done').length} schede aperte',
                          style: const TextStyle(fontSize: 13, color: ChronosColors.textDim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: clients.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final c = clients[i];
                    final sel = i == _selectedClientIdx;
                    return ChoiceChip(
                      selected: sel,
                      label: Text('${c.code} · ${c.name} (${c.time})'),
                      selectedColor: ChronosColors.cyan.withValues(alpha: 0.25),
                      side: BorderSide(color: sel ? ChronosColors.cyan : ChronosColors.stroke),
                      onSelected: (_) => setState(() => _selectedClientIdx = i),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        if (activeClient != null) ...[
          const SizedBox(height: 14),
          StarkHoloCard(
            accent: ChronosColors.cyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${activeClient.code} · ${activeClient.name}',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 0.2),
                          ),
                          Text(
                            activeClient.block,
                            style: const TextStyle(fontSize: 12.5, color: ChronosColors.cyan),
                          ),
                        ],
                      ),
                    ),
                    ChronosPill(
                      label: 'Readiness ${activeClient.readiness}%',
                      color: ChronosColors.emerald,
                      filled: true,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ChronosPill(label: 'Target: ${activeClient.nextGoal}', color: ChronosColors.star),
                    const SizedBox(width: 8),
                    ChronosPill(label: 'Volume ${activeClient.volumeDelta}', color: ChronosColors.cyan),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'PROGRESSIONE CARICO (6 SETTIMANE)',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: ChronosColors.textDim, letterSpacing: 1.0),
                ),
                const SizedBox(height: 6),
                MiniSparkline(values: activeClient.trend, color: ChronosColors.cyan, height: 56),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ChronosColors.cyan.withValues(alpha: 0.22)),
                  ),
                  child: Text(
                    activeClient.notes,
                    style: const TextStyle(fontSize: 12.5, color: ChronosColors.textDim, height: 1.4),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ChronosColors.star,
                          side: BorderSide(color: ChronosColors.star.withValues(alpha: 0.5)),
                        ),
                        onPressed: () {
                          activeClient.targetKg += 2.5;
                          activeClient.nextGoal = 'Target ${activeClient.targetKg.toStringAsFixed(1)} kg';
                          store.persist();
                        },
                        icon: const Icon(Icons.trending_up_rounded, size: 17),
                        label: const Text('+2.5 kg Target'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: activeClient.done ? ChronosColors.surfaceHi : ChronosColors.cyan,
                          foregroundColor: activeClient.done ? ChronosColors.text : Colors.black,
                        ),
                        onPressed: () {
                          activeClient.done = !activeClient.done;
                          if (activeClient.done) store.awardXp(60, 'DIS');
                          store.persist();
                        },
                        icon: Icon(activeClient.done ? Icons.check_circle_rounded : Icons.play_arrow_rounded, size: 18),
                        label: Text(activeClient.done ? 'Completata' : 'Segna Fatta'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        const Text(
          'SCHEDE DA FARE & NOTE SEMPRE VISIBILI',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.2),
        ),
        const SizedBox(height: 10),
        ...store.ptTasks.map((t) {
          final statusColor = t.status == 'done'
              ? ChronosColors.emerald
              : (t.status == 'doing' ? ChronosColors.star : ChronosColors.cyan);
          final statusLabel = t.status == 'done'
              ? 'Fatta'
              : (t.status == 'doing' ? 'In corso' : 'Da fare');
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: StarkHoloCard(
              accent: statusColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                decoration: t.status == 'done' ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            Text(
                              '${t.client} · ${t.dateIso}${t.time != null ? ' ${t.time}' : ''}',
                              style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                            ),
                          ],
                        ),
                      ),
                      ActionChip(
                        label: Text(statusLabel),
                        side: BorderSide(color: statusColor.withValues(alpha: 0.6)),
                        onPressed: () {
                          t.status = t.status == 'todo'
                              ? 'doing'
                              : (t.status == 'doing' ? 'done' : 'todo');
                          store.persist();
                        },
                      ),
                      IconButton(
                        onPressed: () {
                          store.ptTasks.removeWhere((x) => x.id == t.id);
                          store.persist();
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.textFaint),
                      ),
                    ],
                  ),
                  if (t.note.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.34),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        t.note,
                        style: const TextStyle(fontSize: 12.5, color: ChronosColors.textDim, height: 1.4),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _ArcReactorPainter extends CustomPainter {
  const _ArcReactorPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.shortestSide * 0.45;
    canvas.drawCircle(
      c,
      r * 1.15,
      Paint()
        ..shader = RadialGradient(
          colors: [ChronosColors.cyan.withValues(alpha: 0.40), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.15)),
    );
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * math.pi * 2);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r),
        a,
        0.55,
        false,
        Paint()
          ..color = ChronosColors.cyan
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2,
      );
    }
    canvas.restore();
    canvas.drawCircle(c, r * 0.46, Paint()..color = const Color(0xFFE0F7FA));
    canvas.drawCircle(
      c,
      r * 0.64,
      Paint()
        ..color = ChronosColors.cyan.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_ArcReactorPainter old) => old.t != t;
}
