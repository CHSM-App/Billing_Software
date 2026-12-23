import 'package:Vittam/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fields added with held-order numbers (migration 095), void reasons (097)
/// and customer loyalty / profiles (087): how they parse and what they mean.
void main() {
  Map<String, dynamic> billJson([Map<String, dynamic> extra = const {}]) => {
        'id': 'b1',
        'business_id': 'biz',
        'bill_number': 'INV-0007',
        'subtotal': '100.00',
        'tax_amount': '0',
        'total': '100.00',
        'payment_mode': 'cash',
        'status': 'finalized',
        'created_by_user_id': 'u',
        'created_at': '2026-12-23T10:00:00Z',
        'items': [],
        ...extra,
      };

  group('Bill: order no and void reason', () {
    test('a held order carries its order no', () {
      final b = Bill.fromJson(billJson(
          {'bill_number': 'DRAFT-3fa9c01b', 'status': 'draft', 'order_no': 12}));
      expect(b.orderNo, 12);
      expect(b.hasBillNumber, isFalse);
    });

    test('a settled bill has a real number; older backends send no order no',
        () {
      final b = Bill.fromJson(billJson());
      expect(b.orderNo, isNull);
      expect(b.hasBillNumber, isTrue);
    });

    test('order_no may arrive as a double from the driver', () {
      expect(Bill.fromJson(billJson({'order_no': 4.0})).orderNo, 4);
    });

    test('a voided bill keeps why', () {
      final b = Bill.fromJson(
          billJson({'status': 'voided', 'void_reason': 'Duplicate bill'}));
      expect(b.voidReason, 'Duplicate bill');
      expect(Bill.fromJson(billJson()).voidReason, isNull);
    });
  });

  group('Customer: loyalty and profile', () {
    Map<String, dynamic> custJson([Map<String, dynamic> extra = const {}]) => {
          'id': 'c1',
          'name': 'Asha',
          'phone': '9876543210',
          'opted_out': false,
          'bill_count': 3,
          'total_spend': '450.50',
          ...extra,
        };

    test('points, dates (calendar day only) and notes parse', () {
      final c = Customer.fromJson(custJson({
        'points': 120,
        'birthday': '2000-05-12T00:00:00.000Z',
        'anniversary': '1998-11-02',
        'notes': 'window seat',
      }));
      expect(c.points, 120);
      expect(c.birthday, '2000-05-12');
      expect(c.anniversary, '1998-11-02');
      expect(c.notes, 'window seat');
    });

    test('missing fields: no points, no profile', () {
      final c = Customer.fromJson(custJson());
      expect(c.points, 0);
      expect(c.birthday, isNull);
      expect(c.anniversary, isNull);
      expect(c.notes, isNull);
    });

    test('tier comes from visits: Regular at 5, VIP at 15', () {
      String? tier(int visits) =>
          Customer.fromJson(custJson({'bill_count': visits})).tier;
      expect(tier(0), isNull);
      expect(tier(4), isNull);
      expect(tier(5), 'Regular');
      expect(tier(14), 'Regular');
      expect(tier(15), 'VIP');
      expect(tier(200), 'VIP');
    });

    test('copyWith keeps the profile while changing points / opt-out', () {
      final c = Customer.fromJson(custJson(
          {'points': 10, 'birthday': '2000-05-12', 'notes': 'n'}));
      final d = c.copyWith(points: 60, optedOut: true);
      expect(d.points, 60);
      expect(d.optedOut, isTrue);
      expect(d.birthday, '2000-05-12');
      expect(d.notes, 'n');
      expect(d.billCount, c.billCount);
    });

    test('withProfile can clear a field (copyWith cannot)', () {
      final c = Customer.fromJson(custJson({
        'points': 10,
        'birthday': '2000-05-12',
        'anniversary': '2000-11-02',
        'notes': 'n',
      }));
      final d = c.withProfile(birthday: null, anniversary: '2000-12-01');
      expect(d.birthday, isNull);
      expect(d.anniversary, '2000-12-01');
      expect(d.notes, isNull);
      // Everything else is untouched.
      expect(d.points, 10);
      expect(d.phone, c.phone);
      expect(d.totalSpend, c.totalSpend);
    });
  });

  group('OnlineOrder.billRef', () {
    OnlineOrder order(Map<String, dynamic> extra) => OnlineOrder.fromJson({
          'id': 'o1',
          'order_number': 'ORD-0001',
          'customer_phone': '9876543210',
          'created_at': '2026-12-23T10:00:00Z',
          ...extra,
        });

    test('an accepted, unsettled order goes by its order no', () {
      final o = order({
        'bill_number': 'DRAFT-3fa9c01b',
        'order_no': 3,
        'bill_status': 'draft',
      });
      expect(o.billOrderNo, 3);
      expect(o.billRef, '#3');
    });

    test('once settled it goes by its bill number', () {
      final o = order({
        'bill_number': 'INV-0042',
        'order_no': 3,
        'bill_status': 'finalized',
      });
      expect(o.billRef, 'INV-0042');
    });

    test('a draft from an older backend (no order no) shows its bill number',
        () {
      final o = order({'bill_number': 'INV-0042', 'bill_status': 'draft'});
      expect(o.billRef, 'INV-0042');
    });

    test('not accepted yet: nothing to show', () {
      expect(order({}).billRef, isNull);
    });
  });
}
