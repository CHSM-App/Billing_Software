import 'dart:convert';
import 'dart:io';

import 'package:Vittam/api.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The KOT calls (routes/kitchen.js) and the bill calls the KOT work changed:
/// each must hit the route the server serves, with the body it reads.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The secure-store backup asks path_provider for a folder.
  final tmp = Directory.systemTemp.createTempSync('api_kot_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tmp.path);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  /// Runs [body] against a fake server that answers every request with
  /// [status] / [reply], and returns what was sent.
  Future<List<http.Request>> serve(Future<void> Function() body,
      {int status = 200, Object? reply}) async {
    final sent = <http.Request>[];
    await http.runWithClient(body, () => MockClient((req) async {
          sent.add(req);
          return http.Response(jsonEncode(reply ?? {'success': true}), status,
              headers: {'content-type': 'application/json'});
        }));
    return sent;
  }

  Map<String, dynamic> json(http.Request r) =>
      r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>;

  group('KOT queue', () {
    test('getUnprintedKots reads the printer queue', () async {
      late List<Map<String, dynamic>> kots;
      final sent = await serve(() async => kots = await getUnprintedKots(),
          reply: [
            {'id': 'k1', 'kot_no': 7, 'items': []},
          ]);
      expect(sent.single.method, 'GET');
      expect(sent.single.url.path, '/api/kitchen/kots');
      expect(sent.single.url.queryParameters, {'status': 'unprinted'});
      expect(kots.single['kot_no'], 7);
    });

    test("getBillKots asks for one order's KOTs by bill id", () async {
      final sent = await serve(() => getBillKots('bill-1'), reply: []);
      expect(sent.single.url.path, '/api/kitchen/kots');
      expect(sent.single.url.queryParameters, {'bill_id': 'bill-1'});
    });

    test('an empty queue is an empty list', () async {
      late List<Map<String, dynamic>> kots;
      await serve(() async => kots = await getUnprintedKots(), reply: []);
      expect(kots, isEmpty);
    });
  });

  group('claimKot', () {
    test('won: true, and the device id is sent', () async {
      late bool won;
      final sent =
          await serve(() async => won = await claimKot('k1', 'counter-pc'));
      expect(won, isTrue);
      expect(sent.single.method, 'POST');
      expect(sent.single.url.path, '/api/kitchen/kots/k1/claim');
      expect(json(sent.single), {'device_id': 'counter-pc'});
    });

    test('lost to another device (409): false, not an error', () async {
      late bool won;
      await serve(() async => won = await claimKot('k1', 'tablet'),
          status: 409, reply: {'error': 'Already printed or being printed'});
      expect(won, isFalse);
    });

    test('any other failure is still thrown', () async {
      await serve(() async {
        await expectLater(claimKot('k1', 'tablet'),
            throwsA(isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 500)));
      }, status: 500, reply: {'error': 'Failed to claim KOT'});
    });
  });

  group('KOT state changes', () {
    test('printed and failed report the claiming device', () async {
      final sent = await serve(() async {
        await markKotPrinted('k1', 'counter-pc');
        await markKotFailed('k2', 'counter-pc');
      });
      expect(sent.map((r) => r.url.path),
          ['/api/kitchen/kots/k1/printed', '/api/kitchen/kots/k2/failed']);
      expect(sent.map(json), everyElement({'device_id': 'counter-pc'}));
      expect(sent.map((r) => r.method), everyElement('POST'));
    });

    test('reprint puts it back in the queue', () async {
      final sent = await serve(() => reprintKot('k1'));
      expect(sent.single.method, 'POST');
      expect(sent.single.url.path, '/api/kitchen/kots/k1/reprint');
    });

    test('a missing KOT (404) throws', () async {
      await serve(() async {
        await expectLater(reprintKot('gone'), throwsA(isA<ApiException>()));
      }, status: 404, reply: {'error': 'KOT not found'});
    });
  });

  group('voidBill', () {
    test('the reason rides as a query param (DELETE has no body)', () async {
      final sent = await serve(() => voidBill('b1', reason: 'Duplicate bill'));
      expect(sent.single.method, 'DELETE');
      expect(sent.single.url.path, '/api/bills/b1');
      expect(sent.single.url.queryParameters, {'reason': 'Duplicate bill'});
    });

    test('no reason (or a blank one) sends no query', () async {
      final sent = await serve(() async {
        await voidBill('b1');
        await voidBill('b2', reason: '');
      });
      expect(sent.map((r) => r.url.query), everyElement(''));
    });
  });

  group('updateBillItems', () {
    final items = [
      {'item_id': 'i1', 'quantity': 1},
    ];

    test('a Hold asks for a KOT and carries the cancel reason', () async {
      final sent = await serve(() => updateBillItems('b1', items,
          sendKot: true, cancelReason: 'Customer changed mind'));
      final body = json(sent.single);
      expect(sent.single.method, 'PUT');
      expect(sent.single.url.path, '/api/bills/b1/update-items');
      expect(body['send_kot'], isTrue);
      expect(body['cancel_reason'], 'Customer changed mind');
    });

    test('settling (the default) sends neither — the kitchen gets nothing',
        () async {
      final body = json((await serve(() => updateBillItems('b1', items))).single);
      expect(body.containsKey('send_kot'), isFalse);
      expect(body.containsKey('cancel_reason'), isFalse);
      // price_list_id left out keeps the draft's own list.
      expect(body.containsKey('price_list_id'), isFalse);
    });

    test('birthday and anniversary reach the server', () async {
      final body = json((await serve(() => updateBillItems('b1', items,
              customerBirthday: '2000-05-12',
              customerAnniversary: '2000-11-02')))
          .single);
      expect(body['customer_birthday'], '2000-05-12');
      expect(body['customer_anniversary'], '2000-11-02');
    });

    test('an explicit null price list clears it', () async {
      final body = json(
          (await serve(() => updateBillItems('b1', items, priceListId: null)))
              .single);
      expect(body.containsKey('price_list_id'), isTrue);
      expect(body['price_list_id'], isNull);
    });
  });
}
