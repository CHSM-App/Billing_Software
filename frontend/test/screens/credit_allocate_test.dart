import 'package:flutter_test/flutter_test.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/screens/credit_customer_bills_screen.dart';

Bill _bill(String id, String createdAt, double total) => Bill.fromJson({
      'id': id, 'business_id': 'biz1', 'bill_number': id,
      'subtotal': total, 'tax_amount': 0, 'total': total,
      'payment_mode': 'credit', 'status': 'finalized',
      'payment_status': 'unpaid',
      'created_at': createdAt, 'items': const [],
    });

void main() {
  // Given newest first, as the Credit tab lists them.
  final bills = [
    _bill('c', '2026-12-03T10:00:00Z', 300),
    _bill('a', '2026-12-01T10:00:00Z', 100),
    _bill('b', '2026-12-02T10:00:00Z', 200),
  ];

  test('the amount clears the oldest bills first, the last in part', () {
    expect(allocateOldestFirst(bills, 450), {'a': 100, 'b': 200, 'c': 150});
  });

  test('the whole due clears every bill', () {
    expect(allocateOldestFirst(bills, 600), {'a': 100, 'b': 200, 'c': 300});
  });

  test('nothing entered pays nothing', () {
    expect(allocateOldestFirst(bills, 0), {'a': 0, 'b': 0, 'c': 0});
  });
}
