import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/screens/printer_setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Both tabs of the printer screen render at phone width without overflow,
/// with a printer set (billing) and with none (kitchen falls back to billing).
void main() {
  testWidgets('Billing and Kitchen tabs render at phone width', (tester) async {
    SharedPreferences.setMockInitialValues({
      'active_printer':
          '{"name":"MPT-III","address":"AA:BB","connectionType":"classicBt"}',
    });
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PrinterSetupScreen(showKitchen: true),
    ));
    await tester.pumpAndSettle();

    expect(find.text('MPT-III'), findsOneWidget);
    expect(find.text('80 mm'), findsOneWidget);
    expect(find.text('Add another printer'), findsOneWidget);

    await tester.tap(find.text('Kitchen'));
    await tester.pumpAndSettle();
    expect(find.text('No printer connected'), findsOneWidget);
    expect(find.text('Tickets print on the bill printer (MPT-III)'),
        findsOneWidget);
    expect(find.text('Print new orders automatically'), findsOneWidget);

    await tester.tap(find.text('Connect a printer'));
    await tester.pumpAndSettle();

    // Wi-Fi opens inline in the sheet; adding by IP sets the kitchen printer.
    await tester.tap(find.text('Wi-Fi / LAN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '192.168.1.23');
    await tester.ensureVisible(find.text('Add printer'));
    await tester.tap(find.text('Add printer'));
    await tester.pumpAndSettle();
    expect(find.text('192.168.1.23:9100'), findsOneWidget);
  });
}
