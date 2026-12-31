import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/chronos_models.dart';
import '../services/chronos_store.dart';
import '../widgets/glass_card.dart';

const _categories = [
  'Cibo & Spesa',
  'Palestra & Integratori',
  'Svago & Nerd',
  'Trasporti',
  'Università',
  'Entrata PT',
  'Rimborso',
  'Altro',
];

class FinancesScreen extends StatefulWidget {
  const FinancesScreen({super.key, required this.store});
  final ChronosStore store;

  @override
  State<FinancesScreen> createState() => _FinancesScreenState();
}

class _FinancesScreenState extends State<FinancesScreen> {
  // Form movimento (+/-)
  bool _showTxForm = false;
  bool _isExpense = true;
  String _category = _categories.first;
  String _txDateIso = ChronosStore.isoOf(DateTime.now());
  final _txTitleCtrl = TextEditingController();
  final _txAmountCtrl = TextEditingController();

  // Form Anticipi per Altri (multi-partecipante con divisione equa!)
  bool _showAdvForm = false;
  bool _splitEqual = true;
  final String _advDateIso = ChronosStore.isoOf(DateTime.now());
  final _advPeopleCtrl = TextEditingController();
  final _advReasonCtrl = TextEditingController();
  final _advAmountCtrl = TextEditingController();

  @override
  void dispose() {
    _txTitleCtrl.dispose();
    _txAmountCtrl.dispose();
    _advPeopleCtrl.dispose();
    _advReasonCtrl.dispose();
    _advAmountCtrl.dispose();
    super.dispose();
  }

  void _addTransaction() {
    final amount = double.tryParse(_txAmountCtrl.text.replaceAll(',', '.')) ?? 0;
    if (amount <= 0) return;
    final title = _txTitleCtrl.text.trim().isEmpty ? _category : _txTitleCtrl.text.trim();
    widget.store.transactions.insert(
      0,
      FinanceTransaction(
        id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        category: _category,
        amount: _isExpense ? -amount : amount,
        dateIso: _txDateIso,
      ),
    );
    // NOTA: Finanze resta strettamente isolato — NON inserisce nulla in Agenda!
    _txTitleCtrl.clear();
    _txAmountCtrl.clear();
    setState(() => _showTxForm = false);
    widget.store.persist();
  }

  void _addAdvance() {
    final total = double.tryParse(_advAmountCtrl.text.replaceAll(',', '.')) ?? 0;
    final rawNames = _advPeopleCtrl.text
        .split(RegExp(r'[,;\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (total <= 0 || rawNames.isEmpty) return;

    final share = _splitEqual ? total / rawNames.length : total;
    final totalAmount = _splitEqual ? total : total * rawNames.length;
    final reason = _advReasonCtrl.text.trim().isEmpty ? 'Anticipo spesa' : _advReasonCtrl.text.trim();

    widget.store.advances.insert(
      0,
      SharedAdvance(
        id: 'adv_${DateTime.now().millisecondsSinceEpoch}',
        reason: reason,
        total: totalAmount,
        dateIso: _advDateIso,
        splitEqual: _splitEqual,
        participants: rawNames
            .map((name) => DebtParticipant(name: name, share: double.parse(share.toStringAsFixed(2))))
            .toList(),
      ),
    );

    _advPeopleCtrl.clear();
    _advReasonCtrl.clear();
    _advAmountCtrl.clear();
    setState(() => _showAdvForm = false);
    widget.store.persist();
  }

  void _markParticipantPaid(SharedAdvance adv, DebtParticipant p) {
    if (p.paid) return;
    p.paid = true;
    widget.store.transactions.insert(
      0,
      FinanceTransaction(
        id: 'rmb_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Rimborso ${p.name} · ${adv.reason}',
        category: 'Rimborso',
        amount: p.share,
        dateIso: widget.store.todayIso,
      ),
    );
    widget.store.persist();
  }

  Future<void> _editBudgetDialog(BuildContext context, ChronosStore store) async {
    final bCtrl = TextEditingController(
      text: store.dailyAllowanceBase > 0 ? store.dailyAllowanceBase.toStringAsFixed(0) : '',
    );
    final gCtrl = TextEditingController(
      text: store.savingsGoal > 0 ? store.savingsGoal.toStringAsFixed(0) : '1000',
    );
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ChronosColors.surface,
        title: const Text('Budget & Salvadanaio'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Budget giornaliero (€)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: gCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Obiettivo salvadanaio (€)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              store.dailyAllowanceBase = double.tryParse(bCtrl.text.replaceAll(',', '.')) ?? store.dailyAllowanceBase;
              store.savingsGoal = (double.tryParse(gCtrl.text.replaceAll(',', '.')) ?? store.savingsGoal).clamp(1, 9999999);
              store.persist();
              Navigator.pop(context);
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    bCtrl.dispose();
    gCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final previewNames = _advPeopleCtrl.text
        .split(RegExp(r'[,;\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final previewAmt = double.tryParse(_advAmountCtrl.text.replaceAll(',', '.')) ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        ChronosSectionHeader(
          kicker: 'Il Pianeta del Tesoro · Modulo Isolato',
          title: 'Finanze & Tesoro',
          subtitle: 'Spese, entrate e anticipi di gruppo — separati dall’Agenda',
          accent: ChronosColors.star,
        ),
        const SizedBox(height: 14),

        // Hero KPI: Libero da spendere oggi + Anticipi da ricevere
        Row(
          children: [
            Expanded(
              child: ChronosGlass(
                borderColor: ChronosColors.star.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('LIBERO OGGI', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.0)),
                        ),
                        GestureDetector(
                          onTap: () => _editBudgetDialog(context, store),
                          child: const Icon(Icons.edit_outlined, size: 15, color: ChronosColors.star),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '€${store.freeToSpendToday.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      store.dailyAllowanceBase > 0
                          ? 'Budget €${store.dailyAllowanceBase.toStringAsFixed(0)} · Speso €${store.spentToday.toStringAsFixed(2)}'
                          : 'Tocca la matita per impostare il budget',
                      style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim),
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
                    const Text('DA RICEVERE (ANTICIPI)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.0)),
                    const SizedBox(height: 6),
                    Text(
                      '€${store.pendingAdvancesTotal.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: ChronosColors.cyan),
                    ),
                    Text(
                      '${store.advances.where((a) => a.remaining > 0).length} crediti aperti',
                      style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Pulsanti azione principali
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ChronosColors.star,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => setState(() {
                  _showTxForm = !_showTxForm;
                  if (_showTxForm) _showAdvForm = false;
                }),
                icon: const Icon(Icons.swap_vert_rounded, size: 18),
                label: const Text('Aggiungi / Togli €'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ChronosColors.cyan,
                  side: BorderSide(color: ChronosColors.cyan.withValues(alpha: 0.50)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => setState(() {
                  _showAdvForm = !_showAdvForm;
                  if (_showAdvForm) _showTxForm = false;
                }),
                icon: const Icon(Icons.groups_rounded, size: 18),
                label: const Text('+ Anticipo Altri'),
              ),
            ),
          ],
        ),

        // Form Movimento (+/-)
        if (_showTxForm) ...[
          const SizedBox(height: 12),
          ChronosGlass(
            borderColor: ChronosColors.star.withValues(alpha: 0.50),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('− Uscita (Togli)')),
                    ButtonSegment(value: false, label: Text('+ Entrata (Aggiungi)')),
                  ],
                  selected: {_isExpense},
                  onSelectionChanged: (s) => setState(() => _isExpense = s.first),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _txTitleCtrl,
                        decoration: const InputDecoration(hintText: 'Descrizione movimento...'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _txAmountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: '€'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _category,
                        dropdownColor: ChronosColors.surface,
                        decoration: const InputDecoration(labelText: 'Categoria'),
                        items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(_txDateIso) ?? DateTime.now(),
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2032),
                        );
                        if (d != null) setState(() => _txDateIso = ChronosStore.isoOf(d));
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 15),
                      label: Text(_txDateIso.substring(5)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.star, foregroundColor: Colors.black),
                    onPressed: _addTransaction,
                    child: const Text('Registra Movimento'),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Form Anticipo Multi-Partecipante
        if (_showAdvForm) ...[
          const SizedBox(height: 12),
          ChronosGlass(
            borderColor: ChronosColors.cyan.withValues(alpha: 0.50),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('NUOVO ANTICIPO PER ALTRI (ANCHE PIÙ PERSONE)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.0)),
                const SizedBox(height: 10),
                TextField(
                  controller: _advPeopleCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Partecipanti separati da virgola (es. Luca, Ale, Fede)',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _advReasonCtrl,
                        decoration: const InputDecoration(hintText: 'Motivo (es. Pizzeria, Cinema...)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _advAmountCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: _splitEqual ? 'Totale €' : '€ cad.'),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dividi in parti uguali (Totale ÷ N)', style: TextStyle(fontSize: 13.5)),
                  subtitle: previewNames.isNotEmpty && previewAmt > 0
                      ? Text(
                          '${previewNames.length} persone → €${(_splitEqual ? previewAmt / previewNames.length : previewAmt).toStringAsFixed(2)} a testa',
                          style: const TextStyle(color: ChronosColors.cyan, fontSize: 12),
                        )
                      : null,
                  value: _splitEqual,
                  onChanged: (v) => setState(() => _splitEqual = v),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ChronosColors.cyan, foregroundColor: Colors.black),
                    onPressed: _addAdvance,
                    child: const Text('Salva Anticipo'),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        // Salvadanaio
        ChronosGlass(
          borderColor: ChronosColors.star.withValues(alpha: 0.32),
          child: Row(
            children: [
              const Icon(Icons.savings_rounded, color: ChronosColors.star, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Salvadanaio Tesoro', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const Spacer(),
                        Text(
                          '€${store.savingsJar.toStringAsFixed(0)} / €${store.savingsGoal.toStringAsFixed(0)}',
                          style: const TextStyle(color: ChronosColors.star, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: (store.savingsJar / store.savingsGoal).clamp(0.0, 1.0),
                        backgroundColor: Colors.white12,
                        valueColor: const AlwaysStoppedAnimation(ChronosColors.star),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: ChronosColors.star, foregroundColor: Colors.black),
                onPressed: () {
                  store.savingsJar += 50;
                  store.persist();
                },
                child: const Text('+€50'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        const Text('ANTICIPI PER ALTRI', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: ChronosColors.cyan, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        ...store.advances.map((adv) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ChronosGlass(
                borderColor: (adv.remaining > 0 ? ChronosColors.cyan : ChronosColors.emerald).withValues(alpha: 0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(adv.reason, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              Text(
                                '${adv.dateIso} · Totale €${adv.total.toStringAsFixed(2)}${adv.splitEqual ? ' (diviso equamente)' : ''}',
                                style: const TextStyle(fontSize: 12, color: ChronosColors.textDim),
                              ),
                            ],
                          ),
                        ),
                        ChronosPill(
                          label: adv.remaining > 0
                              ? 'Restano €${adv.remaining.toStringAsFixed(2)}'
                              : 'Saldato ✓',
                          color: adv.remaining > 0 ? ChronosColors.cyan : ChronosColors.emerald,
                          filled: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...adv.participants.map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Icon(
                                p.paid ? Icons.check_circle_rounded : Icons.person_outline_rounded,
                                size: 18,
                                color: p.paid ? ChronosColors.emerald : ChronosColors.textDim,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    decoration: p.paid ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                              ),
                              Text(
                                '€${p.share.toStringAsFixed(2)}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 10),
                              if (!p.paid)
                                FilledButton.tonal(
                                  onPressed: () => _markParticipantPaid(adv, p),
                                  child: const Text('Ricevuto ✓'),
                                )
                              else
                                const Text('Ottenuto', style: TextStyle(fontSize: 12, color: ChronosColors.emerald, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            )),

        const SizedBox(height: 12),
        const Text('ULTIMI MOVIMENTI', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: ChronosColors.star, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        ...store.transactions.map((tx) {
          final pos = tx.amount >= 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ChronosGlass(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    pos ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                    color: pos ? ChronosColors.emerald : ChronosColors.rose,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tx.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${tx.category} · ${tx.dateIso}', style: const TextStyle(fontSize: 11.5, color: ChronosColors.textDim)),
                      ],
                    ),
                  ),
                  Text(
                    '${pos ? '+' : '-'}€${tx.amount.abs().toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: pos ? ChronosColors.emerald : ChronosColors.rose,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      store.transactions.removeWhere((t) => t.id == tx.id);
                      store.persist();
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ChronosColors.textFaint),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
