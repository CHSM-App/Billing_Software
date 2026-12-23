import 'package:Vittam/models/models.dart';
import 'package:Vittam/screens/credit_customer_bills_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/api_harness.dart';

/// Credit tab → a customer → Mark paid: ONE amount received, cleared over the
/// unpaid bills oldest first, each bill's share and status shown, and the
/// shares sent as per-bill payments with when they were paid.
void main() {
  setUpApiHarness();

  const phone = '9876543210';
  Map<String, dynamic> bill(String id, String no, String at, double total) => {
        'id': id, 'business_id': 'biz', 'bill_number': no,
        'subtotal': total, 'tax_amount': 0, 'total': total,
        'payment_mode': 'credit', 'status': 'finalized',
        'payment_status': 'unpaid', 'customer_phone': phone,
        'created_by_user_id': 'u', 'created_at': at, 'items': [],
      };
  // Newest first, as the server lists them.
  final bills = [
    bill('c', 'INV-0003', '2026-12-03T10:00:00Z', 300),
    bill('a', 'INV-0001', '2026-12-01T10:00:00Z', 100),
    bill('b', 'INV-0002', '2026-12-02T10:00:00Z', 200),
  ];

  Future<void> openSheet(WidgetTester tester, FakeApi api) async {
    api.on('GET', '/credit/customers/$phone/bills', bills);
    api.on('POST', '/credit/settle', {'success': true});
    api.on('GET', '/credit/customers', []);
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(Navigator(
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => CreditCustomerBillsScreen(
            customer: CreditCustomer(
                customerName: 'Asha',
                customerPhone: phone,
                unpaidCount: 3,
                outstanding: 600)),
      ),
    )));
    await settleIo(tester);
    await tester.tap(find.text('Mark paid'));
    await settleIo(tester);
    expect(find.text('Amount received'), findsOneWidget);
  }

  Finder amountField() => find.widgetWithText(TextField, 'Amount received');

  Future<void> enter(WidgetTester tester, String v) async {
    await tester.enterText(amountField(), v);
    await settleIo(tester);
  }

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(BottomSheet), matching: f);

  /// The share shown on [billNo]'s row of the sheet (not the page behind it,
  /// whose rows show the same bills with what they owe).
  Finder rowText(String billNo, String text) => find.descendant(
      of: find
          .ancestor(of: inSheet(find.text(billNo)), matching: find.byType(Row))
          .first,
      matching: find.text(text));

  ButtonStyleButton button(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(find.ancestor(
          of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()).first);

  apiScenarios('credit settlement sheet', {
    'starts at the whole due, every bill paid in full': (tester, api) async {
      await openSheet(tester, api);
      final field = tester.widget<TextField>(amountField());
      expect(field.controller!.text, '600.00');
      expect(inSheet(find.text('Full')), findsNWidgets(3));
    },
    'a part payment clears the oldest first, the newest in part':
        (tester, api) async {
      await openSheet(tester, api);
      await enter(tester, '450');
      expect(rowText('INV-0001', '₹100.00'), findsOneWidget);
      expect(rowText('INV-0002', '₹200.00'), findsOneWidget);
      expect(rowText('INV-0003', '₹150.00'), findsOneWidget);
      expect(inSheet(find.text('Full')), findsNWidgets(2));
      expect(find.text('Partial · ₹150.00 left'), findsOneWidget);
    },
    'a small payment leaves the newer bills not paid': (tester, api) async {
      await openSheet(tester, api);
      await enter(tester, '50');
      expect(find.text('Partial · ₹50.00 left'), findsOneWidget);
      expect(inSheet(find.text('Not paid')), findsNWidgets(2));
    },
    'more than is owed is refused before anything is sent':
        (tester, api) async {
      await openSheet(tester, api);
      await enter(tester, '600.01');
      expect(find.text('Max ₹600.00'), findsOneWidget);
      expect(button(tester, 'Print').onPressed, isNull);
      expect(api.calls('POST', '/credit/settle'), isEmpty);
    },
    'confirming sends each reached bill its share, with when it was paid':
        (tester, api) async {
      await openSheet(tester, api);
      await enter(tester, '250');
      final before = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
      await tester.tap(find.text('Print'));
      await settleIo(tester);
      final body = FakeApi.json(api.calls('POST', '/credit/settle').single);
      expect(body['payment_mode'], 'cash');
      final payments = (body['payments'] as List).cast<Map<String, dynamic>>();
      // Oldest first; the newest bill is not reached, so it is not sent.
      expect(payments.map((p) => [p['bill_id'], p['amount']]), [
        ['a', 100.0],
        ['b', 150.0],
      ]);
      for (final p in payments) {
        final at = DateTime.parse(p['paid_at'] as String);
        expect(at.isUtc, isTrue);
        expect(at.isAfter(before), isTrue); // defaults to now
      }
      // Paid: the sheet and the customer's page both close.
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(CreditCustomerBillsScreen), findsNothing);
    },
  });
}
