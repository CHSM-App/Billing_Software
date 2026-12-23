import 'package:flutter/material.dart' show TextAlign;
import 'package:flutter_test/flutter_test.dart';
import 'package:Vittam/services/kitchen_ticket.dart';
import 'package:Vittam/services/raster_lab.dart';

/// One entry as `GET /api/kitchen/orders` returns it.
Map<String, dynamic> _order({
  Object? table = '5',
  Object? customer,
  List<Map<String, dynamic>>? items,
}) =>
    {
      'id': 'abc',
      'bill_number': 'INV-0026',
      'table_number': table,
      'customer_name': customer,
      'created_at': '2026-09-08T10:01:00.000Z',
      'items': items ??
          [
            {'item_name': 'Cream of Mushroom Soup', 'quantity': 2},
            {'item_name': 'Butter Naan', 'quantity': 4},
          ],
    };

/// Every cell's text, flattened — for "does the slip say X anywhere" checks.
String _text(List<ReceiptRow> rows) =>
    rows.expand((r) => r.cells).map((c) => c.text).join('\n');

/// The rows of the Item | Qty table that carry a dish — not its header or a
/// diner's name. cells.first = name, cells.last = count.
List<ReceiptRow> _dishRows(List<ReceiptRow> rows) => rows
    .where((r) =>
        r.verticalRules &&
        r.cells.length == 2 &&
        r.cells.last.text.isNotEmpty &&
        r.cells.first.text != 'Item')
    .toList();

/// The order details: the full-width "Label: value" lines above the table.
String _details(List<ReceiptRow> rows) => rows
    .where((r) => !r.isRule && !r.isCenter && r.cells.length == 1)
    .map((r) => r.cells.single.text)
    .join('\n');

void main() {
  group('KitchenTicket', () {
    test('every multi-column row fills exactly the paper width', () {
      // The bug this guards: cells whose fractions do not sum to 1 leave the
      // renderer short of width, which is how a slip ends up re-wrapped and
      // unreadable.
      for (final r in _order()
          .let(KitchenTicket.build)
          .where((r) => !r.isRule && !r.isCenter)) {
        final sum = r.cells.fold<double>(0, (s, c) => s + c.widthFraction);
        expect(sum, closeTo(1.0, 0.0001), reason: 'row does not fill the roll');
      }
    });

    test('only the dishes are a ruled table: Item | Qty', () {
      final rows = KitchenTicket.build(
          {..._order(), 'kot_no': 41, 'order_no': 12, 'sent_by': 'Ramesh'});
      final header = rows.firstWhere(
          (r) => r.verticalRules && r.cells.first.text == 'Item');
      expect(header.cells.last.text, 'Qty');
      // Everything ruled is the item table: header + the two dishes.
      expect(rows.where((r) => r.verticalRules).length, 3);
      final dishes = _dishRows(rows);
      expect(dishes.first.cells.first.text, 'Cream of Mushroom Soup');
      expect(dishes.first.cells.last.text, '2');
      expect(dishes.first.cells.last.align, TextAlign.center);
    });

    test('the destination is the largest thing on the slip', () {
      final rows = KitchenTicket.build(_order());
      final destination =
          rows.firstWhere((r) => r.cells.any((c) => c.text == 'TABLE 5'));
      final biggest =
          rows.map((r) => r.size).reduce((a, b) => a > b ? a : b);
      expect(destination.size, biggest);
      expect(destination.bold, isTrue);
    });

    test('dishes are set larger than the administrative lines', () {
      final rows = KitchenTicket.build(
          {..._order(), 'order_type': 'dine_in', 'sent_by': 'Ramesh'});
      final dish = _dishRows(rows).first;
      final who =
          rows.firstWhere((r) => r.cells.any((c) => c.text.contains('Ramesh')));
      expect(dish.size, greaterThan(who.size));
      expect(dish.bold, isTrue);
    });

    test('the kind is a bold boxed heading on top: NEW ORDER / + ADD-ON / CANCEL', () {
      for (final (kind, label) in [
        ('new', 'NEW ORDER'),
        ('addon', '+ ADD-ON'),
        ('cancel', 'CANCEL'),
      ]) {
        final first = KitchenTicket.build({..._order(), 'kind': kind}).first;
        expect(first.boxed, isTrue, reason: kind);
        expect(first.bold, isTrue, reason: kind);
        expect(first.cells.single.text, label);
      }
    });

    test('an add-on names its round and marks every dish +', () {
      final rows = KitchenTicket.build(
          {..._order(), 'kot_no': 42, 'kind': 'addon', 'round': 2});
      expect(rows.first.cells.single.text, '+ ADD-ON  (ROUND 2)');
      expect(_dishRows(rows).map((r) => r.cells.last.text), ['+2', '+4']);
    });

    test('which order: "Label: value" lines, like a bill', () {
      final d = _details(KitchenTicket.build(
          {..._order(), 'kot_no': 41, 'kind': 'new', 'order_no': 12}));
      expect(d, contains('KOT No: 41'));
      expect(d, contains('Order: 12'));
    });

    test('an add-on or cancel names the slip it follows; a new one does not', () {
      final o = {..._order(), 'prev_kot_no': 41};
      expect(_details(KitchenTicket.build({...o, 'kind': 'addon'})),
          contains('Earlier KOT: 41'));
      expect(_details(KitchenTicket.build({...o, 'kind': 'new'})),
          isNot(contains('Earlier')));
    });

    test('a new order counts its plates under the table, like a bill total', () {
      final total = KitchenTicket.build(_order()).firstWhere(
          (r) => r.cells.isNotEmpty && r.cells.first.text == 'Total Items:');
      expect(total.cells.last.text, '6');
      expect(total.verticalRules, isFalse);
    });

    test('never prints the bill number — the KOT number replaces it', () {
      expect(_text(KitchenTicket.build(_order())), isNot(contains('INV-0026')));
    });

    test('says what kind of order and who sent it', () {
      final d = _details(KitchenTicket.build(
          {..._order(), 'order_type': 'dine_in', 'sent_by': 'Ramesh'}));
      expect(d, contains('Type: Dine-in'));
      expect(d, contains('By: Ramesh'));
      // No staff name on a dine-in order: the diner ordered from the QR.
      expect(_details(KitchenTicket.build({..._order(), 'order_type': 'dine_in'})),
          contains('By: QR order'));
    });

    test('a cancel slip: banner, minus counts, the reason, nothing to cook', () {
      final rows = KitchenTicket.build({
        ..._order(items: [
          {'item_name': 'Sweet Lassi', 'quantity': -1}
        ]),
        'kot_no': 43,
        'kind': 'cancel',
        'reason': 'Guest cancelled',
        'notes': 'No onions',
      });
      final t = _text(rows);
      expect(rows.first.cells.single.text, 'CANCEL');
      expect(_dishRows(rows).single.cells.last.text, '-1');
      expect(t, contains('Reason: Guest cancelled'));
      expect(t, contains('DO NOT PREPARE'));
      expect(t, isNot(contains('No onions')));
    });

    test('the order note prints on the first slip, not on an add-on', () {
      final note = {..._order(), 'notes': 'No onions'};
      expect(_text(KitchenTicket.build({...note, 'kind': 'new'})),
          contains('No onions'));
      expect(_text(KitchenTicket.build({...note, 'kind': 'addon'})),
          isNot(contains('No onions')));
    });

    test('a slip staff asked for again says REPRINT', () {
      expect(
          _text(KitchenTicket.build(
              {..._order(), 'reprinted_at': '2026-09-08T10:05:00.000Z'})),
          contains('(REPRINT)'));
    });

    test('never prints money', () {
      // A cook prices nothing, and a ticket with totals gets handed over as a
      // bill. Guards against someone later reusing the receipt row builder.
      final t = _text(KitchenTicket.build(_order()));
      expect(t, isNot(contains('₹')));
      expect(t, isNot(contains('Rs')));
      expect(t, isNot(contains('Subtotal')));
      expect(t, isNot(contains('Grand Total')));
    });

    test('says where the food goes — table, else customer, else parcel', () {
      expect(_text(KitchenTicket.build(_order())), contains('TABLE 5'));

      final takeaway =
          _text(KitchenTicket.build(_order(table: null, customer: 'Rahul')));
      expect(takeaway, contains('RAHUL'));
      expect(takeaway, isNot(contains('TABLE')));

      expect(_text(KitchenTicket.build(_order(table: null))),
          contains('PARCEL'));
    });

    test('a held order goes by its Order no., never its DRAFT- placeholder', () {
      final held = _text(KitchenTicket.build({
        ..._order(),
        'bill_number': 'DRAFT-3fa9c01b-2e4d',
        'order_no': 12,
      }));
      expect(_details(KitchenTicket.build({
        ..._order(),
        'bill_number': 'DRAFT-3fa9c01b-2e4d',
        'order_no': 12,
      })), contains('Order: 12'));
      expect(held, isNot(contains('DRAFT-')));

      final noOrderNo = _text(KitchenTicket.build(
          {..._order(), 'bill_number': 'DRAFT-3fa9c01b-2e4d'}));
      expect(noOrderNo, isNot(contains('DRAFT-')));
    });

    test('a long dish name is passed through whole, for the cell to wrap', () {
      // Nothing may be truncated — a kitchen cannot cook "Paneer Butter Mas…".
      const long = 'Paneer Butter Masala With Extra Gravy';
      final dishes = _dishRows(
          KitchenTicket.build(_order(items: [
        {'item_name': long, 'quantity': 1}
      ])));
      expect(dishes.single.cells.first.text, long);
    });

    test('shows quantities as counts, keeping fractions for weighed items', () {
      final t = _text(KitchenTicket.build(_order(items: [
        {'item_name': 'Mutton', 'quantity': 1.5},
        {'item_name': 'Roti', 'quantity': 3.0},
      ])));
      final counts = _dishRows(KitchenTicket.build(_order(items: [
        {'item_name': 'Mutton', 'quantity': 1.5},
        {'item_name': 'Roti', 'quantity': 3.0},
      ]))).map((r) => r.cells.last.text);
      expect(counts, ['1.5', '3']); // not "3.0"
      expect(t, contains('Mutton'));
    });

    test('attributes a self-ordered dish to the diner', () {
      final t = _text(KitchenTicket.build(_order(items: [
        {'item_name': 'Cold Coffee', 'quantity': 1, 'diner_name': 'Priya'}
      ])));
      expect(t, contains('Priya'));
    });

    test('one diner ordering several dishes is named once, not per line', () {
      final t = _text(KitchenTicket.build(_order(items: [
        {'item_name': 'Chicken Handi', 'quantity': 3, 'diner_name': 'Sagar'},
        {'item_name': 'Butter Chicken', 'quantity': 4, 'diner_name': 'Sagar'},
        {'item_name': 'Butter Naan', 'quantity': 6, 'diner_name': 'Sagar'},
      ])));
      expect('Sagar'.allMatches(t).length, 1);
      // Named above the dishes, not hung off the first one.
      expect(t, isNot(contains('- Sagar')));
    });

    test('a table split between diners still attributes every run', () {
      final t = _text(KitchenTicket.build(_order(items: [
        {'item_name': 'Cold Coffee', 'quantity': 1, 'diner_name': 'Priya'},
        {'item_name': 'Butter Naan', 'quantity': 2, 'diner_name': 'Priya'},
        {'item_name': 'Chicken Handi', 'quantity': 1, 'diner_name': 'Sagar'},
      ])));
      // Once each: Priya heads her run, Sagar heads his.
      expect('- Priya'.allMatches(t).length, 1);
      expect('- Sagar'.allMatches(t).length, 1);
    });

    test('a counter order with no diner names prints no attribution', () {
      final t = _text(KitchenTicket.build(_order()));
      expect(t, isNot(contains('- ')));
    });

    test('marks a reprint so a duplicate slip is not cooked twice', () {
      expect(_text(KitchenTicket.build(_order())), isNot(contains('REPRINT')));
      expect(_text(KitchenTicket.build(_order(), reprint: true)),
          contains('(REPRINT)'));
    });

    test('an order with no or malformed items still prints a usable slip', () {
      expect(_text(KitchenTicket.build(_order(items: []))),
          allOf(contains('NEW ORDER'), contains('TABLE 5')));
      // A missing items key must not throw — a ticket that throws never prints.
      expect(() => KitchenTicket.build({'table_number': '2'}), returnsNormally);
    });
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
