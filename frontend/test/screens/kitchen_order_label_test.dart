import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/screens/kitchen_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What each order card on the Kitchen screen is called. A held order has no
/// bill number yet (a 'DRAFT-…' placeholder until settled), so it goes by its
/// Order no. — the placeholder is never shown.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  String label(Map<String, dynamic> o) =>
      KitchenScreen.orderLabel(en, {'bill_number': 'DRAFT-3fa9c01b', ...o});

  test('a table order: its table, even with a name and an order no', () {
    expect(label({'table_number': '5', 'customer_name': 'Asha', 'order_no': 12}),
        'Table 5');
  });

  test("no table: the customer's name", () {
    expect(label({'customer_name': 'Asha', 'order_no': 12}), 'Asha');
  });

  test('no table, no name: the order no — never the DRAFT placeholder', () {
    expect(label({'order_no': 12}), 'Order #12');
  });

  test('an empty name falls through to the order no', () {
    expect(label({'customer_name': '', 'order_no': 7}), 'Order #7');
  });

  test('an older draft with no order no reads "Parcel"', () {
    expect(label({}), 'Parcel');
  });

  test('a real bill number is shown as it is', () {
    expect(label({'bill_number': 'INV-0042'}), 'INV-0042');
  });

  test('Marathi uses its own words', () {
    final mr = lookupAppLocalizations(const Locale('mr'));
    expect(KitchenScreen.orderLabel(mr, {'order_no': 3}), mr.openOrdersOrderNo('3'));
    expect(KitchenScreen.orderLabel(mr, {'bill_number': 'DRAFT-x'}), mr.reportsParcel);
  });
}
