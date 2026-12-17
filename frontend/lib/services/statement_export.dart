import 'dart:typed_data';

import 'package:intl/intl.dart';

import 'customer_export.dart';
import 'xlsx_writer.dart';

/// The customer (party) statement as rows — for the screen, Excel and PDF.
/// [d] is the server's statement: { opening, closing, total_debit,
/// total_credit, rows: [{ date, kind, ref, mode, paid_in, debit, credit,
/// balance }] }.
class StatementExport {
  static final _day = DateFormat('dd MMM yy');

  static double _n(Object? v) => v == null ? 0 : double.tryParse('$v') ?? 0;

  static String _mode(Object? m) {
    final s = '${m ?? ''}';
    return s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}';
  }

  /// "Bill INV-0011 · Cash", "Payment · UPI · INV-0011",
  /// "Paid with INV-0014 · INV-0011", "Return CN-0003 · Credit".
  static String particulars(Map r) {
    switch (r['kind']) {
      case 'payment':
        return r['paid_in'] != null
            ? 'Paid with ${r['paid_in']} · ${r['ref']}'
            : 'Payment · ${_mode(r['mode'])} · ${r['ref']}';
      case 'return':
        return 'Return ${r['ref']} · ${_mode(r['mode'])}';
      default:
        return 'Bill ${r['ref']} · ${_mode(r['mode'])}';
    }
  }

  static String date(Map r) =>
      _day.format(DateTime.parse('${r['date']}').toLocal());

  static List<Map> lines(Map<String, dynamic> d) =>
      ((d['rows'] as List?) ?? const []).cast<Map>();

  /// Header, opening balance, one row per entry, closing balance.
  static List<List<Object?>> rows(Map<String, dynamic> d) => [
        ['Date', 'Particulars', 'Debit', 'Credit', 'Balance'],
        ['', 'Opening balance', null, null, _n(d['opening'])],
        for (final r in lines(d))
          [date(r), particulars(r), _n(r['debit']), _n(r['credit']), _n(r['balance'])],
        ['', 'Closing balance', _n(d['total_debit']), _n(d['total_credit']), _n(d['closing'])],
      ];

  static Uint8List xlsx(Map<String, dynamic> d) => buildXlsx(
        sheetName: 'Statement',
        colWidths: const [11, 40, 12, 12, 12],
        rows: rows(d),
      );

  static Future<Uint8List> pdf(Map<String, dynamic> d,
          {required String businessName,
          required String customer,
          required String period}) =>
      CustomerExport.tablePdf(
        businessName: businessName,
        title: 'Statement: $customer',
        subtitle: '$period  ·  Opening ${_n(d['opening']).toStringAsFixed(2)}'
            '  ·  Closing ${_n(d['closing']).toStringAsFixed(2)}',
        rows: rows(d),
        widths: const [62, 195, 78, 78, 78],
      );
}
