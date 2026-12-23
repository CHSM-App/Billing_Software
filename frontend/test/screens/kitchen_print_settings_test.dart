import 'package:Vittam/screens/kitchen_print_settings_screen.dart';
import 'package:Vittam/services/keep_awake.dart';
import 'package:Vittam/services/kot_printer.dart';
import 'package:Vittam/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/api_harness.dart';

/// Kitchen printer settings: "This device prints KOTs" is THIS device's own
/// switch (never synced shop-wide), starts the KOT printer, and shows the
/// keep-screen-on switch while it is on.
void main() {
  setUpApiHarness();

  const title = 'This device prints KOTs';
  const keepAwake = 'Keep screen on';

  Finder switchOf(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
      matching: find.byType(Switch));

  Future<void> open(WidgetTester tester, FakeApi api,
      {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    api.on('GET', '/kitchen/kots', []);
    await tester.pumpWidget(
        testApp(const Scaffold(body: KitchenPrintSettingsBody())));
    await settleIo(tester);
  }

  apiScenarios('kitchen print settings', {
    'off by default, with no keep-awake switch': (tester, api) async {
      await open(tester, api);
      expect(find.text(title), findsOneWidget);
      expect(tester.widget<Switch>(switchOf(title)).value, isFalse);
      expect(find.text(keepAwake), findsNothing);
    },
    'turning it on saves it for this device and starts printing':
        (tester, api) async {
      await open(tester, api);
      await tester.tap(switchOf(title));
      await settleIo(tester);
      expect(await getKotPrinterDevice(), isTrue);
      // The KOT printer started: it read the queue.
      expect(api.calls('GET', '/kitchen/kots'), isNotEmpty);
      // Nothing synced shop-wide.
      expect(api.calls('PUT', '/businesses/prefs'), isEmpty);
      expect(api.requests.where((r) => r.body.contains('kitchen_auto_print')),
          isEmpty);
      KotPrinter.instance.stop();
    },
    'on with no printer set up: says so': (tester, api) async {
      await open(tester, api);
      await tester.tap(switchOf(title));
      await settleIo(tester);
      expect(find.text('Auto-print is on, but no printer is connected yet.'),
          findsOneWidget);
      KotPrinter.instance.stop();
    },
    'on: the keep-screen-on switch shows where the OS allows it':
        (tester, api) async {
      await open(tester, api, prefs: {'kot_printer_device': true});
      expect(tester.widget<Switch>(switchOf(title)).value, isTrue);
      expect(find.text(keepAwake),
          keepAwakeSupported ? findsOneWidget : findsNothing);
      KotPrinter.instance.stop();
    },
    'keep screen on is saved': (tester, api) async {
      if (!keepAwakeSupported) return;
      await open(tester, api,
          prefs: {'kot_printer_device': true, 'kot_keep_awake': true});
      expect(tester.widget<Switch>(switchOf(keepAwake)).value, isTrue);
      await tester.tap(switchOf(keepAwake));
      await settleIo(tester);
      expect(await getKotKeepAwake(), isFalse);
      KotPrinter.instance.stop();
    },
    'turning it off stops printing and hides keep screen on':
        (tester, api) async {
      await open(tester, api, prefs: {'kot_printer_device': true});
      await tester.tap(switchOf(title));
      await settleIo(tester);
      expect(await getKotPrinterDevice(), isFalse);
      expect(find.text(keepAwake), findsNothing);
      // Stopped: a kick no longer reads the queue.
      final before = api.requests.length;
      KotPrinter.instance.kick();
      await settleIo(tester);
      expect(api.requests.length, before);
    },
  });
}
