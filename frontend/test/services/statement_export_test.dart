import 'package:flutter_test/flutter_test.dart';
import 'package:Vittam/services/statement_export.dart';
import 'package:intl/intl.dart';

void main() {
  final d = <String, dynamic>{
    'opening': 100, 'closing': 350, 'total_debit': 750, 'total_credit': 500,
    'rows': [
      {'date': '2026-12-02T10:00:00Z', 'kind': 'bill', 'ref': 'INV-1', 'mode': 'cash',
        'debit': 300, 'credit': 300, 'balance': 100},
      {'date': '2026-12-03T10:00:00Z', 'kind': 'bill', 'ref': 'INV-2', 'mode': 'credit',
        'debit': 450, 'credit': 0, 'balance': 550},
      {'date': '2026-12-05T10:00:00Z', 'kind': 'payment', 'ref': 'INV-2', 'mode': 'upi',
        'paid_in': 'INV-3', 'debit': 0, 'credit': 200, 'balance': 350},
    ],
  };

  test('header, opening, one row per entry, closing', () {
    final rows = StatementExport.rows(d);
    expect(rows.first, ['Date', 'Particulars', 'Debit', 'Credit', 'Balance']);
    expect(rows[1], ['', 'Opening balance', null, null, 100.0]);
    expect(rows[2].sublist(1), ['Bill INV-1 · Cash', 300.0, 300.0, 100.0]);
    expect(rows[4][1], 'Paid with INV-3 · INV-2');
    expect(rows.last, ['', 'Closing balance', 750.0, 500.0, 350.0]);
    expect(rows.length, 6);
  });

  group('particulars', () {
    test('a payment taken on its own names its mode', () {
      expect(
          StatementExport.particulars(
              {'kind': 'payment', 'ref': 'INV-2', 'mode': 'upi'}),
          'Payment · Upi · INV-2');
    });

    test('a return names its credit note and refund mode', () {
      expect(
          StatementExport.particulars(
              {'kind': 'return', 'ref': 'CN-0003', 'mode': 'credit'}),
          'Return CN-0003 · Credit');
    });

    test('a bill with no mode leaves it blank, not "null"', () {
      expect(StatementExport.particulars({'kind': 'bill', 'ref': 'INV-9'}),
          'Bill INV-9 · ');
    });
  });

  test('amounts as strings (DECIMAL from the driver) are numbers', () {
    final rows = StatementExport.rows({
      'opening': '12.50', 'closing': '0', 'total_debit': '12.50',
      'total_credit': null,
      'rows': [
        {'date': '2026-12-02T10:00:00Z', 'kind': 'bill', 'ref': 'INV-1',
          'mode': 'cash', 'debit': '12.50', 'credit': '0', 'balance': '25'},
      ],
    });
    expect(rows[1][4], 12.5);
    expect(rows[2].sublist(2), [12.5, 0.0, 25.0]);
    expect(rows.last.sublist(2), [12.5, 0.0, 0.0]);
  });

  test('no entries in the period: just opening and closing', () {
    final rows = StatementExport.rows({'opening': 40, 'closing': 40});
    expect(rows.map((r) => r[1]), ['Particulars', 'Opening balance', 'Closing balance']);
  });

  test('dates show as "dd MMM yy" in local time', () {
    final r = {'date': '2026-12-02T10:00:00Z'};
    final local = DateTime.parse('2026-12-02T10:00:00Z').toLocal();
    expect(StatementExport.date(r), DateFormat('dd MMM yy').format(local));
  });

  test('the export files build', () async {
    expect(StatementExport.xlsx(d), isNotEmpty);
  });
}
