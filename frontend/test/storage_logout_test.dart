import 'dart:io';

import 'package:Vittam/storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Logout wipes the session, but this device's printers and paper sizes must
/// stay — re-pairing the printer after every shift change is the bug.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The secure-store backup asks path_provider for a folder.
  final tmp = Directory.systemTemp.createTempSync('storage_logout_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tmp.path);

  test('printer settings survive logout, session data does not', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'active_printer': '{"name":"Counter"}',
      'kitchen_printer': '{"name":"Pass"}',
      'paper_size': 'mm58',
      'kitchen_paper_size': 'mm80',
      'kot_printer_device': true,
      'kot_keep_awake': false,
      'device_id': 'abc123',
      'recent_network_printers': ['192.168.1.50:9100'],
      'warranty_label_suggestions': ['IMEI'],
    });

    await clearSession();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('active_printer'), '{"name":"Counter"}');
    expect(prefs.getString('kitchen_printer'), '{"name":"Pass"}');
    expect(await getPaperSize(), 'mm58');
    expect(await getKitchenPaperSize(), 'mm80');
    expect(await getKotPrinterDevice(), isTrue);
    expect(await getKotKeepAwake(), isFalse);
    expect(await getDeviceId(), 'abc123');
    expect(await getRecentNetworkPrinters(), ['192.168.1.50:9100']);
    expect(prefs.getStringList('warranty_label_suggestions'), isNull);
  });
}
