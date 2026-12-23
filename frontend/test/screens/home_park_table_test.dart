import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:Vittam/api.dart' show baseUrl;
import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/models/models.dart';
import 'package:Vittam/providers/cart_provider.dart';
import 'package:Vittam/providers/connectivity_provider.dart';
import 'package:Vittam/providers/items_provider.dart';
import 'package:Vittam/providers/open_drafts_provider.dart';
import 'package:Vittam/providers/session_provider.dart';
import 'package:Vittam/providers/tables_provider.dart';
import 'package:Vittam/screens/home_screen.dart';
import 'package:Vittam/storage.dart';
import 'package:Vittam/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Billing tab, restaurant with tables: a new order parked with a table picked
/// in the cart goes onto THAT table; parked without one it stays an open order.
/// Afterwards the next order starts as an open order again.
///
/// One testWidgets on purpose: SecureStore chains every call onto one future
/// owned by the fake-async zone of the test that made it, so a second
/// testWidgets that reaches the API would wait forever.
void main() {
  final tmp = Directory.systemTemp.createTempSync('home_park_table_test');
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    // Warm SecureStore up here, in a real zone: its one-time file check is
    // real I/O, and the future it chains calls onto must not belong to the
    // fake-async zone of the test below.
    await getToken();
  });

  final tables = [
    TableModel(
        id: 't3', businessId: 'b', tableNumber: '3',
        floorX: 0, floorY: 0, status: 'empty'),
  ];

  testWidgets('parking a new order: onto the picked table, or none',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final creates = <Map<String, dynamic>>[];
    final client = MockClient((req) async {
      // google_fonts fetches through the same client: leave those pending,
      // as they are in every other widget test (the fallback font is used).
      if (req.url.host != Uri.parse(baseUrl).host) {
        return Completer<http.Response>().future;
      }
      if (req.method == 'POST' && req.url.path == '/api/bills') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        creates.add(body);
        return http.Response(
            jsonEncode({
              'id': 'new-${creates.length}', 'business_id': 'b',
              'bill_number': 'DRAFT-x', 'order_no': creates.length,
              'table_id': body['table_id'], 'subtotal': 10, 'tax_amount': 0,
              'total': 10, 'payment_mode': 'cash', 'status': 'draft',
              'created_by_user_id': 'u',
              'created_at': '2026-12-23T10:00:00Z', 'items': [],
            }),
            201);
      }
      return http.Response('[]', 200);
    });

    Finder inSheet(Finder f) =>
        find.descendant(of: find.byType(BottomSheet), matching: f);

    await http.runWithClient(() async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          itemsProvider.overrideWith(() => _Items()),
          businessNameProvider.overrideWithValue('Sai Cafe'),
          businessTypeProvider.overrideWithValue('restaurant_with_tables'),
          userRoleProvider.overrideWithValue('owner'),
          tablesProvider.overrideWith(() => _Tables(tables)),
          connectivityProvider.overrideWith(() => _Online()),
          openDraftsProvider.overrideWith(() => _Drafts()),
        ],
        child: MaterialApp(
          theme: buildAppTheme('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ));
      await settle(tester);
      final container =
          ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));

      Future<void> park({String? table}) async {
        container.read(cartProvider.notifier).addItem(_item);
        await settle(tester);
        await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
        await settle(tester);
        if (table != null) {
          await tester.tap(inSheet(find.byWidgetPredicate(
              (w) =>
                  w is DropdownButton<String> &&
                  (w.items ?? const []).any((i) =>
                      i.child is Text && (i.child as Text).data == 'Take away'))));
          await settle(tester);
          await tester.tap(find.text('Table $table').last);
          await settle(tester);
        }
        // Hold (the pause icon) parks the order.
        final hold = inSheet(find.byIcon(Icons.pause_circle_outline));
        await tester.ensureVisible(hold);
        await tester.tap(hold);
        await settle(tester);
        // The sheet is closed by hand here; parking from the root tab keeps
        // the page and clears the cart for the next order.
        if (find.byType(BottomSheet).evaluate().isNotEmpty) {
          await tester.tap(inSheet(find.byIcon(Icons.keyboard_arrow_down_rounded)));
          await settle(tester);
        }
      }

      // 1. Table 3 picked → the draft is created on table 3.
      await park(table: '3');
      expect(creates, hasLength(1));
      expect(creates[0]['table_id'], 't3');
      expect(creates[0]['status'], 'draft');
      expect(creates[0]['send_kot'], isTrue); // a restaurant hold sends a KOT
      // The cart was cleared and the title is the business name again.
      expect(container.read(cartProvider), isEmpty);
      expect(find.text('Sai Cafe', findRichText: true), findsWidgets);

      // 2. The next order starts as an open order: no table unless picked.
      // (The "saved" snackbar sits over the cart button — clear it first.)
      ScaffoldMessenger.of(tester.element(find.byType(HomeScreen)))
          .clearSnackBars();
      await settle(tester);
      await park();
      expect(creates, hasLength(2));
      expect(creates[1]['table_id'], isNull);
    }, () => client);
  });
}

final _item = Item(
    id: 'it0', businessId: 'b', name: 'Item 0', price: 10, isActive: true);

/// Lets the page's real async work (token read, fake HTTP) finish between
/// frames — pumpAndSettle never settles on this page while offline spinners run.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _Items extends ItemsNotifier {
  @override
  Future<List<Item>> build() async => [_item];
}

class _Tables extends TablesNotifier {
  _Tables(this.tables);
  final List<TableModel> tables;

  @override
  Future<List<TableModel>> build() async => tables;

  @override
  Future<void> refreshSilently() async {}
}

class _Online extends ConnectivityNotifier {
  @override
  bool build() => true;
}

/// Open Orders, without the offline database behind it.
class _Drafts extends OpenDraftsNotifier {
  @override
  Future<List<Bill>> build() async => [];

  @override
  Future<void> refreshSilently() async {}
}
