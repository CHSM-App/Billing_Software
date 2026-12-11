import 'package:flutter_test/flutter_test.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/services/bill_settings.dart';
import 'package:Vittam/services/printer_service_native.dart';

// Pay after print: a draft's bill printed WITHOUT a payment mode, handed to
// the table, settled later with whatever the customer actually pays by.

Bill _bill(String status) => Bill(
      id: 'b1',
      businessId: 'biz1',
      billNumber: 'INV-7',
      subtotal: 200,
      taxAmount: 0,
      discountAmount: 0,
      total: 200,
      paymentMode: 'cash',
      status: status,
      createdByUserId: 'u1',
      createdAt: DateTime(2026, 12, 9),
      items: [
        BillItem(
            id: 'a',
            billId: 'b1',
            itemName: 'Thali',
            quantity: 2,
            unitPrice: 100,
            lineTotal: 200),
      ],
    );

List<String> _texts(Bill bill) => [
      for (final r in PrinterService.instance
          .receiptRowsForTest(bill, settings: const BillSettings()))
        r.cells.map((c) => c.text).join('|'),
    ];

void main() {
  test('off until the owner switches it on; round-trips', () {
    expect(BillSettings.fromJson(null).payAfterPrint, isFalse);
    final on = BillSettings.fromJson({'pay_after_print': true});
    expect(on.payAfterPrint, isTrue);
    expect(BillSettings.fromJson(on.toJson()).payAfterPrint, isTrue);
  });

  test('a draft prints without a payment line; a settled bill keeps it', () {
    bool hasPayment(List<String> t) => t.any((l) => l.startsWith('Payment:'));
    expect(hasPayment(_texts(_bill('finalized'))), isTrue);
    final draft = _texts(_bill('draft'));
    expect(hasPayment(draft), isFalse, reason: '$draft');
    // The amount to pay still prints.
    expect(draft.any((l) => l.contains('200.00')), isTrue);
  });

  test('printed_at is read from the server bill', () {
    Map<String, dynamic> json([Object? printedAt]) => {
          'id': 'b1', 'business_id': 'biz1', 'bill_number': 'INV-7',
          'subtotal': 200, 'tax_amount': 0, 'total': 200,
          'payment_mode': 'cash', 'status': 'draft',
          'created_at': '2026-12-09T12:00:00Z', 'items': const [],
          'printed_at': printedAt,
        };
    expect(Bill.fromJson(json('2026-12-09T13:05:00.000Z')).printedAt,
        DateTime.utc(2026, 12, 9, 13, 5));
    expect(Bill.fromJson(json()).printedAt, isNull);
  });
}
