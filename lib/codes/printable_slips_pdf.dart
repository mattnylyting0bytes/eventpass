import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/events/event.dart';

/// Builds a cut-ready A4 PDF containing all unused single-use code slips for [event].
Future<Uint8List> buildPrintableSlipsPdf(
  Event event,
  List<SingleUseCode> codes,
) async {
  final unused = codes.where((c) => !c.isUsed).toList();
  final doc = pw.Document(title: '${event.name} - Attendance Slips');

  final subtitleParts = [
    if (event.category != null) event.category!,
    if (event.sessionSummary != null) event.sessionSummary!,
  ];
  final subtitle = subtitleParts.join(' | ');

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (context) => [
        pw.Text(
          '${event.name} - Single-Use Attendance Slips',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        if (subtitle.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Text(
            subtitle,
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
          ),
        ],
        pw.SizedBox(height: 4),
        pw.Text(
          '${unused.length} unused ${unused.length == 1 ? "slip" : "slips"}',
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
        ),
        pw.SizedBox(height: 16),
        pw.Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var i = 0; i < unused.length; i++)
              pw.Container(
                width: 260,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(
                    color: PdfColors.grey500,
                    style: pw.BorderStyle.dashed,
                    width: 1,
                  ),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'EventPass',
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.teal700,
                          ),
                        ),
                        pw.Text(
                          'Slip #${i + 1}',
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      event.name,
                      maxLines: 1,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      pw.Text(
                        subtitle,
                        maxLines: 1,
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                    pw.SizedBox(height: 8),
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 10,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Center(
                        child: pw.Text(
                          unused[i].code,
                          style: pw.TextStyle(
                            font: pw.Font.courierBold(),
                            fontSize: 18,
                            letterSpacing: 3,
                          ),
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      'Enter this code in EventPass inside the venue.',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );

  return doc.save();
}
