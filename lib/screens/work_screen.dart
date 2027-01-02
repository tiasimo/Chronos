import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class WorkScreen extends StatefulWidget {
  const WorkScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends State<WorkScreen> {
  String _statusFilter = 'all'; // all | todo | doing | done

  PtClient? _findClient(ChronosStore s, String clientId) {
    for (final c in s.activePtClients) {
      if (c.id == clientId) return c;
    }
    return null;
  }

  String _statusLabel(String st) {
    switch (st) {
      case 'doing':
        return 'In lavorazione';
      case 'done':
        return 'Consegnata';
      default:
        return 'Da iniziare';
    }
  }

  Color _statusColor(String st) {
    switch (st) {
      case 'doing':
        return ChronosColors.gold;
      case 'done':
        return ChronosColors.teal;
      default:
        return ChronosColors.rose;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final clients = s.activePtClients;
    final allBriefs = s.activePtBriefs;
    final pendingCount = allBriefs.where((b) => b.status != 'done').length;
    final filtered = _statusFilter == 'all'
        ? allBriefs
        : allBriefs.where((b) => b.status == _statusFilter).toList();
    final progress = allBriefs.isEmpty
        ? 0.0
        : allBriefs.where((b) => b.status == 'done').length / allBriefs.length;
    final isTablet = MediaQuery.sizeOf(context).width >= 840;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'work',
          title: 'Lavoro PT',
          subtitle: '${clients.length} clienti · $pendingCount schede da preparare',
          unifiedTheme: s.unifiedTheme,
          progress: progress,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: pendingCount == 0 ? 'Console libera' : '$pendingCount in coda',
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: '+ Nuova Scheda',
                  icon: Icons.assignment_add,
                  color: ChronosColors.teal,
                  filled: true,
                  onTap: () => _showAddBriefDialog(context, s),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: '+ Nuovo Cliente',
                  icon: Icons.person_add_alt_1_rounded,
                  color: ChronosColors.primaryLight,
                  onTap: () => _showAddClientDialog(context, s),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // 1. RUBRICA CLIENTI PT (contatti rapidi WhatsApp + Telefono)
              SectionHeader(
                title: 'Clienti & Contatti',
                subtitle: 'WhatsApp e chiamata immediati · conservati indipendentemente dalle schede',
                trailing: TextButton.icon(
                  onPressed: () => _showAddClientDialog(context, s),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Cliente'),
                ),
              ),
              const SizedBox(height: 10),
              if (clients.isEmpty)
                EmptyStateCard(
                  icon: Icons.people_outline_rounded,
                  title: 'Nessun cliente salvato',
                  subtitle: 'Salva nome, numero di telefono/WhatsApp e note così li hai sempre a portata di mano.',
                  accent: ChronosColors.teal,
                  actionLabel: 'Aggiungi cliente',
                  onAction: () => _showAddClientDialog(context, s),
                )
              else
                SizedBox(
                  height: 146,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: clients.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, idx) => _clientCard(context, s, clients[idx]),
                  ),
                ),

              const SizedBox(height: 20),

              // 2. SCHEDE DA PREPARARE (collegate 2-way all'Agenda come Task)
              SectionHeader(
                title: 'Schede da Preparare',
                subtitle: 'Ogni scadenza finisce automaticamente in Agenda e "In arretrato" se supera la data',
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in const [
                      ('all', 'Tutte'),
                      ('todo', 'Da iniziare'),
                      ('doing', 'In lavorazione'),
                      ('done', 'Consegnate'),
                    ]) ...[
                      ChronosPill(
                        label: f.$2,
                        color: ChronosColors.teal,
                        filled: _statusFilter == f.$1,
                        onTap: () => setState(() => _statusFilter = f.$1),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                EmptyStateCard(
                  icon: Icons.assignment_outlined,
                  title: 'Nessuna scheda in questa vista',
                  subtitle: 'Aggiungi gli appunti di una scheda (giorni, split, durata e note) per ricordarti quando prepararla.',
                  accent: ChronosColors.teal,
                  actionLabel: 'Nuova scheda',
                  onAction: () => _showAddBriefDialog(context, s),
                )
              else
                for (final b in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _briefCard(context, s, b),
                  ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _clientCard(BuildContext context, ChronosStore s, PtClient c) {
    return SizedBox(
      width: 245,
      child: BentoCard(
        padding: const EdgeInsets.all(14),
        accent: ChronosColors.teal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: ChronosColors.teal.withValues(alpha: 0.2),
                  child: Text(
                    c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                    style: ChronosText.sans(13, weight: FontWeight.w700, color: ChronosColors.teal),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ChronosText.sans(14.5, weight: FontWeight.w700),
                  ),
                ),
                InkWell(
                  onTap: () => s.deletePtClient(c.id),
                  child: const Icon(Icons.close_rounded, size: 16, color: ChronosColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              c.phone.isNotEmpty
                  ? c.phone
                  : (c.instagram.isNotEmpty ? c.instagram : 'Nessun contatto'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ChronosText.mono(11.5, color: ChronosColors.textSecondary),
            ),
            if (c.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  c.notes,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChronosText.sans(11.5, color: ChronosColors.textMuted),
                ),
              ),
            const Spacer(),
            Row(
              children: [
                if (c.phone.isNotEmpty) ...[
                  Expanded(
                    child: ChronosPill(
                      label: 'WhatsApp',
                      icon: Icons.chat_rounded,
                      color: ChronosColors.teal,
                      onTap: () => s.nativeBridge.openWhatsApp(c.phone),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ChronosPill(
                      label: 'Chiama',
                      icon: Icons.call_rounded,
                      color: ChronosColors.primaryLight,
                      onTap: () => s.nativeBridge.dialPhone(c.phone),
                    ),
                  ),
                ] else
                  ChronosPill(
                    label: '+ Scheda',
                    icon: Icons.add_rounded,
                    color: ChronosColors.teal,
                    onTap: () => _showAddBriefDialog(context, s, preselectedClientId: c.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _briefCard(BuildContext context, ChronosStore s, PtBrief b) {
    final client = _findClient(s, b.clientId);
    final stColor = _statusColor(b.status);
    return BentoCard(
      accent: stColor,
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
                      client != null ? '${client.name} · ${b.title}' : b.title,
                      style: ChronosText.serif(17),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Consegna: ${b.dueDateIso}${b.dueTime != null ? ' · ${b.dueTime}' : ''}',
                      style: ChronosText.mono(12, color: stColor),
                    ),
                  ],
                ),
              ),
              ChronosPill(
                label: _statusLabel(b.status),
                color: stColor,
                filled: b.status == 'done',
                onTap: () => s.cyclePtBriefStatus(b.id),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.textMuted),
                onPressed: () => s.deletePtBrief(b.id),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              ChronosPill(label: '${b.daysPerWeek} gg/sett', icon: Icons.calendar_view_week_rounded, color: ChronosColors.primaryLight),
              if (b.split.isNotEmpty)
                ChronosPill(label: b.split, icon: Icons.view_column_rounded, color: ChronosColors.gold),
              ChronosPill(label: '${b.durationMins} min', icon: Icons.timer_outlined, color: ChronosColors.teal),
              if (client != null && client.phone.isNotEmpty)
                ChronosPill(
                  label: 'WhatsApp',
                  icon: Icons.chat_rounded,
                  color: ChronosColors.teal,
                  onTap: () => s.nativeBridge.openWhatsApp(client.phone),
                ),
            ],
          ),
          if (b.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: ChronosColors.surfaceHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                b.notes,
                style: ChronosText.sans(12.5, color: ChronosColors.textSecondary, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showAddClientDialog(BuildContext context, ChronosStore s) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final igCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Nuovo Cliente PT', style: ChronosText.serif(19)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nome e cognome')),
              const SizedBox(height: 10),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefono / WhatsApp')),
              const SizedBox(height: 10),
              TextField(controller: igCtrl, decoration: const InputDecoration(labelText: 'Instagram o Email (opzionale)')),
              const SizedBox(height: 10),
              TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Note cliente (obiettivi, infortuni...)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              s.addPtClient(
                name: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
                instagram: igCtrl.text.trim(),
                notes: notesCtrl.text.trim(),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Salva Cliente'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddBriefDialog(
    BuildContext context,
    ChronosStore s, {
    String? preselectedClientId,
  }) async {
    final clients = s.activePtClients;
    String? clientId = preselectedClientId ?? (clients.isNotEmpty ? clients.first.id : null);
    final newClientNameCtrl = TextEditingController();
    final newClientPhoneCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final splitCtrl = TextEditingController();
    final durationCtrl = TextEditingController(text: '60');
    final notesCtrl = TextEditingController();
    int daysPerWeek = 3;
    String dueIso = s.todayIso;
    String? dueTime;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Nuova Scheda da Preparare', style: ChronosText.serif(19)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (clients.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: clientId,
                    decoration: const InputDecoration(labelText: 'Cliente'),
                    items: clients
                        .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                        .toList(),
                    onChanged: (v) => setS(() => clientId = v),
                  )
                else ...[
                  TextField(
                    controller: newClientNameCtrl,
                    decoration: const InputDecoration(labelText: 'Nome cliente'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: newClientPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Telefono / WhatsApp (opz.)'),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Titolo scheda (es. Ipertrofia blocco 2)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: daysPerWeek,
                        decoration: const InputDecoration(labelText: 'Giorni/sett'),
                        items: [1, 2, 3, 4, 5, 6, 7]
                            .map((d) => DropdownMenuItem(value: d, child: Text('$d gg')))
                            .toList(),
                        onChanged: (v) => setS(() => daysPerWeek = v ?? 3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: durationCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Durata (min)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: splitCtrl,
                  decoration: const InputDecoration(labelText: 'Divisione (es. Upper/Lower, PPL)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now().add(const Duration(days: 2)),
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2035),
                          );
                          if (p != null) setS(() => dueIso = ChronosStore.isoOf(p));
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(dueIso, style: ChronosText.mono(12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final t = await showTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 18, minute: 0));
                          if (t != null) {
                            setS(() => dueTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                          }
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 15),
                        label: Text(dueTime ?? 'Ora opz.', style: ChronosText.mono(12)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Note dettagliate per la scheda'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) return;
                String? targetClientId = clientId;
                if (targetClientId == null) {
                  final cname = newClientNameCtrl.text.trim();
                  if (cname.isEmpty) return;
                  final created = s.addPtClient(
                    name: cname,
                    phone: newClientPhoneCtrl.text.trim(),
                  );
                  targetClientId = created.id;
                }
                s.addPtBrief(
                  clientId: targetClientId,
                  title: title,
                  dueDateIso: dueIso,
                  dueTime: dueTime,
                  daysPerWeek: daysPerWeek,
                  split: splitCtrl.text.trim(),
                  durationMins: int.tryParse(durationCtrl.text) ?? 60,
                  notes: notesCtrl.text.trim(),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Salva & Agenda'),
            ),
          ],
        ),
      ),
    );
  }
}
