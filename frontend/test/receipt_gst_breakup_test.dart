import 'package:flutter_test/flutter_test.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/services/bill_settings.dart';
import 'package:Vittam/services/printer_service_native.dart';

BillItem _item(String id, double price, double? rate) => BillItem(
      id: id,
      billId: 'b1',
      itemName: 'Item $id',
      quantity: 1,
      unitPrice: price,
      taxRate: rate,
      lineTotal: price * (1 + (rate ?? 0) / 100),
    );

// 100 @18% (tax 18) + 50 @0% + 200 @5% (tax 10), billed out of slab order.
final _bill = Bill(
  id: 'b1',
  businessId: 'biz1',
  billNumber: 'INV-1',
  subtotal: 350,
  taxAmount: 28,
  discountAmount: 0,
  total: 378,
  paymentMode: 'cash',
  status: 'finalized',
  createdByUserId: 'u1',
  createdAt: DateTime(2026, 12, 3),
  items: [_item('a', 100, 18), _item('b', 50, 0), _item('c', 200, 5)],
);

List<String> _texts(BillSettings s, {int dots = 576}) => [
      for (final r in PrinterService.instance
          .receiptRowsForTest(_bill, paperDots: dots, settings: s))
        r.cells.map((c) => c.text).join('|'),
    ];

void main() {
  test('Tax summary on: items grouped by slab, breakup adds up', () {
    for (final dots in [384, 576]) {
      final t = _texts(const BillSettings(), dots: dots);
      final h1 = t.indexOf('1) GST @ 0%');
      final h2 = t.indexOf('2) CGST @ 2.5%, SGST @ 2.5%');
      final h3 = t.indexOf('3) CGST @ 9%, SGST @ 9%');
      expect([h1, h2, h3].every((i) => i >= 0), true, reason: '$t');
      expect(h1 < h2 && h2 < h3, true);
      expect(t[h1 + 2].startsWith('Item b'), true);
      expect(t[h3 + 2].startsWith('Item a'), true);
      expect(t, contains('Item|Qty|Price|Total')); // no GST% column
      expect(t, contains('GST Breakup'));
      expect(t, contains('2|5|200.00|5.00|5.00'));
      expect(t, contains('3|18|100.00|9.00|9.00'));
      expect(t, contains('|Total|300.00|14.00|14.00'));
    }
  });

  test('Tax summary off: no slab headings, no breakup', () {
    final t = _texts(const BillSettings(showTaxSummary: false));
    expect(t.any((l) => l.contains(') CGST @') || l.contains(') GST @')), false);
    expect(t, isNot(contains('GST Breakup')));
    expect(t, contains('Item|Qty|Price|GST%|Total'));
  });
}
