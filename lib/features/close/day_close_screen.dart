import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/contact.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';

/// Cash that should be in the drawer: cash sales plus fiado paid back in cash.
/// Yape, Plin and card go to the account, and fiado hasn't been paid yet.
int expectedCashCents(SalesReport r) =>
    (r.salesByMethod[PayMethod.efectivo] ?? 0) + (r.fiadoPaymentsByMethod[PayMethod.efectivo] ?? 0);

/// Plain-text summary to send by WhatsApp (to the owner, a partner, the accountant).
String dayCloseText(SalesReport r, {required DateTime day, int openingCents = 0}) {
  final sales = r.salesByMethod;
  final payments = r.fiadoPaymentsByMethod.entries.where((e) => e.value > 0);
  return [
    '*Cierre del día · ${DateFormat("EEEE d 'de' MMMM", 'es_PE').format(day)}*',
    '',
    'Ventas: ${r.salesCount} · ${soles(r.salesCents)}',
    for (final m in PayMethod.values)
      if ((sales[m] ?? 0) > 0) '• ${m == PayMethod.fiado ? 'Fiado (por cobrar)' : m.label}: ${soles(sales[m]!)}',
    if (payments.isNotEmpty) ...[
      '',
      'Cobros de fiado: ${soles(r.fiadoPaymentsCents)}',
      for (final e in payments) '• ${e.key.label}: ${soles(e.value)}',
    ],
    '',
    'Efectivo esperado en caja: ${soles(expectedCashCents(r) + openingCents)}'
        '${openingCents > 0 ? ' (incluye ${soles(openingCents)} de sencillo)' : ''}',
    'Ganancia: ${soles(r.profitCents)}',
    '',
    'Enviado desde Lumo',
  ].join('\n');
}

/// Cierre del día: what came in, how, and the cash that should be in the drawer.
class DayCloseScreen extends ConsumerStatefulWidget {
  const DayCloseScreen({super.key});

  @override
  ConsumerState<DayCloseScreen> createState() => _DayCloseScreenState();
}

class _DayCloseScreenState extends ConsumerState<DayCloseScreen> {
  static const _openingKey = 'cierre.sencillo';

  DateTime _day = _today();
  final _opening = TextEditingController();
  final _counted = TextEditingController();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    // Most shops open with the same change every day: remember the last amount.
    SharedPreferencesAsync().getInt(_openingKey).then((cents) {
      if (mounted && cents != null && cents > 0 && _opening.text.isEmpty) {
        setState(() => _opening.text = centsToInput(cents));
      }
    });
  }

  @override
  void dispose() {
    _opening.dispose();
    _counted.dispose();
    super.dispose();
  }

  int get _openingCents => parseCents(_opening.text) ?? 0;

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2024),
      lastDate: _today(),
      helpText: 'Ver el cierre de',
    );
    if (picked != null) {
      setState(() {
        _day = picked;
        _counted.clear();
      });
    }
  }

  Future<void> _share(SalesReport r) async {
    final ok = await openWhatsApp(dayCloseText(r, day: _day, openingCents: _openingCents));
    if (!ok && mounted) showLumoSnack(context, 'No se pudo abrir WhatsApp', type: LumoNoticeType.error);
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(dayCloseProvider(_day));
    final isToday = _day == _today();
    return Scaffold(
      appBar: AppBar(
        title: Text(isToday ? 'Cierre de hoy' : 'Cierre del ${DateFormat("d 'de' MMM", 'es_PE').format(_day)}'),
        actions: [
          IconButton(tooltip: 'Ver otro día', onPressed: _pickDay, icon: const Icon(LucideIcons.calendarDays)),
        ],
      ),
      body: SafeArea(
        top: false,
        child: report.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('No se pudo calcular el cierre: $e')),
          data: (r) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(
                toBeginningOfSentenceCase(DateFormat("EEEE d 'de' MMMM", 'es_PE').format(_day)),
                style: const TextStyle(color: LumoColors.muted),
              ),
              const SizedBox(height: 12),
              _CashCard(report: r, openingCents: _openingCents),
              const SizedBox(height: 12),
              _CountCard(
                opening: _opening,
                counted: _counted,
                expectedCents: expectedCashCents(r) + _openingCents,
                onOpeningChanged: () {
                  setState(() {});
                  SharedPreferencesAsync().setInt(_openingKey, _openingCents);
                },
                onCountedChanged: () => setState(() {}),
              ),
              const SizedBox(height: 12),
              _SalesCard(report: r),
              if (r.fiadoPaymentsCents > 0) ...[
                const SizedBox(height: 12),
                _PaymentsCard(report: r),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _share(r),
                icon: const Icon(LucideIcons.send),
                label: const Text('Enviar cierre por WhatsApp'),
              ),
              const SizedBox(height: 10),
              const Text(
                'La ganancia es estimada con el costo guardado de cada producto. '
                'Yape, Plin y tarjeta no entran a la caja: llegan a tu cuenta.',
                style: TextStyle(color: LumoColors.muted, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({required this.report, required this.openingCents});
  final SalesReport report;
  final int openingCents;

  @override
  Widget build(BuildContext context) {
    final cashSales = report.salesByMethod[PayMethod.efectivo] ?? 0;
    final cashPayments = report.fiadoPaymentsByMethod[PayMethod.efectivo] ?? 0;
    final parts = [
      if (openingCents > 0) 'sencillo ${soles(openingCents)}',
      'ventas ${soles(cashSales)}',
      if (cashPayments > 0) 'cobros de fiado ${soles(cashPayments)}',
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: LumoColors.ink, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Efectivo esperado en caja', style: TextStyle(color: Colors.white60)),
          const SizedBox(height: 6),
          Text(soles(expectedCashCents(report) + openingCents), style: amountStyle(34, color: Colors.white)),
          const SizedBox(height: 4),
          Text(
            'En efectivo: ${parts.join(' + ')}',
            style: const TextStyle(color: Colors.white70, fontSize: 14, fontFeatures: tabular),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _Stat(label: 'Vendiste', value: soles(report.salesCents), detail: _count(report.salesCount))),
              Expanded(child: _Stat(label: 'Ganancia', value: soles(report.profitCents), highlight: true)),
            ],
          ),
        ],
      ),
    );
  }

  static String _count(int n) => '$n ${n == 1 ? 'venta' : 'ventas'}';
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.detail, this.highlight = false});
  final String label;
  final String value;
  final String? detail;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 13)),
        Text(value, style: amountStyle(20, color: highlight ? LumoColors.sun : Colors.white)),
        if (detail != null) Text(detail!, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    );
  }
}

/// Count the drawer: tells you if it matches, or how much is over or short.
class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.opening,
    required this.counted,
    required this.expectedCents,
    required this.onOpeningChanged,
    required this.onCountedChanged,
  });

  final TextEditingController opening;
  final TextEditingController counted;
  final int expectedCents;
  final VoidCallback onOpeningChanged;
  final VoidCallback onCountedChanged;

  @override
  Widget build(BuildContext context) {
    final countedCents = parseCents(counted.text);
    final diff = countedCents == null ? null : countedCents - expectedCents;
    const money = TextInputType.numberWithOptions(decimal: true);
    return LumoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Cuadra tu caja', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: opening,
                  keyboardType: money,
                  onChanged: (_) => onOpeningChanged(),
                  decoration: const InputDecoration(labelText: 'Abriste con', prefixText: 'S/ '),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: counted,
                  keyboardType: money,
                  onChanged: (_) => onCountedChanged(),
                  decoration: const InputDecoration(labelText: 'Contaste', prefixText: 'S/ '),
                ),
              ),
            ],
          ),
          if (diff != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: diff == 0 ? LumoColors.success : (diff > 0 ? LumoColors.warning : LumoColors.danger),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    diff == 0 ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                    color: _ink(diff),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      diff == 0
                          ? 'Tu caja cuadra.'
                          : diff > 0
                          ? 'Sobran ${soles(diff)}. ¿Una venta sin registrar?'
                          : 'Faltan ${soles(-diff)}. Revisa vueltos y ventas anotadas.',
                      style: TextStyle(color: _ink(diff), fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Color _ink(int diff) =>
      diff == 0 ? LumoColors.successInk : (diff > 0 ? LumoColors.warningInk : LumoColors.dangerInk);
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.report});
  final SalesReport report;

  @override
  Widget build(BuildContext context) {
    final by = report.salesByMethod;
    final digital = (by[PayMethod.yape] ?? 0) + (by[PayMethod.plin] ?? 0);
    return LumoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cómo te pagaron', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          _Row(LucideIcons.banknote, 'Efectivo', by[PayMethod.efectivo] ?? 0),
          _Row(LucideIcons.smartphone, 'Yape / Plin', digital, detail: _yapePlin(by)),
          _Row(LucideIcons.creditCard, 'Tarjeta', by[PayMethod.tarjeta] ?? 0),
          _Row(LucideIcons.handCoins, 'Fiado (por cobrar)', by[PayMethod.fiado] ?? 0),
          const Divider(height: 20),
          _Row(LucideIcons.wallet, 'Total vendido', report.salesCents, bold: true),
        ],
      ),
    );
  }

  static String? _yapePlin(Map<PayMethod, int> by) {
    final y = by[PayMethod.yape] ?? 0, p = by[PayMethod.plin] ?? 0;
    return y > 0 && p > 0 ? 'Yape ${soles(y)} · Plin ${soles(p)}' : null;
  }
}

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.report});
  final SalesReport report;

  @override
  Widget build(BuildContext context) {
    return LumoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Te pagaron fiados', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final e in report.fiadoPaymentsByMethod.entries)
            if (e.value > 0) _Row(LucideIcons.receipt, e.key.label, e.value),
          const Divider(height: 20),
          _Row(LucideIcons.handCoins, 'Total cobrado', report.fiadoPaymentsCents, bold: true),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.cents, {this.detail, this.bold = false});
  final IconData icon;
  final String label;
  final int cents;
  final String? detail;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final weight = bold ? FontWeight.w700 : FontWeight.w500;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: cents > 0 || bold ? LumoColors.brandInk : LumoColors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontWeight: weight)),
                if (detail != null) Text(detail!, style: const TextStyle(color: LumoColors.muted, fontSize: 12)),
              ],
            ),
          ),
          Text(
            soles(cents),
            style: TextStyle(
              fontWeight: weight,
              fontFeatures: tabular,
              color: cents > 0 || bold ? LumoColors.ink : LumoColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
