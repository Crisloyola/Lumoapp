import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/money.dart';
import '../../data/repository.dart';

Future<Uint8List> buildSalesReportPdf(SalesReport report) async {
  final regularFont = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Inter-Regular.ttf'),
  );
  final boldFont = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Inter-Bold.ttf'),
  );
  final document = pw.Document(
    theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
  );
  final dateFormat = DateFormat('dd/MM/yyyy');

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => [
        pw.Text(
          'LUMO',
          style: pw.TextStyle(
            color: PdfColors.deepOrange700,
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          'Reporte de ventas',
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Últimos 7 días · ${dateFormat.format(report.startDate)} - ${dateFormat.format(report.endDate)}',
          style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
        ),
        pw.SizedBox(height: 20),
        _sectionTitle('Resumen'),
        _table([
          ['Ventas registradas', '${report.salesCount}'],
          ['Total vendido', soles(report.salesCents)],
          ['Cobrado en ventas', soles(report.paidSalesCents)],
          ['Fiado generado', soles(report.fiadoSalesCents)],
          ['Cobros de fiados', soles(report.fiadoPaymentsCents)],
          ['Ganancia estimada', soles(report.profitCents)],
        ]),
        pw.SizedBox(height: 18),
        _sectionTitle('Ventas por método de pago'),
        _table([
          for (final entry in report.salesByMethod.entries)
            if (entry.value > 0) [entry.key.label, soles(entry.value)],
          if (report.salesByMethod.values.every((value) => value == 0))
            ['Sin ventas en este periodo', 'S/ 0.00'],
        ]),
        pw.SizedBox(height: 18),
        _sectionTitle('Cobros de fiados por método'),
        _table([
          for (final entry in report.fiadoPaymentsByMethod.entries)
            if (entry.value > 0) [entry.key.label, soles(entry.value)],
          if (report.fiadoPaymentsByMethod.values.every((value) => value == 0))
            ['Sin cobros de fiados', 'S/ 0.00'],
        ]),
        pw.SizedBox(height: 18),
        _sectionTitle('Detalle por día'),
        _table(
          [
            for (final day in report.days)
              [
                dateFormat.format(day.date),
                '${day.salesCount}',
                soles(day.salesCents),
                soles(day.fiadoSalesCents),
                soles(day.fiadoPaymentsCents),
                soles(day.profitCents),
              ],
          ],
          headers: const [
            'Fecha',
            'Ventas',
            'Total',
            'Fiado',
            'Cobros',
            'Ganancia',
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text(
          'Ganancia estimada según los costos y precios guardados al registrar cada venta.',
          style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 9),
        ),
      ],
    ),
  );

  return document.save();
}

pw.Widget _sectionTitle(String title) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 8),
  child: pw.Text(
    title,
    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
  ),
);

pw.Widget _table(List<List<String>> rows, {List<String>? headers}) {
  final allRows = <List<String>>[?headers, ...rows];
  final columnCount = allRows.first.length;
  final columnWidths = switch (columnCount) {
    6 => {
      0: const pw.FlexColumnWidth(1.1),
      1: const pw.FlexColumnWidth(0.65),
      2: const pw.FlexColumnWidth(1),
      3: const pw.FlexColumnWidth(1),
      4: const pw.FlexColumnWidth(1),
      5: const pw.FlexColumnWidth(1),
    },
    _ => {0: const pw.FlexColumnWidth(2), 1: const pw.FlexColumnWidth(1)},
  };
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
    columnWidths: columnWidths,
    children: [
      for (var index = 0; index < allRows.length; index++)
        pw.TableRow(
          decoration: index == 0 && headers != null
              ? const pw.BoxDecoration(color: PdfColors.grey200)
              : null,
          children: [
            for (final cell in allRows[index])
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                child: pw.Text(
                  cell,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: index == 0 && headers != null
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}
