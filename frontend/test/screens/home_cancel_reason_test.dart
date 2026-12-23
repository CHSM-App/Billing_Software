import 'package:Vittam/models/models.dart';
import 'package:Vittam/providers/cart_provider.dart';
import 'package:Vittam/providers/connectivity_provider.dart';
import 'package:Vittam/providers/items_provider.dart';
import 'package:Vittam/providers/open_drafts_provider.dart';
import 'package:Vittam/providers/session_provider.dart';
import 'package:Vittam/providers/tables_provider.dart';
import 'package:Vittam/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/api_harness.dart';

/// Holding a restaurant order after taking off dishes the kitchen already has
/// asks why; the reason goes to the server and prints on the cancel KOT.
void main() {
  setUpApiHarness();

  final dosa = Item(
      id: 'it0', businessId: 'b', name: 'Masala Dosa', price: 60, isActive: true);
  final tea = Item(
      id: 'it1', businessId: 'b', name: 'Tea', price: 15, isActive: true);

  /// A held order the kitchen already has: 2 x Masala Dosa.
  Bill held() => Bill(
        id: 'd1',
        businessId: 'b',
        billNumber: 'DRAFT-1',
        orderNo: 4,
        subtotal: 120,
        taxAmount: 0,
        total: 120,
        paymentMode: 'cash',
        status: 'draft',
        createdByUserId: 'u',
        createdAt: DateTime(2026, 12, 23),
        items: [
          BillItem(
              id: 'l0', billId: 'd1', itemId: 'it0', itemName: 'Masala Dosa',
              quantity: 2, unitPrice: 60, lineTotal: 120),
        ],
      );

  late ProviderContainer container;

  Future<void> open(WidgetTester tester, FakeApi api,
      {String type = 'restaurant_with_tables'}) async {
    api.on('PUT', '/bills/d1/update-items', held().toJsonForTest());
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(
      HomeScreen(
          activeBillId: 'd1',
          openCart: true,
          activeBillFuture: Future.value(held())),
      overrides: [
        itemsProvider.overrideWith(() => _Items([dosa, tea])),
        businessNameProvider.overrideWithValue('Sai Cafe'),
        businessTypeProvider.overrideWithValue(type),
        userRoleProvider.overrideWithValue('owner'),
        tablesProvider.overrideWith(() => _Tables()),
        connectivityProvider.overrideWith(() => _Online()),
        openDraftsProvider.overrideWith(() => _Drafts()),
      ],
    ));
    await settleIo(tester);
    container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    expect(find.byType(BottomSheet), findsOneWidget);
  }

  void setDosa(double qty) => container
      .read(cartProvider.notifier)
      .setQty(CartNotifier.keyFor('it0', null), qty);

  Future<void> hold(WidgetTester tester) async {
    final btn = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byIcon(Icons.pause_circle_outline));
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await settleIo(tester);
  }

  Finder save() => find.widgetWithText(FilledButton, 'Cancel & save');
  Map<String, dynamic> sent(FakeApi api) =>
      FakeApi.json(api.calls('PUT', '/bills/d1/update-items').single);

  apiScenarios('cancel reason', {
    'taking off a sent dish asks why, naming what goes': (tester, api) async {
      await open(tester, api);
      setDosa(1);
      await settleIo(tester);
      await hold(tester);
      expect(find.text('Why is it cancelled?'), findsOneWidget);
      expect(find.textContaining('1 x Masala Dosa'), findsOneWidget);
      // Nothing is saved until a reason is chosen.
      expect(tester.widget<FilledButton>(save()).onPressed, isNull);
      expect(api.calls('PUT', '/bills/d1/update-items'), isEmpty);
    },
    'a preset reason goes on the cancel KOT': (tester, api) async {
      await open(tester, api);
      setDosa(1);
      await settleIo(tester);
      await hold(tester);
      await tester.tap(find.text('Out of stock'));
      await settleIo(tester);
      await tester.tap(save());
      await settleIo(tester);
      final body = sent(api);
      expect(body['send_kot'], isTrue);
      expect(body['cancel_reason'], 'Out of stock');
      expect((body['items'] as List).single['quantity'], 1);
    },
    '"Other" needs a typed reason, which is sent trimmed': (tester, api) async {
      await open(tester, api);
      setDosa(1);
      await settleIo(tester);
      await hold(tester);
      await tester.tap(find.text('Other'));
      await settleIo(tester);
      expect(tester.widget<FilledButton>(save()).onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, '  Guest left early ');
      await settleIo(tester);
      await tester.tap(save());
      await settleIo(tester);
      expect(sent(api)['cancel_reason'], 'Guest left early');
    },
    'Cancel saves nothing and keeps the cart': (tester, api) async {
      await open(tester, api);
      setDosa(1);
      await settleIo(tester);
      await hold(tester);
      await tester.tap(find.text('Cancel'));
      await settleIo(tester);
      expect(api.calls('PUT', '/bills/d1/update-items'), isEmpty);
      expect(container.read(cartProvider).single.quantity, 1);
    },
    'only adding dishes: no question, no cancel reason': (tester, api) async {
      await open(tester, api);
      container.read(cartProvider.notifier).addItem(tea);
      await settleIo(tester);
      await hold(tester);
      expect(find.text('Why is it cancelled?'), findsNothing);
      final body = sent(api);
      expect(body['send_kot'], isTrue);
      expect(body.containsKey('cancel_reason'), isFalse);
    },
    'a shop has no kitchen: no question, no KOT': (tester, api) async {
      await open(tester, api, type: 'retail');
      setDosa(1);
      await settleIo(tester);
      await hold(tester);
      expect(find.text('Why is it cancelled?'), findsNothing);
      final body = sent(api);
      expect(body.containsKey('send_kot'), isFalse);
      expect(body.containsKey('cancel_reason'), isFalse);
    },
  });
}

extension on Bill {
  /// The server's answer to update-items: the bill as it now stands.
  Map<String, dynamic> toJsonForTest() => {
        'id': id, 'business_id': businessId, 'bill_number': billNumber,
        'order_no': orderNo, 'subtotal': subtotal, 'tax_amount': taxAmount,
        'total': total, 'payment_mode': paymentMode, 'status': status,
        'created_by_user_id': createdByUserId,
        'created_at': createdAt.toIso8601String(), 'items': [],
      };
}

class _Items extends ItemsNotifier {
  _Items(this.items);
  final List<Item> items;
  @override
  Future<List<Item>> build() async => items;
}

class _Tables extends TablesNotifier {
  @override
  Future<List<TableModel>> build() async => [];
  @override
  Future<void> refreshSilently() async {}
}

class _Drafts extends OpenDraftsNotifier {
  @override
  Future<List<Bill>> build() async => [];
  @override
  Future<void> refreshSilently() async {}
}

class _Online extends ConnectivityNotifier {
  @override
  bool build() => true;
}
