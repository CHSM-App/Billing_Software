import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:Vittam/api.dart' show baseUrl;
import 'package:Vittam/l10n/app_localizations.dart';
import 'package:Vittam/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget tests for screens that call api.dart for real, against a fake
/// server ([FakeApi]).
///
/// Every scenario of a file runs inside ONE testWidgets ([apiScenarios]).
/// SecureStore — the token read behind every API call — chains each call onto
/// one shared future, and that future belongs to the fake-async zone of the
/// test that made it. Once that test ends its zone never runs again, so the
/// first API call of a second testWidgets would wait forever.
typedef ApiScenario = Future<void> Function(WidgetTester tester, FakeApi api);

class FakeApi {
  /// Every request to the API, in order.
  final requests = <http.Request>[];
  final _routes = <String, http.Response Function(http.Request)>{};

  /// Answer [method] [path] (without the /api prefix, no query) with [body].
  void on(String method, String path, Object? body, {int status = 200}) =>
      _routes['$method $path'] =
          (_) => http.Response(jsonEncode(body), status,
              headers: {'content-type': 'application/json'});

  void onRequest(String method, String path,
          http.Response Function(http.Request) handler) =>
      _routes['$method $path'] = handler;

  /// Requests to [method] [path].
  List<http.Request> calls(String method, String path) => [
        for (final r in requests)
          if (r.method == method && _path(r.url) == path) r,
      ];

  static Map<String, dynamic> json(http.Request r) =>
      r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>;

  static final _apiHost = Uri.parse(baseUrl).host;
  static String _path(Uri u) => u.path.replaceFirst('/api', '');

  late final http.Client client = MockClient((req) async {
    // google_fonts fetches through the same client: leave those pending, as
    // they are in every other widget test (the fallback font is used).
    if (req.url.host != _apiHost) return Completer<http.Response>().future;
    requests.add(req);
    final route = _routes['${req.method} ${_path(req.url)}'];
    return route?.call(req) ??
        http.Response('{"error":"not routed in test"}', 404);
  });
}

/// Call once at the top of main(): mocks the platform bits API calls touch
/// and warms SecureStore up in a real zone (its first call does file I/O).
void setUpApiHarness({Map<String, Object> prefs = const {}}) {
  final tmp = Directory.systemTemp.createTempSync('api_harness');
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues(prefs);
    await getToken();
  });
}

/// Registers ONE testWidgets that runs [scenarios] in order, each on a fresh
/// tree and a fresh [FakeApi]. A failure names its scenario in the log.
void apiScenarios(String description, Map<String, ApiScenario> scenarios) {
  testWidgets(description, (tester) async {
    for (final MapEntry(key: name, value: body) in scenarios.entries) {
      debugPrint('scenario: $name');
      final api = FakeApi();
      await http.runWithClient(() async {
        await tester.pumpWidget(const SizedBox());
        await body(tester, api);
        await tester.pumpWidget(const SizedBox());
        await settleIo(tester);
      }, () => api.client);
    }
  });
}

/// Lets real async work (token read, fake HTTP) finish between frames.
/// pumpAndSettle is no use on screens with spinners that never stop.
Future<void> settleIo(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// [home] in a localized MaterialApp (English), inside a ProviderScope.
Widget testApp(Widget home, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
