import 'package:flutter_test/flutter_test.dart';
import 'package:Vittam/services/statement_export.dart';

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
}
