import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/diorama_sliver.dart';
import '../widgets/glass_card.dart';

class FinancesScreen extends StatelessWidget {
  const FinancesScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  Widget build(BuildContext context) {
    final s = store;
    final txs = s.activeTransactions;
    final advs = s.activeAdvances;
    final jarPct = (s.savingsJar / (s.savingsGoal <= 0 ? 1000 : s.savingsGoal)).clamp(0.0, 1.0);
    final isTablet = MediaQuery.sizeOf(context).width >= 840;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        DioramaSliverAppBar(
          section: 'finances',
          title: 'Finanze',
          subtitle: 'Il Pianeta del Tesoro · Modulo separato dall’Agenda',
          unifiedTheme: s.unifiedTheme,
          progress: jarPct,
          particlesEnabled: s.subWidgets['livingParticles'] != false,
          hotspotLabel: 'Tocca il cielo: +€50',
          onHotspotTap: () => s.addToSavingsJar(50),
          bottomChips: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChronosPill(
                  label: '+ Entrata / Spesa',
                  icon: Icons.add_rounded,
                  color: ChronosColors.gold,
                  filled: true,
                  onTap: () => _showAddTxDialog(context, s),
                ),
                const SizedBox(width: 8),
                ChronosPill(
                  label: '+ Anticipo per Altri',
                  icon: Icons.group_add_rounded,
                  color: ChronosColors.teal,
                  onTap: () => _showAddAdvanceDialog(context, s),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isTablet ? 24 : 16, 8, isTablet ? 24 : 16, 108),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // KPI Libero Oggi + Salvadanaio
              Row(
                children: [
                  Expanded(
                    child: BentoCard(
                      accent: ChronosColors.gold,
                      onTap: () => _showBudgetDialog(context, s),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('Libero Oggi', style: ChronosText.sans(12, color: ChronosColors.textMuted)),
                              const Spacer(),
                              const Icon(Icons.edit_outlined, size: 14, color: ChronosColors.gold),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('€ ${s.freeToSpendToday.toStringAsFixed(2)}',
                              style: ChronosText.mono(22, color: ChronosColors.gold)),
                          Text(
                            'Budget € ${s.dailyAllowanceBase.toStringAsFixed(0)} · Spesi € ${s.spentToday.toStringAsFixed(2)}',
                            style: ChronosText.sans(11.5, color: ChronosColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: BentoCard(
                      accent: ChronosColors.teal,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Da recuperare', style: ChronosText.sans(12, color: ChronosColors.textMuted)),
                          const SizedBox(height: 6),
                          Text('€ ${s.pendingAdvancesTotal.toStringAsFixed(2)}',
                              style: ChronosText.mono(22, color: ChronosColors.teal)),
                          Text('${advs.length} anticipi registrati',
                              style: ChronosText.sans(11.5, color: ChronosColors.textMuted)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Salvadanaio
              BentoCard(
                accent: ChronosColors.gold,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Salvadanaio del Tesoro', style: ChronosText.serif(16)),
                        const Spacer(),
                        Text(
                          '€ ${s.savingsJar.toStringAsFixed(0)} / € ${s.savingsGoal.toStringAsFixed(0)}',
                          style: ChronosText.mono(13, color: ChronosColors.gold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: jarPct,
                        minHeight: 8,
                        backgroundColor: ChronosColors.surfaceHighest,
                        valueColor: const AlwaysStoppedAnimation(ChronosColors.gold),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        ChronosPill(label: '+€10', color: ChronosColors.gold, onTap: () => s.addToSavingsJar(10)),
                        const SizedBox(width: 8),
                        ChronosPill(label: '+€50', color: ChronosColors.gold, filled: true, onTap: () => s.addToSavingsJar(50)),
                        const SizedBox(width: 8),
                        ChronosPill(label: '-€10', color: ChronosColors.textMuted, onTap: () => s.addToSavingsJar(-10)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Anticipi per Altri (multi-partecipante con divisione equa e Ricevuto ✓)
              _buildAdvancesSection(context, s, advs),
              const SizedBox(height: 16),

              // Movimenti (+/-)
              _buildTransactionsSection(context, s, txs),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildAdvancesSection(
    BuildContext context,
    ChronosStore s,
    List<SharedAdvance> advs,
  ) {
    return BentoCard(
      accent: ChronosColors.teal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Anticipi per Altri',
            subtitle: 'Dividi in parti uguali tra più amici e spunta chi ti ha già ridato la quota',
            trailing: IconButton.outlined(
              onPressed: () => _showAddAdvanceDialog(context, s),
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          if (advs.isEmpty)
            EmptyStateCard(
              icon: Icons.payments_outlined,
              title: 'Nessun anticipo aperto',
              subtitle: 'Quando anticipi una cena, un regalo o un biglietto per più persone, registralo qui.',
              accent: ChronosColors.teal,
              actionLabel: 'Registra anticipo',
              onAction: () => _showAddAdvanceDialog(context, s),
            )
          else
            for (final adv in advs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: ChronosColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ChronosColors.teal.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(adv.reason, style: ChronosText.sans(14.5, weight: FontWeight.w700)),
                          ),
                          Text(
                            'Tot € ${adv.total.toStringAsFixed(2)}',
                            style: ChronosText.mono(12.5, color: ChronosColors.gold),
                          ),
                          IconButton(
                            onPressed: () => s.deleteSharedAdvance(adv.id),
                            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: ChronosColors.textMuted),
                          ),
                        ],
                      ),
                      Text(
                        '${adv.dateIso} · Rimangono € ${adv.remaining.toStringAsFixed(2)}',
                        style: ChronosText.mono(11, color: ChronosColors.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: List.generate(adv.participants.length, (i) {
                          final p = adv.participants[i];
                          return ChronosPill(
                            label: '${p.name} · €${p.share.toStringAsFixed(2)}',
                            icon: p.paid ? Icons.check_circle_rounded : Icons.schedule_rounded,
                            color: p.paid ? ChronosColors.teal : ChronosColors.rose,
                            filled: p.paid,
                            onTap: () => s.toggleAdvanceParticipantPaid(adv.id, i),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildTransactionsSection(
    BuildContext context,
    ChronosStore s,
    List<FinanceTransaction> txs,
  ) {
    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Movimenti',
            subtitle: 'Entrate (+) e spese (-)',
            trailing: IconButton.outlined(
              onPressed: () => _showAddTxDialog(context, s),
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          if (txs.isEmpty)
            EmptyStateCard(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Nessun movimento',
              subtitle: 'Aggiungi spese o entrate per monitorare il tuo bilancio giornaliero.',
              accent: ChronosColors.gold,
              actionLabel: 'Aggiungi movimento',
              onAction: () => _showAddTxDialog(context, s),
            )
          else
            for (final tx in txs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: ChronosColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        tx.amount >= 0 ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                        size: 18,
                        color: tx.amount >= 0 ? ChronosColors.teal : ChronosColors.rose,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tx.title, style: ChronosText.sans(13.5, weight: FontWeight.w600)),
                            Text('${tx.category} · ${tx.dateIso}', style: ChronosText.sans(11.5, color: ChronosColors.textMuted)),
                          ],
                        ),
                      ),
                      Text(
                        '${tx.amount >= 0 ? '+' : '-'}€ ${tx.amount.abs().toStringAsFixed(2)}',
                        style: ChronosText.mono(
                          13.5,
                          color: tx.amount >= 0 ? ChronosColors.teal : ChronosColors.rose,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16, color: ChronosColors.textMuted),
                        onPressed: () => s.deleteFinanceTransaction(tx.id),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _showBudgetDialog(BuildContext context, ChronosStore s) async {
    final dailyCtrl = TextEditingController(text: s.dailyAllowanceBase.toStringAsFixed(0));
    final goalCtrl = TextEditingController(text: s.savingsGoal.toStringAsFixed(0));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Budget & Obiettivo', style: ChronosText.serif(19)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: dailyCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Budget giornaliero (€)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: goalCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Obiettivo salvadanaio (€)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              s.dailyAllowanceBase = double.tryParse(dailyCtrl.text.replaceAll(',', '.')) ?? s.dailyAllowanceBase;
              s.savingsGoal = double.tryParse(goalCtrl.text.replaceAll(',', '.')) ?? s.savingsGoal;
              s.persist();
              Navigator.pop(ctx);
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddTxDialog(BuildContext context, ChronosStore s) async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String category = 'Altro';
    bool isIncome = false;
    String dateIso = s.todayIso;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Nuovo Movimento', style: ChronosText.serif(19)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Spesa (-)')),
                    ButtonSegment(value: true, label: Text('Entrata (+)')),
                  ],
                  selected: {isIncome},
                  onSelectionChanged: (v) => setS(() => isIncome = v.first),
                ),
                const SizedBox(height: 10),
                TextField(controller: titleCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Descrizione')),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Importo (€)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  items: const ['Cibo', 'Palestra', 'Lavoro PT', 'Svago', 'Trasporti', 'Altro']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setS(() => category = v ?? 'Altro'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2035),
                    );
                    if (p != null) setS(() => dateIso = ChronosStore.isoOf(p));
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 15),
                  label: Text(dateIso, style: ChronosText.mono(12)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                final rawAmt = double.tryParse(amountCtrl.text.replaceAll(',', '.')) ?? 0;
                if (rawAmt <= 0 || titleCtrl.text.trim().isEmpty) return;
                s.addFinanceTransaction(
                  FinanceTransaction(
                    id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
                    title: titleCtrl.text.trim(),
                    category: category,
                    amount: isIncome ? rawAmt : -rawAmt,
                    dateIso: dateIso,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddAdvanceDialog(BuildContext context, ChronosStore s) async {
    final reasonCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final namesCtrl = TextEditingController();
    bool includeSelf = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Nuovo Anticipo Condiviso', style: ChronosText.serif(19)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: reasonCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Motivo (es. Cena, Biglietti)')),
                const SizedBox(height: 10),
                TextField(
                  controller: totalCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Importo totale anticipato (€)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: namesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Chi te li deve (separati da virgola)',
                    hintText: 'es. Marco, Luca, Giulia',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: includeSelf,
                  onChanged: (v) => setS(() => includeSelf = v),
                  title: const Text('Dividi includendo anche la mia quota', style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(
              onPressed: () {
                final total = double.tryParse(totalCtrl.text.replaceAll(',', '.')) ?? 0;
                final names = namesCtrl.text
                    .split(',')
                    .map((n) => n.trim())
                    .where((n) => n.isNotEmpty)
                    .toList();
                if (total <= 0 || names.isEmpty || reasonCtrl.text.trim().isEmpty) return;
                final divisor = includeSelf ? names.length + 1 : names.length;
                final share = total / divisor;
                s.addSharedAdvance(
                  SharedAdvance(
                    id: 'adv_${DateTime.now().millisecondsSinceEpoch}',
                    reason: reasonCtrl.text.trim(),
                    total: total,
                    dateIso: s.todayIso,
                    splitEqual: true,
                    participants: names.map((n) => DebtParticipant(name: n, share: share)).toList(),
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Salva Anticipo'),
            ),
          ],
        ),
      ),
    );
  }
}
