import 'package:Vittam/screens/loyalty_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/api_harness.dart';

/// Loyalty points settings (owner): the earn / redeem rule, loaded from and
/// saved to the server. (Not linked from the menus yet — the screen ships.)
void main() {
  setUpApiHarness();

  final saved = {
    'enabled': true,
    'earn_points': '1.00',
    'earn_per_amount': 100,
    'point_value': 0.25,
    'min_redeem_points': 50,
    'max_redeem_pct': '20.5',
  };

  Future<void> open(WidgetTester tester, FakeApi api,
      {Map<String, Object?>? settings}) async {
    api.on('GET', '/loyalty/settings', settings ?? saved);
    // Pushed, so Save can pop back.
    await tester.pumpWidget(testApp(Builder(
      builder: (ctx) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(ctx,
              MaterialPageRoute(builder: (_) => const LoyaltySettingsScreen())),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await settleIo(tester);
  }

  TextField field(WidgetTester tester, String label) =>
      tester.widget<TextField>(find.widgetWithText(TextField, label));

  apiScenarios('loyalty settings', {
    'shows the saved rule, whole numbers without ".0"': (tester, api) async {
      await open(tester, api);
      expect(field(tester, 'Points earned').controller!.text, '1');
      expect(field(tester, 'For every spend of (₹)').controller!.text, '100');
      expect(field(tester, 'Value of 1 point (₹)').controller!.text, '0.25');
      expect(field(tester, 'Minimum points to redeem').controller!.text, '50');
      expect(field(tester, 'Max % of a bill payable with points').controller!.text,
          '20.5');
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isTrue);
    },
    'off: the rule cannot be edited until it is switched on':
        (tester, api) async {
      await open(tester, api, settings: {...saved, 'enabled': false});
      expect(field(tester, 'Points earned').enabled, isFalse);
      await tester.tap(find.byType(SwitchListTile));
      await settleIo(tester);
      expect(field(tester, 'Points earned').enabled, isTrue);
    },
    'Save sends the switch and every number, then goes back':
        (tester, api) async {
      api.on('PUT', '/loyalty/settings', {'success': true});
      await open(tester, api);
      await tester.enterText(
          find.widgetWithText(TextField, 'Points earned'), ' 2 ');
      await tester.tap(find.text('Save'));
      await settleIo(tester);
      final body = FakeApi.json(api.calls('PUT', '/loyalty/settings').single);
      expect(body, {
        'enabled': true,
        'earn_points': 2.0,
        'earn_per_amount': 100.0,
        'point_value': 0.25,
        'min_redeem_points': 50.0,
        'max_redeem_pct': 20.5,
      });
      expect(find.byType(LoyaltySettingsScreen), findsNothing);
      expect(find.text('Saved'), findsOneWidget);
    },
    'a blank number is sent as invalid, and a refusal keeps the screen':
        (tester, api) async {
      api.on('PUT', '/loyalty/settings', {'error': 'earn_points must be > 0'},
          status: 400);
      await open(tester, api);
      await tester.enterText(find.widgetWithText(TextField, 'Points earned'), '');
      await tester.tap(find.text('Save'));
      await settleIo(tester);
      final body = FakeApi.json(api.calls('PUT', '/loyalty/settings').single);
      expect(body['earn_points'], -1);
      expect(find.byType(LoyaltySettingsScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    },
    'a load failure does not show a half-filled form': (tester, api) async {
      api.on('GET', '/loyalty/settings', {'error': 'x'}, status: 500);
      await tester.pumpWidget(testApp(const LoyaltySettingsScreen()));
      await settleIo(tester);
      expect(find.text('Save'), findsNothing);
    },
  });
}
