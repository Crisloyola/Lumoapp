import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';
import 'sales_report_pdf.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mi semana')),
      body: SafeArea(
        child: plan.when(
          data: (value) =>
              value.isPaid ? const _PaidReports() : const _ReportsUpgrade(),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('No se pudo verificar el plan: $error'),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportsUpgrade extends StatelessWidget {
  const _ReportsUpgrade();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: LumoColors.brandSoft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                LucideIcons.chartColumn,
                color: LumoColors.brandInk,
                size: 32,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Reportes y exportación',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Consulta tus ventas, ganancias, fiados y métodos de pago. '
              'Disponible en los planes Pro y Negocio.',
              style: TextStyle(color: LumoColors.muted, height: 1.45),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => context.push('/pro'),
              child: const Text('Ver planes'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaidReports extends ConsumerStatefulWidget {
  const _PaidReports();

  @override
  ConsumerState<_PaidReports> createState() => _PaidReportsState();
}

class _PaidReportsState extends ConsumerState<_PaidReports> {
  bool _exporting = false;

  Future<void> _export(SalesReport report) async {
    setState(() => _exporting = true);
    try {
      final bytes = await buildSalesReportPdf(report);
      final start = DateFormat('yyyyMMdd').format(report.startDate);
      final end = DateFormat('yyyyMMdd').format(report.endDate);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'lumo-reporte-$start-$end.pdf',
      );
    } catch (error) {
      if (mounted) {
        showLumoSnack(
          context,
          'No se pudo exportar el PDF: $error',
          type: LumoNoticeType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(last7DaysSalesReportProvider);
    return report.when(
      data: (value) => _ReportContent(
        report: value,
        exporting: _exporting,
        onExport: () => _export(value),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('No se pudo cargar el reporte: $error'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.invalidate(last7DaysSalesReportProvider),
                child: const Text('Intentar de nuevo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportContent extends StatelessWidget {
  const _ReportContent({
    required this.report,
    required this.exporting,
    required this.onExport,
  });

  final SalesReport report;
  final bool exporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('d MMM', 'es_PE');
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text('Últimos 7 días', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          '${dateFormat.format(report.startDate)} – ${DateFormat('d MMM yyyy', 'es_PE').format(report.endDate)}',
          style: const TextStyle(color: LumoColors.muted),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: exporting ? null : onExport,
          icon: exporting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(LucideIcons.fileDown),
          label: Text(exporting ? 'Preparando PDF…' : 'Exportar PDF'),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: width,
                  child: _MetricCard(
                    label: 'Total vendido',
                    value: soles(report.salesCents),
                    icon: LucideIcons.wallet,
                    detail: '${report.salesCount} ventas',
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _MetricCard(
                    label: 'Ganancia estimada',
                    value: soles(report.profitCents),
                    icon: LucideIcons.trendingUp,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _MetricCard(
                    label: 'Cobrado en ventas',
                    value: soles(report.paidSalesCents),
                    icon: LucideIcons.banknote,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _MetricCard(
                    label: 'Fiado generado',
                    value: soles(report.fiadoSalesCents),
                    icon: LucideIcons.handCoins,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _MetricCard(
                    label: 'Cobros de fiados',
                    value: soles(report.fiadoPaymentsCents),
                    icon: LucideIcons.receipt,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        _BreakdownCard(
          title: 'Ventas por método de pago',
          amounts: report.salesByMethod,
          emptyText: 'Aún no hay ventas en este periodo.',
        ),
        const SizedBox(height: 12),
        _BreakdownCard(
          title: 'Cobros de fiados por método',
          amounts: report.fiadoPaymentsByMethod,
          emptyText: 'Aún no hay cobros de fiados en este periodo.',
        ),
        const SizedBox(height: 24),
        Text('Día por día', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        LumoCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < report.days.length; i++) ...[
                _DayRow(day: report.days[i]),
                if (i < report.days.length - 1)
                  const Divider(height: 1, indent: 42),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'La ganancia es estimada según los costos y precios guardados al registrar cada venta.',
          style: TextStyle(color: LumoColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    this.detail,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return LumoCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: LumoColors.brandInk),
          const SizedBox(height: 9),
          Text(
            label,
            style: const TextStyle(color: LumoColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: amountStyle(20)),
          ),
          if (detail != null) ...[
            const SizedBox(height: 2),
            Text(
              detail!,
              style: const TextStyle(color: LumoColors.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({
    required this.title,
    required this.amounts,
    required this.emptyText,
  });

  final String title;
  final Map<PayMethod, int> amounts;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final active = amounts.entries.where((entry) => entry.value > 0).toList();
    return LumoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          if (active.isEmpty)
            Text(
              emptyText,
              style: const TextStyle(color: LumoColors.muted, fontSize: 13),
            )
          else
            for (final entry in active)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(child: Text(entry.key.label)),
                    Text(
                      soles(entry.value),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontFeatures: tabular,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});

  final SalesReportDay day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Icon(
            LucideIcons.calendarDays,
            size: 18,
            color: LumoColors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEE d', 'es_PE').format(day.date),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${day.salesCount} ${day.salesCount == 1 ? 'venta' : 'ventas'} · ganancia ${soles(day.profitCents)}',
                  style: const TextStyle(color: LumoColors.muted, fontSize: 12),
                ),
                Text(
                  'Fiado ${soles(day.fiadoSalesCents)} · cobros ${soles(day.fiadoPaymentsCents)}',
                  style: const TextStyle(color: LumoColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            soles(day.salesCents),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}
