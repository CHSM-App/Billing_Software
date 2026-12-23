import 'dart:convert';
import 'dart:io';

import 'package:Vittam/services/kot_printer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The KOT printer device's queue run: claim each unprinted slip, print it,
/// report back — and never double-print or lose a slip.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tmp = Directory.systemTemp.createTempSync('kot_printer_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tmp.path);

  final printer = KotPrinter.instance;
  late List<http.Request> sent;

  Map<String, dynamic> kot(String id) => {
        'id': id,
        'kot_no': 3,
        'kind': 'new',
        'table_number': '5',
        'created_at': '2026-12-23T10:00:00Z',
        'items': [
          {'item_name': 'Masala Dosa', 'quantity': 2},
        ],
      };

  /// A fake server: [queue] is the unprinted list; [claims] answers each
  /// claim by KOT id (default: won).
  http.Client server(List<Map<String, dynamic>> queue,
          {Map<String, int> claims = const {}, int queueStatus = 200}) =>
      MockClient((req) async {
        sent.add(req);
        final p = req.url.path;
        if (p == '/api/kitchen/kots') {
          return http.Response(jsonEncode(queueStatus == 200 ? queue : {}),
              queueStatus);
        }
        final claim = RegExp(r'/kots/([^/]+)/claim$').firstMatch(p);
        if (claim != null) {
          return http.Response('{}', claims[claim.group(1)] ?? 200);
        }
        return http.Response('{"success":true}', 200);
      });

  List<String> posts() => [
        for (final r in sent)
          if (r.method == 'POST') r.url.path.replaceFirst('/api/kitchen/kots/', ''),
      ];

  /// Switch this device on (or not) and run one queue pass against [client].
  Future<void> runOnce(http.Client client,
      {bool on = true, Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues({
      'kot_printer_device': on,
      'kot_keep_awake': false,
      'device_id': 'counter-pc',
      ...prefs,
    });
    await http.runWithClient(() async {
      await printer.refresh();
      // The run is fire-and-forget; wait for it to settle.
      var quiet = 0;
      var seen = -1;
      for (var i = 0; i < 200 && quiet < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        quiet = sent.length == seen ? quiet + 1 : 0;
        seen = sent.length;
      }
    }, () => client);
  }

  setUp(() {
    sent = [];
    FlutterSecureStorage.setMockInitialValues({});
    printer.lastError.value = null;
  });
  tearDown(printer.stop);

  test('switched off: never reads the queue', () async {
    await runOnce(server([kot('k1')]), on: false);
    expect(sent, isEmpty);
  });

  test('an empty queue is read and nothing is claimed', () async {
    await runOnce(server([]));
    expect(sent.single.url.queryParameters, {'status': 'unprinted'});
    expect(posts(), isEmpty);
  });

  test('a slip another device claimed is skipped — not printed, not failed',
      () async {
    await runOnce(server([kot('k1')], claims: {'k1': 409}));
    expect(posts(), ['k1/claim']);
    expect(printer.lastError.value, isNull);
  });

  test('no printer: the slip goes back to the queue and the run stops',
      () async {
    await runOnce(server([kot('k1'), kot('k2')]));
    // k1 is released for a retry; k2 is left alone — it would fail the same way.
    expect(posts(), ['k1/claim', 'k1/failed']);
    final failed = sent.firstWhere((r) => r.url.path.endsWith('/failed'));
    expect(jsonDecode(failed.body), {'device_id': 'counter-pc'});
    expect(printer.lastError.value, contains('No kitchen printer'));
  });

  test('a queue read failure is swallowed — the timer retries', () async {
    await runOnce(server([], queueStatus: 500));
    expect(posts(), isEmpty);
    expect(printer.lastError.value, isNull);
  });

  test('printed: each slip is claimed, printed and reported in order',
      () async {
    // A network printer on localhost that answers GS r 1 like a real one.
    final received = <int>[];
    final fake = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    fake.listen((s) => s.listen((data) {
          received.addAll(data);
          if (data.length >= 3 &&
              data[data.length - 3] == 0x1D &&
              data[data.length - 2] == 0x72) {
            s.add(const [0x00]);
          }
        }));
    addTearDown(fake.close);
    printer.lastError.value = 'stale error';

    await runOnce(server([kot('k1'), kot('k2')]), prefs: {
      'kitchen_printer': jsonEncode({
        'name': 'Pass',
        'address': '127.0.0.1:${fake.port}',
        'connectionType': 'network',
      }),
    });

    expect(posts(), ['k1/claim', 'k1/printed', 'k2/claim', 'k2/printed']);
    expect(received, isNotEmpty);
    // A slip printing again clears the old error.
    expect(printer.lastError.value, isNull);
  });

  test('stopped: a kick does nothing', () async {
    await runOnce(server([]));
    printer.stop();
    sent.clear();
    await http.runWithClient(() async {
      printer.kick();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }, () => server([kot('k1')]));
    expect(sent, isEmpty);
  });
}
