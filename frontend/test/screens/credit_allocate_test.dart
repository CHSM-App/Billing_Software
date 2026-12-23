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

  test('less than the oldest bill: only it is paid, in part', () {
    expect(allocateOldestFirst(bills, 40), {'a': 40, 'b': 0, 'c': 0});
  });

  test('exactly the oldest bill: it clears, the rest untouched', () {
    expect(allocateOldestFirst(bills, 100), {'a': 100, 'b': 0, 'c': 0});
  });

  test('more than is owed never pays a bill past its due', () {
    expect(allocateOldestFirst(bills, 1000), {'a': 100, 'b': 200, 'c': 300});
  });

  test('paise stay exact (no float drift into the next bill)', () {
    final odd = [
      _bill('x', '2026-12-01T10:00:00Z', 33.33),
      _bill('y', '2026-12-02T10:00:00Z', 33.33),
      _bill('z', '2026-12-03T10:00:00Z', 33.34),
    ];
    final out = allocateOldestFirst(odd, 66.67);
    expect(out, {'x': 33.33, 'y': 33.33, 'z': 0.01});
    expect(out.values.fold<double>(0, (s, v) => s + v), closeTo(66.67, 1e-9));
  });

  test('a stray fraction of a paisa pays nothing', () {
    expect(allocateOldestFirst(bills, 0.003), {'a': 0, 'b': 0, 'c': 0});
  });

  test('works on an empty list', () {
    expect(allocateOldestFirst(const [], 100), isEmpty);
  });

  test("the caller's list is left in its order", () {
    final given = [...bills];
    allocateOldestFirst(given, 450);
    expect(given.map((b) => b.id), ['c', 'a', 'b']);
  });
}
