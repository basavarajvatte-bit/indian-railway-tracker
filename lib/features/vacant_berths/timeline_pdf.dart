import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/time_format.dart';
import 'route_timeline.dart';
import 'seat_plan_text.dart';
import 'station_vacancies.dart';
import 'timeline_theme.dart';

/// Builds a PDF that looks like the full-screen timeline: the same dark page,
/// the same station cards and green badges, every station in order. A PDF has
/// no "Pura dekho" button, so every free berth of every station is printed.
/// The PDF viewer scrolls it, page after page.
class TimelinePdf {
  const TimelinePdf._();

  static const PdfColor _background = PdfColor.fromInt(0xFF0E1815);
  static const PdfColor _card = PdfColor.fromInt(0xFF16251F);
  static const PdfColor _line = PdfColor.fromInt(0xFF2B4138);
  static const PdfColor _green = PdfColor.fromInt(0xFF2FD08F);
  static const PdfColor _deepGreen = PdfColor.fromInt(0xFF14684A);
  static const PdfColor _amber = PdfColor.fromInt(0xFFF4B840);
  static const PdfColor _grey = PdfColor.fromInt(0xFF35463F);
  static const PdfColor _text = PdfColor.fromInt(0xFFE3EAE6);
  static const PdfColor _muted = PdfColor.fromInt(0xFF9DB0A7);

  static const double _timeWidth = 56;
  static const double _radius = 14;

  /// The PDF file, as bytes.
  static Future<Uint8List> build({
    required List<TimelineStop> rows,
    required String trainNumber,
    required String Function(String code) label,
    String? from,
    String? to,
  }) async {
    final pw.Document doc = pw.Document(
      title: 'Train $trainNumber - berth khali',
      author: 'Railpath',
    );
    final String route = rows.isEmpty
        ? ''
        : '${label(rows.first.stop.code)} se ${label(rows.last.stop.code)}';
    final String pick = 'Kahan se: ${from == null ? '-' : label(from)}'
        '   .   Kahan tak: ${to == null ? '-' : label(to)}';

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: const PdfPageFormat(420, 800),
          margin: const pw.EdgeInsets.fromLTRB(12, 16, 12, 16),
          theme: pw.ThemeData.withFont(
            base: pw.Font.helvetica(),
            bold: pw.Font.helveticaBold(),
            italic: pw.Font.helveticaOblique(),
            boldItalic: pw.Font.helveticaBoldOblique(),
          ),
          buildBackground: (pw.Context context) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: _background),
          ),
        ),
        header: (pw.Context context) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                '$trainNumber  .  $route',
                style: const pw.TextStyle(
                  color: _text,
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                pick,
                style: const pw.TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
        ),
        footer: (pw.Context context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Railpath  .  page ${context.pageNumber}/${context.pagesCount}',
            style: const pw.TextStyle(color: _muted, fontSize: 8),
          ),
        ),
        build: (pw.Context context) => <pw.Widget>[
          if (rows.isEmpty)
            pw.Text(
              'Is train ke station nahi mile',
              style: const pw.TextStyle(color: _muted, fontSize: 10),
            ),
          for (final TimelineStop row in rows) ..._station(row, label),
        ],
      ),
    );
    return doc.save();
  }

  /// One station: the top of its card, then one widget per free berth, so a
  /// long list can continue on the next page.
  static List<pw.Widget> _station(
    TimelineStop row,
    String Function(String code) label,
  ) {
    final List<StationBerth> berths = row.vacantHere;
    final String subtitle = stationSubtitle(
      km: row.stop.km,
      passed: row.passed,
    );
    final List<pw.Widget> out = <pw.Widget>[];

    out.add(
      _strip(
        times: <String>[
          formatClock(row.stop.arrival),
          formatClock(row.stop.departure),
        ],
        dot: berths.isEmpty ? _grey : _green,
        card: pw.Container(
          padding: const pw.EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: pw.BoxDecoration(
            color: _card,
            borderRadius: berths.isEmpty
                ? pw.BorderRadius.circular(_radius)
                : const pw.BorderRadius.vertical(
                    top: pw.Radius.circular(_radius),
                  ),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.Expanded(
                    child: pw.Text(
                      label(row.stop.code),
                      style: const pw.TextStyle(
                        color: _text,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  if (berths.isNotEmpty)
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: pw.BoxDecoration(
                        color: _deepGreen,
                        borderRadius: pw.BorderRadius.circular(999),
                      ),
                      child: pw.Text(
                        '${berths.length} berth khali',
                        style: const pw.TextStyle(color: _green, fontSize: 9),
                      ),
                    ),
                ],
              ),
              if (subtitle.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: pw.Text(
                    subtitle,
                    style: const pw.TextStyle(color: _muted, fontSize: 9),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    for (int i = 0; i < berths.length; i++) {
      final StationBerth berth = berths[i];
      final bool last = i == berths.length - 1;
      out.add(
        _strip(
          card: pw.Container(
            padding: pw.EdgeInsets.fromLTRB(12, 4, 12, last ? 12 : 4),
            decoration: pw.BoxDecoration(
              color: _card,
              borderRadius: last
                  ? const pw.BorderRadius.vertical(
                      bottom: pw.Radius.circular(_radius),
                    )
                  : null,
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _deepGreen,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    '${berth.coachName}  .  berth ${berth.berthNo} '
                    '(${berth.typeName})',
                    style: const pw.TextStyle(color: _green, fontSize: 9),
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  <String>[
                    '${label(berth.fromCode)} se ${label(berth.toCode)} tak',
                    if (berth.minutes != null) durationText(berth.minutes!),
                    if (berth.km != null) '${berth.km} km',
                  ].join('  .  '),
                  style: const pw.TextStyle(color: _muted, fontSize: 9),
                ),
                if (TimelineTheme.needsTte(berth.quota))
                  pw.Text(
                    'quota ${berth.quota}, TTE hi allot karta hai',
                    style: const pw.TextStyle(color: _amber, fontSize: 8),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    out.add(pw.SizedBox(height: 6));
    return out;
  }

  /// The timeline strip around a card: the times on the left, the vertical
  /// line, and (on the first widget of a station) the dot.
  static pw.Widget _strip({
    required pw.Widget card,
    List<String>? times,
    PdfColor? dot,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.SizedBox(
          width: _timeWidth,
          child: times == null
              ? null
              : pw.Padding(
                  padding: const pw.EdgeInsets.only(right: 6, top: 2),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: <pw.Widget>[
                      for (final String t in times)
                        pw.Text(
                          t,
                          style: const pw.TextStyle(color: _text, fontSize: 8),
                        ),
                    ],
                  ),
                ),
        ),
        pw.Expanded(
          child: pw.Container(
            margin: const pw.EdgeInsets.only(left: 4),
            padding: const pw.EdgeInsets.only(left: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(left: pw.BorderSide(color: _line, width: 2)),
            ),
            child: pw.Stack(
              overflow: pw.Overflow.visible,
              children: <pw.Widget>[
                card,
                if (dot != null)
                  pw.Positioned(
                    left: -17,
                    top: 8,
                    child: pw.Container(
                      width: 8,
                      height: 8,
                      decoration: pw.BoxDecoration(
                        color: dot,
                        shape: pw.BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
