import 'dart:convert';
import 'dart:io';

import 'package:Vittam/api.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The API calls added with the customer statement, credit payments, loyalty
/// and engagement: each hits the route the server serves (routes/credit.js,
/// customers.js, loyalty.js, engagement.js, offers.js) with the body it reads,
/// and unwraps the reply as the screens expect.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tmp = Directory.systemTemp.createTempSync('api_engagement_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tmp.path);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  /// Runs [body] against a fake server answering [reply]; returns the
  /// one request it sent.
  Future<http.Request> one(Future<void> Function() body,
      {Object? reply, int status = 200}) async {
    final sent = <http.Request>[];
    await http.runWithClient(body, () => MockClient((req) async {
          sent.add(req);
          return http.Response(jsonEncode(reply ?? {'success': true}), status);
        }));
    expect(sent, hasLength(1));
    return sent.single;
  }

  Map<String, dynamic> json(http.Request r) =>
      jsonDecode(r.body) as Map<String, dynamic>;

  group('credit', () {
    test('settle: one payment per bill, paid_at sent in UTC', () async {
      final at = DateTime(2026, 12, 20, 18, 30); // local
      final r = await one(() => settleCreditBills([
            (billId: 'a', amount: 100, paidAt: at),
            (billId: 'b', amount: 150.5, paidAt: at),
          ], 'upi'));
      expect(r.method, 'POST');
      expect(r.url.path, '/api/credit/settle');
      final body = json(r);
      expect(body['payment_mode'], 'upi');
      expect(body['payments'], [
        {'bill_id': 'a', 'amount': 100.0, 'paid_at': at.toUtc().toIso8601String()},
        {'bill_id': 'b', 'amount': 150.5, 'paid_at': at.toUtc().toIso8601String()},
      ]);
      expect((body['payments'] as List).first['paid_at'], endsWith('Z'));
    });

    test('statement: the phone in the path (encoded), the period as from/to',
        () async {
      final r = await one(
          () => getCustomerStatement('+91 98765', from: '2026-12-01', to: '2026-12-31'),
          reply: {'opening': 0});
      expect(r.url.path, '/api/credit/customers/%2B91%2098765/statement');
      expect(r.url.queryParameters, {'from': '2026-12-01', 'to': '2026-12-31'});
    });
  });

  group('customer profile', () {
    test('sends all three fields — null clears one (a full replace)', () async {
      final r = await one(
          () => updateCustomerProfile('c1', birthday: '2000-05-12', notes: 'VIP'));
      expect(r.method, 'PUT');
      expect(r.url.path, '/api/customers/c1');
      expect(json(r), {'birthday': '2000-05-12', 'anniversary': null, 'notes': 'VIP'});
    });
  });

  group('loyalty', () {
    test('settings: read and saved', () async {
      late Map<String, dynamic> s;
      final get = await one(() async => s = await getLoyaltySettings(),
          reply: {'enabled': true, 'earn_points': 1});
      expect(get.url.path, '/api/loyalty/settings');
      expect(s['enabled'], isTrue);
      final put = await one(() => saveLoyaltySettings({'enabled': false}));
      expect(put.method, 'PUT');
      expect(json(put), {'enabled': false});
    });

    test("a customer's ledger is unwrapped from {ledger}", () async {
      late List<dynamic> ledger;
      final r = await one(() async => ledger = await getLoyaltyLedger('c1'),
          reply: {'balance': 30, 'ledger': [{'points': 30}]});
      expect(r.url.path, '/api/loyalty/customers/c1');
      expect(ledger, [{'points': 30}]);
    });

    test('a manual adjustment sends points and why; returns the new balance',
        () async {
      late int balance;
      final r = await one(
          () async => balance = await adjustLoyaltyPoints('c1', -20, 'Wrong bill'),
          reply: {'balance': 10});
      expect(r.url.path, '/api/loyalty/customers/c1/adjust');
      expect(json(r), {'points': -20, 'note': 'Wrong bill'});
      expect(balance, 10);
    });
  });

  group('engagement', () {
    test('settings and activity', () async {
      final get = await one(getEngagementSettings, reply: {'birthday_enabled': true});
      expect(get.url.path, '/api/engagement/settings');
      final put = await one(() => saveEngagementSettings({'birthday_enabled': false}));
      expect(put.method, 'PUT');
      expect(json(put), {'birthday_enabled': false});
      late List<dynamic> items;
      final act = await one(() async => items = await getEngagementActivity(),
          reply: {'items': [{'kind': 'birthday'}]});
      expect(act.url.path, '/api/engagement/activity');
      expect(items.single['kind'], 'birthday');
    });

    test('campaign drafts: list, create, update, delete', () async {
      expect((await one(getCampaigns, reply: {'items': []})).url.path,
          '/api/engagement/campaigns');
      final create = await one(() => createCampaign('Diwali', 'Hi {name}', 'lapsed'));
      expect(create.method, 'POST');
      expect(json(create), {'name': 'Diwali', 'message': 'Hi {name}', 'audience': 'lapsed'});
      final update = await one(() => updateCampaign('k1', 'Diwali 2', 'Hey', 'all'));
      expect(update.method, 'PUT');
      expect(update.url.path, '/api/engagement/campaigns/k1');
      expect(json(update)['name'], 'Diwali 2');
      final del = await one(() => deleteCampaign('k1'));
      expect(del.method, 'DELETE');
      expect(del.url.path, '/api/engagement/campaigns/k1');
    });

    test('audience size for a group', () async {
      late int n;
      final r = await one(() async => n = await getAudienceCount('regular'),
          reply: {'count': 7});
      expect(r.url.path, '/api/engagement/audience');
      expect(r.url.queryParameters, {'group': 'regular'});
      expect(n, 7);
    });
  });

  group('offers', () {
    test("a customer's usable vouchers, by phone", () async {
      late List<Map<String, dynamic>> offers;
      final r = await one(() async => offers = await getOffers('9876543210'),
          reply: {'offers': [{'id': 'o1', 'value': 50}]});
      expect(r.url.path, '/api/offers');
      expect(r.url.queryParameters, {'phone': '9876543210'});
      expect(offers.single['value'], 50);
    });

    test('a lookup failure is thrown, not an empty list', () async {
      await one(() async {
        await expectLater(getOffers('9876543210'), throwsA(isA<ApiException>()));
      }, reply: {'error': 'Failed to load offers'}, status: 500);
    });
  });
}
