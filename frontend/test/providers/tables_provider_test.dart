import 'dart:convert';
import 'dart:io';

import 'package:Vittam/providers/tables_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TablesNotifier's local patch after a server write must keep every field it
/// did not change — the grid tidy-up moves every off-grid table at once.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tmp = Directory.systemTemp.createTempSync('tables_provider_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tmp.path);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  final row = {
    'id': 'a', 'business_id': 'b', 'table_number': '1', 'floor_x': 100,
    'floor_y': 100, 'status': 'occupied', 'active_bill_id': 'bill-1',
    'qr_token': 'qr-123',
  };

  Future<void> withServer(Future<void> Function(ProviderContainer) body) =>
      http.runWithClient(() async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        await c.read(tablesProvider.future);
        await body(c);
      }, () => MockClient((req) async => http.Response(
          jsonEncode(req.method == 'GET' ? [row] : row), 200)));

  test('moving a table keeps its QR token (Print QR needs it) and its order',
      () async {
    await withServer((c) async {
      await c.read(tablesProvider.notifier).updatePosition('a', 112, 112);
      final moved = c.read(tablesProvider).value!.single;
      expect(moved.floorX, 112);
      expect(moved.floorY, 112);
      expect(moved.qrToken, 'qr-123');
      expect(moved.activeBillId, 'bill-1');
      expect(moved.status, 'occupied');
    });
  });

  test('a status change keeps the QR token too', () async {
    await withServer((c) async {
      await c.read(tablesProvider.notifier).updateStatus('a', 'empty');
      final t = c.read(tablesProvider).value!.single;
      expect(t.status, 'empty');
      expect(t.qrToken, 'qr-123');
      expect(t.floorX, 100);
    });
  });
}
