import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../state/app_state.dart';

/// The numbers the report is built from, computed once so the screen and the
/// PDF can never disagree.
class ReportNumbers {
  const ReportNumbers({
    required this.adherence,
    required this.sessionsDone,
    required this.sessionsPlanned,
    required this.bestHold,
    required this.weeksDone,
    required this.firstLeaks,
    required this.lastLeaks,
    required this.firstPads,
    required this.lastPads,
    required this.logDays,
  });

  final double adherence;
  final int sessionsDone;
  final int sessionsPlanned;
  final int bestHold;
  final int weeksDone;
  final double firstLeaks;
  final double lastLeaks;
  final double firstPads;
  final double lastPads;
  final int logDays;
}

ReportNumbers numbersFor(AppState state, DateTime now) {
  final logs = [...state.logs]..sort((a, b) => a.day.compareTo(b.day));
  final first = logs.take(14).toList();
  final last = logs.length <= 14 ? logs : logs.sublist(logs.length - 14);
  double avg(List<LogEntry> list, int Function(LogEntry) pick) {
    if (list.isEmpty) return 0;
    var sum = 0;
    for (final e in list) {
      sum += pick(e);
    }
    return sum / list.length;
  }

  return ReportNumbers(
    adherence: state.adherenceOn(now),
    sessionsDone: state.sessions.length,
    sessionsPlanned: state.plannedOn(now),
    bestHold: state.bestHold,
    weeksDone: state.weeksDone,
    firstLeaks: avg(first, (e) => e.leaks),
    lastLeaks: avg(last, (e) => e.leaks),
    firstPads: avg(first, (e) => e.pads),
    lastPads: avg(last, (e) => e.pads),
    logDays: logs.length,
  );
}

/// Builds the PDF a user can hand to a pelvic health physiotherapist.
/// `labels` are already-localized strings from the app; `rtl` switches the
/// layout for Arabic.
Future<Uint8List> buildReportPdf({
  required ReportNumbers numbers,
  required Map<String, String> labels,
  required bool rtl,
  required DateTime now,
}) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/almarai/Almarai-Regular.ttf'),
  );
  final latin = pw.Font.ttf(
    await rootBundle.load('assets/fonts/noto/NotoSans-Regular.ttf'),
  );
  final latinBold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/noto/NotoSans-Bold.ttf'),
  );
  final arabicBold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/almarai/Almarai-ExtraBold.ttf'),
  );

  final theme = pw.ThemeData.withFont(
    base: rtl ? regular : latin,
    bold: rtl ? arabicBold : latinBold,
    fontFallback: rtl ? [latin] : [regular],
  );

  final doc = pw.Document(theme: theme);
  final direction = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final sea = PdfColor.fromHex('#12564C');
  final soft = PdfColor.fromHex('#4C5B55');
  final line = PdfColor.fromHex('#DCE4DC');

  pw.Widget row(String label, String value) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 5),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: line, width: 0.6)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: pw.TextStyle(fontSize: 10.5, color: soft)),
            pw.Text(value,
                style: pw.TextStyle(
                    fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: direction,
      margin: const pw.EdgeInsets.fromLTRB(36, 40, 36, 40),
      build: (context) => [
        pw.Text(
          labels['title'] ?? '12-week report',
          style: pw.TextStyle(
            fontSize: 22,
            fontWeight: pw.FontWeight.bold,
            color: sea,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          '${labels['generated'] ?? 'Generated'} ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
          style: pw.TextStyle(fontSize: 10, color: soft),
        ),
        pw.SizedBox(height: 14),
        pw.Text(labels['intro'] ?? '',
            style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 3)),
        pw.SizedBox(height: 16),
        pw.Text(labels['numbers'] ?? 'Numbers',
            style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: sea)),
        pw.SizedBox(height: 6),
        row(labels['adherence'] ?? 'Adherence',
            '${(numbers.adherence * 100).round()}%'),
        row(labels['sessionsDone'] ?? 'Sessions completed',
            '${numbers.sessionsDone}'),
        row(labels['sessionsPlanned'] ?? 'Sessions planned',
            '${numbers.sessionsPlanned}'),
        row(labels['bestHold'] ?? 'Longest hold',
            '${numbers.bestHold} s'),
        row(labels['weeksCompleted'] ?? 'Weeks completed',
            '${numbers.weeksDone} ${labels['of'] ?? '/'} 12'),
        pw.SizedBox(height: 16),
        pw.Text(labels['symptoms'] ?? 'Symptoms',
            style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: sea)),
        pw.SizedBox(height: 6),
        row('${labels['firstTwoWeeks'] ?? 'First two weeks'}: ${labels['leaks'] ?? 'leaks'}',
            numbers.firstLeaks.toStringAsFixed(1)),
        row('${labels['lastTwoWeeks'] ?? 'Last two weeks'}: ${labels['leaks'] ?? 'leaks'}',
            numbers.lastLeaks.toStringAsFixed(1)),
        row('${labels['firstTwoWeeks'] ?? 'First two weeks'}: ${labels['pads'] ?? 'pads'}',
            numbers.firstPads.toStringAsFixed(1)),
        row('${labels['lastTwoWeeks'] ?? 'Last two weeks'}: ${labels['pads'] ?? 'pads'}',
            numbers.lastPads.toStringAsFixed(1)),
        row(labels['daysLogged'] ?? 'Days logged', '${numbers.logDays}'),
        pw.SizedBox(height: 18),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#F4F6F1'),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Text(
            labels['physioNote'] ?? '',
            style: const pw.TextStyle(fontSize: 9.5, lineSpacing: 3),
          ),
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          labels['disclaimer'] ?? '',
          style: pw.TextStyle(fontSize: 8.5, color: soft, lineSpacing: 2),
        ),
      ],
    ),
  );

  return doc.save();
}
