import 'package:Vittam/providers/session_provider.dart';
import 'package:Vittam/screens/customer_statement_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/api_harness.dart';

/// The customer (party) statement: opening balance, each bill / payment /
/// return with its running balance, and the closing balance, for one phone.
void main() {
  setUpApiHarness();

  const phone = '9876543210';
  final statement = {
    'opening': 100, 'closing': 350, 'total_debit': 750, 'total_credit': 500,
    'rows': [
      {'date': '2026-12-02T10:00:00Z', 'kind': 'bill', 'ref': 'INV-1',
        'mode': 'cash', 'debit': 300, 'credit': 300, 'balance': 100},
      {'date': '2026-12-03T10:00:00Z', 'kind': 'bill', 'ref': 'INV-2',
        'mode': 'credit', 'debit': 450, 'credit': 0, 'balance': 550},
      {'date': '2026-12-05T10:00:00Z', 'kind': 'payment', 'ref': 'INV-2',
        'mode': 'upi', 'debit': 0, 'credit': 200, 'balance': 350},
    ],
  };

  Future<void> open(WidgetTester tester, FakeApi api, {String? name}) async {
    api.on('GET', '/credit/customers/$phone/statement', statement);
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(
        CustomerStatementScreen(phone: phone, name: name),
        overrides: [businessNameProvider.overrideWithValue('Sai Cafe')]));
    await settleIo(tester);
  }

  apiScenarios('customer statement', {
    "asks for this phone's statement for this month": (tester, api) async {
      await open(tester, api, name: 'Asha');
      final get = api.calls('GET', '/credit/customers/$phone/statement').single;
      final now = DateTime.now();
      final first = DateTime(now.year, now.month, 1);
      String iso(DateTime d) =>
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      expect(get.url.queryParameters['from'], iso(first));
      expect(DateTime.parse(get.url.queryParameters['to']!).month, now.month);
    },
    'opening, every entry, then closing': (tester, api) async {
      await open(tester, api, name: 'Asha');
      expect(find.text('Opening balance'), findsOneWidget);
      expect(find.text('Bill INV-1 · Cash'), findsOneWidget);
      expect(find.text('Bill INV-2 · Credit'), findsOneWidget);
      expect(find.text('Payment · Upi · INV-2'), findsOneWidget);
      expect(find.text('Closing balance'), findsOneWidget);
    },
    'names the customer with the phone, or the phone alone':
        (tester, api) async {
      await open(tester, api, name: 'Asha');
      expect(find.textContaining('Asha ($phone)'), findsOneWidget);
      await open(tester, api, name: '  ');
      expect(find.textContaining('Asha'), findsNothing);
      expect(find.textContaining(phone), findsWidgets);
    },
    'search narrows the entries, never the balances': (tester, api) async {
      await open(tester, api);
      await tester.tap(find.byTooltip('Search bill or payment'));
      await settleIo(tester);
      await tester.enterText(find.byType(TextField).first, 'payment');
      await settleIo(tester);
      expect(find.text('Payment · Upi · INV-2'), findsOneWidget);
      expect(find.text('Bill INV-1 · Cash'), findsNothing);
      expect(find.text('Opening balance'), findsOneWidget);
      expect(find.text('Closing balance'), findsOneWidget);
    },
  });
}
