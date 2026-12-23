import 'package:Vittam/models/models.dart';
import 'package:Vittam/screens/history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/api_harness.dart';

/// History → a bill → Void asks why (a preset or a typed reason), sends it to
/// the server, and a voided bill shows it.
void main() {
  setUpApiHarness();

  Bill bill({String status = 'finalized', String? voidReason}) => Bill(
        id: 'b1',
        businessId: 'biz',
        billNumber: 'INV-0007',
        subtotal: 100,
        taxAmount: 0,
        total: 100,
        paymentMode: 'cash',
        status: status,
        voidReason: voidReason,
        createdByUserId: 'u',
        createdAt: DateTime(2026, 12, 23, 10),
        items: [
          BillItem(
              id: 'l1', billId: 'b1', itemId: 'i1', itemName: 'Thali',
              quantity: 1, unitPrice: 100, lineTotal: 100),
        ],
      );

  var changed = 0;

  Future<void> open(WidgetTester tester,
      {Bill? b, String role = 'owner'}) async {
    changed = 0;
    await tester.pumpWidget(testApp(Scaffold(
      body: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showDialog<void>(
            context: ctx,
            builder: (_) => BillDetailDialog(
              bill: b ?? bill(),
              userRole: role,
              businessName: 'Sai Cafe',
              onChanged: () => changed++,
            ),
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await settleIo(tester);
  }

  /// The Void button inside the reason dialog (not the bill dialog's).
  Finder confirm() => find.descendant(
      of: find.widgetWithText(AlertDialog, 'Void Bill'),
      matching: find.widgetWithText(TextButton, 'Void'));

  Future<void> startVoid(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(TextButton, 'Void').first);
    await settleIo(tester);
    expect(find.text('Void bill INV-0007? This cannot be undone.'),
        findsOneWidget);
  }

  apiScenarios('void reason', {
    'Void stays disabled until a reason is picked or typed':
        (tester, api) async {
      await open(tester);
      await startVoid(tester);
      expect(tester.widget<TextButton>(confirm()).onPressed, isNull);
      await tester.tap(find.text('Wrong price / discount'));
      await settleIo(tester);
      expect(tester.widget<TextButton>(confirm()).onPressed, isNotNull);
    },
    'a preset reason is sent and the list reloads': (tester, api) async {
      api.on('DELETE', '/bills/b1', {'success': true});
      await open(tester);
      await startVoid(tester);
      await tester.tap(find.text('Duplicate bill'));
      await settleIo(tester);
      await tester.tap(confirm());
      await settleIo(tester);
      final del = api.calls('DELETE', '/bills/b1').single;
      expect(del.url.queryParameters, {'reason': 'Duplicate bill'});
      expect(changed, 1);
      expect(find.byType(BillDetailDialog), findsNothing); // closed
    },
    'a typed reason wins over the picked chip': (tester, api) async {
      api.on('DELETE', '/bills/b1', {'success': true});
      await open(tester);
      await startVoid(tester);
      await tester.tap(find.text('Duplicate bill'));
      await settleIo(tester);
      await tester.enterText(find.byType(TextField), '  Test bill by trainee ');
      await settleIo(tester);
      // Typing un-picks the chip.
      final chip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'Duplicate bill'));
      expect(chip.selected, isFalse);
      await tester.tap(confirm());
      await settleIo(tester);
      expect(api.calls('DELETE', '/bills/b1').single.url.queryParameters,
          {'reason': 'Test bill by trainee'});
    },
    'Cancel voids nothing': (tester, api) async {
      await open(tester);
      await startVoid(tester);
      await tester.tap(find.text('Customer cancelled'));
      await tester.tap(find.text('Cancel'));
      await settleIo(tester);
      expect(api.requests.where((r) => r.method == 'DELETE'), isEmpty);
      expect(changed, 0);
      expect(find.byType(BillDetailDialog), findsOneWidget);
    },
    'a refused void shows an error and keeps the bill open':
        (tester, api) async {
      api.on('DELETE', '/bills/b1', {'error': 'Bill is already voided'},
          status: 409);
      await open(tester);
      await startVoid(tester);
      await tester.tap(find.text('Duplicate bill'));
      await settleIo(tester);
      await tester.tap(confirm());
      await settleIo(tester);
      expect(changed, 0);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byType(BillDetailDialog), findsOneWidget);
    },
    'only the owner can void': (tester, api) async {
      await open(tester, role: 'cashier');
      expect(find.widgetWithText(TextButton, 'Void'), findsNothing);
    },
    'a voided bill shows why, and offers no second void': (tester, api) async {
      await open(tester,
          b: bill(status: 'voided', voidReason: 'Wrong payment mode'));
      expect(find.text('Void reason: Wrong payment mode'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Void'), findsNothing);
    },
    'a bill voided before reasons were asked shows none': (tester, api) async {
      await open(tester, b: bill(status: 'voided'));
      expect(find.textContaining('Void reason:'), findsNothing);
    },
    // A held order cancelled before it was paid never got a bill number: it
    // is shown by its Order no., never by the DRAFT- placeholder.
    'a cancelled held order goes by its Order no.': (tester, api) async {
      final b = bill(status: 'voided');
      await open(tester,
          b: Bill.fromJson({
            ...b.toSnapshotJson(),
            'business_id': 'biz',
            'bill_number': 'DRAFT-3fa9c01b-2e4d',
            'order_no': 12,
            'status': 'voided',
            'created_by_user_id': 'u',
            'created_at': b.createdAt.toIso8601String(),
          }));
      expect(find.text('Order #12'), findsOneWidget);
      expect(find.text('Order cancelled'), findsOneWidget);
      expect(find.textContaining('DRAFT-'), findsNothing);
    },
    'a paid bill voided later still reads Voided': (tester, api) async {
      final b = bill(status: 'voided');
      await open(tester,
          b: Bill.fromJson({
            ...b.toSnapshotJson(),
            'business_id': 'biz',
            'status': 'voided',
            'created_by_user_id': 'u',
            'created_at': b.createdAt.toIso8601String(),
            'finalized_at': b.createdAt.toIso8601String(),
          }));
      expect(find.text('INV-0007'), findsOneWidget);
      expect(find.text('Voided'), findsOneWidget);
    },
  });
}
