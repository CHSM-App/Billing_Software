import 'dart:convert';
import 'dart:io';

import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/widgets/kot_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One held order's KOT list: what went to the kitchen, whether it printed,
/// and Reprint for a slip that went missing.
void main() {
  final tmp = Directory.systemTemp.createTempSync('kot_sheet_test');
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  final printed = {
    'id': 'k1', 'kot_no': 1, 'kind': 'new',
    'created_at': '2026-12-23T10:00:00Z', 'printed_at': '2026-12-23T10:00:05Z',
    'items': [
      {'item_name': 'Masala Dosa', 'quantity': 2},
    ],
  };
  final waiting = {
    'id': 'k2', 'kot_no': 2, 'kind': 'addon',
    'created_at': '2026-12-23T10:10:00Z', 'printed_at': null,
    'items': [
      {'item_name': 'Filter Coffee', 'quantity': '1.50'},
    ],
  };
  final failed = {
    'id': 'k3', 'kot_no': 3, 'kind': 'cancel',
    'created_at': '2026-12-23T10:20:00Z', 'printed_at': null,
    'failed_at': '2026-12-23T10:20:03Z',
    'items': [
      {'item_name': 'Vada', 'quantity': 1},
    ],
  };

  late List<http.Request> sent;

  /// Opens the sheet for bill 'b1' against a fake server.
  Future<void> open(WidgetTester tester, Object kots,
      {int listStatus = 200, int reprintStatus = 200}) async {
    sent = [];
    final client = MockClient((req) async {
      sent.add(req);
      if (req.method == 'GET') {
        return http.Response(jsonEncode(kots), listStatus);
      }
      return http.Response('{"success":true}', reprintStatus);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
                onPressed: () => showKotSheet(ctx, 'b1'),
                child: const Text('open')),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await settle(tester);
    }, () => client);
  }

  // Every scenario runs inside ONE testWidgets. SecureStore (the token read
  // behind every call) chains each call onto a single future, and that future
  // belongs to the fake-async zone of the test that made it — a second
  // testWidgets in this file would wait on it forever.
  final scenarios = <(String, Future<void> Function(WidgetTester))>[];
  void scenario(String name, Future<void> Function(WidgetTester) body) =>
      scenarios.add((name, body));

  scenario('lists the KOTs newest first with kind and print status',
      (tester) async {
    await open(tester, [printed, waiting, failed]);
    expect(sent.single.url.queryParameters, {'bill_id': 'b1'});

    expect(find.text('Kitchen tickets'), findsOneWidget);
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => ((t.title as Text).data ?? '').split(' · ').take(2).join(' · '))
        .toList();
    expect(titles, ['KOT #3 · Cancel', 'KOT #2 · Add-on', 'KOT #1 · New']);

    expect(find.textContaining('2 x Masala Dosa\nPrinted'), findsOneWidget);
    // A fractional quantity is kept; a whole one drops its decimals.
    expect(find.textContaining('1.5 x Filter Coffee\nWaiting for the KOT printer'),
        findsOneWidget);
    expect(find.textContaining('1 x Vada\nDid not print'), findsOneWidget);
  });

  scenario('Reprint only on a slip that printed or failed', (tester) async {
    await open(tester, [printed, waiting, failed]);
    // Waiting already prints by itself — no button for it.
    expect(find.text('Reprint'), findsNWidgets(2));
    final waitingTile = find.ancestor(
        of: find.textContaining('Filter Coffee'), matching: find.byType(ListTile));
    expect(
        find.descendant(of: waitingTile, matching: find.text('Reprint')),
        findsNothing);
  });

  scenario('Reprint queues it again, says so and refreshes the list',
      (tester) async {
    await open(tester, [printed]);
    await http.runWithClient(() async {
      await tester.tap(find.text('Reprint'));
      await settle(tester);
    }, () => MockClient((req) async {
          sent.add(req);
          return http.Response(
              req.method == 'GET' ? jsonEncode([printed]) : '{"success":true}',
              200);
        }));
    final reprint = sent.where((r) => r.method == 'POST').single;
    expect(reprint.url.path, '/api/kitchen/kots/k1/reprint');
    expect(find.text('Sent to the KOT printer again'), findsOneWidget);
    expect(sent.where((r) => r.method == 'GET'), hasLength(2));
  });

  scenario('a failed Reprint shows an error, not the success note',
      (tester) async {
    await open(tester, [printed]);
    await http.runWithClient(() async {
      await tester.tap(find.text('Reprint'));
      await settle(tester);
    }, () => MockClient((req) async => http.Response('{"error":"x"}', 500)));
    expect(find.text('Sent to the KOT printer again'), findsNothing);
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.backgroundColor, isNotNull);
  });

  scenario('nothing sent yet says so', (tester) async {
    await open(tester, []);
    expect(find.text('Nothing has gone to the kitchen for this order yet.'),
        findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  scenario('a load failure shows an error instead of spinning',
      (tester) async {
    await open(tester, {'error': 'boom'}, listStatus: 500);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('KOT sheet', (tester) async {
    for (final (name, body) in scenarios) {
      // Names the scenario in the log, so a failure says which one.
      debugPrint('scenario: $name');
      await tester.pumpWidget(const SizedBox()); // a fresh tree each time
      await body(tester);
    }
  });
}

/// Lets the sheet's real async work (token read, fake HTTP) finish, then
/// draws the result.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}
