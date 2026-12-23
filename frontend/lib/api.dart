import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'package:flutter/services.dart' show PlatformException;
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'storage.dart';
import 'models/models.dart' show ChargeSuggestion;
import 'providers/connectivity_provider.dart';

const String baseUrl = 'https://vittam.vengurlatech.com/api';
// const String baseUrl = 'http://192.168.1.2:5000/api';

const String _genericApiErrorMessage = 'Something went wrong';

String sanitizeUiErrorMessage(Object? error, {String fallback = _genericApiErrorMessage}) {
  if (error is ApiException) {
    // Prefer the human-readable message the server sent (e.g. validation errors
    // like "This phone number is already registered."). Fall back to the
    // exception's own message, then the generic fallback.
    if (error.serverMessage != null && error.serverMessage!.trim().isNotEmpty) {
      return error.serverMessage!.trim();
    }
    if (error.message.trim().isNotEmpty &&
        error.message.trim() != _genericApiErrorMessage) {
      return error.message.trim();
    } 
  }
  return fallback;
}

// ---------------------------------------------------------------------------
// Connectivity notifier reference — set once from main.dart after ProviderScope
// ---------------------------------------------------------------------------

ConnectivityNotifier? _connectivityNotifier;

void setConnectivityNotifier(ConnectivityNotifier n) {
  _connectivityNotifier = n;
}

// ---------------------------------------------------------------------------
// Logging HTTP client
// ---------------------------------------------------------------------------

/// Hard ceiling on EVERY request. Without this a server that accepts the
/// connection but never responds (hung/overloaded backend, DB deadlock) makes
/// the awaiting call hang forever — which showed up as the app "continuously
/// loading" on a server error. On timeout, http throws TimeoutException, which
/// isNetworkError() classifies as a network failure → _safeSend marks the app
/// offline and throws NetworkException, so the UI falls back to offline instead
/// of spinning.
const Duration _requestTimeout = Duration(seconds: 15);

Future<http.Response> _get(Uri uri, {Map<String, String>? headers}) async {
  _logRequest('GET', uri, headers);
  final response = await http.get(uri, headers: headers).timeout(_requestTimeout);
  _logResponse('GET', uri, response);
  return response;
}

Future<http.Response> _post(Uri uri, {Map<String, String>? headers, Object? body}) async {
  _logRequest('POST', uri, headers, body: body);
  final response =
      await http.post(uri, headers: headers, body: body).timeout(_requestTimeout);
  _logResponse('POST', uri, response);
  return response;
}

Future<http.Response> _put(Uri uri, {Map<String, String>? headers, Object? body}) async {
  _logRequest('PUT', uri, headers, body: body);
  final response =
      await http.put(uri, headers: headers, body: body).timeout(_requestTimeout);
  _logResponse('PUT', uri, response);
  return response;
}

Future<http.Response> _delete(Uri uri, {Map<String, String>? headers}) async {
  _logRequest('DELETE', uri, headers);
  final response = await http.delete(uri, headers: headers).timeout(_requestTimeout);
  _logResponse('DELETE', uri, response);
  return response;
}

// ---------------------------------------------------------------------------
// Safe wrappers — mark offline on network failure
// ---------------------------------------------------------------------------

/// Runs [send] and, if it fails because the server was unreachable, flips the
/// connectivity state to offline and rethrows a typed [NetworkException] so the
/// UI can show a "No internet" message instead of "Something went wrong". Any
/// other error (a real HTTP response, an ApiException) passes through untouched.
///
/// FAST-FAIL: while the app knows it's offline EVERY request throws immediately.
/// That is what keeps offline billing instant — home_screen catches the
/// [NetworkException] and saves the sale locally. A cashier must never wait on
/// a dead network to ring up a customer.
///
/// Recovery rides alongside it: at most once per [_offlineProbeInterval], a
/// request arriving while offline also kicks off a cheap /health probe in the
/// BACKGROUND. The user's own request is never used as the probe — it would
/// stall them for the full 15s request timeout before falling back to the
/// offline path. The probe has its own 5s cap and, if the server answers, flips
/// the app back online so the next action goes through normally.
///
/// This exists because the WebSocket isn't always there to tell us: before
/// login there's no token and so no socket. Nothing here runs on a timer — an
/// idle app makes no requests at all, which is the point. The old /health poll
/// generated traffic around the clock and burned the server's rate limit.
DateTime? _lastOfflineProbe;
const Duration _offlineProbeInterval = Duration(seconds: 3);

/// Whether an offline request should also kick off a background probe.
/// Must return true when [last] is null, otherwise the first request after
/// going offline never probes and — with no timer anywhere — nothing ever
/// reopens the circuit.
bool shouldProbeWhileOffline(DateTime now, DateTime? last) =>
    last == null || now.difference(last) >= _offlineProbeInterval;

void _probeInBackground() {
  final now = DateTime.now();
  if (!shouldProbeWhileOffline(now, _lastOfflineProbe)) return;
  _lastOfflineProbe = now;
  // Fire-and-forget: never awaited, so the caller fails fast regardless.
  unawaited(checkReachable().then((ok) {
    if (ok) _connectivityNotifier?.markOnline();
  }).catchError((_) {}));
}

Future<http.Response> _safeSend(Future<http.Response> Function() send) async {
  if (_connectivityNotifier?.isOffline ?? false) {
    _probeInBackground();
    throw const NetworkException();
  }
  try {
    return await send();
  } catch (e) {
    if (isNetworkError(e)) {
      _connectivityNotifier?.markOffline();
      throw const NetworkException();
    }
    rethrow;
  }
}

Future<http.Response> _safeGet(Uri uri, {Map<String, String>? headers}) =>
    _safeSend(() => _get(uri, headers: headers));

Future<http.Response> _safePost(Uri uri, {Map<String, String>? headers, Object? body}) =>
    _safeSend(() => _post(uri, headers: headers, body: body));

Future<http.Response> _safePut(Uri uri, {Map<String, String>? headers, Object? body}) =>
    _safeSend(() => _put(uri, headers: headers, body: body));

Future<http.Response> _safeDelete(Uri uri, {Map<String, String>? headers}) =>
    _safeSend(() => _delete(uri, headers: headers));

// Auth-aware wrappers — automatically refresh the access token on 401 and retry.
// Use these for all authenticated endpoints. All go through the safe* wrappers
// so a network failure on ANY verb marks the app offline and surfaces a typed
// NetworkException.

Future<http.Response> _authGet(Uri uri) =>
    _withAutoRefresh((h) => _safeGet(uri, headers: h));

Future<http.Response> _authPost(Uri uri, {Object? body}) =>
    _withAutoRefresh((h) => _safePost(uri, headers: h, body: body));

Future<http.Response> _authPut(Uri uri, {Object? body}) =>
    _withAutoRefresh((h) => _safePut(uri, headers: h, body: body));

Future<http.Response> _authDelete(Uri uri) =>
    _withAutoRefresh((h) => _safeDelete(uri, headers: h));

void _logRequest(String method, Uri uri, Map<String, String>? headers, {Object? body}) {
  final buf = StringBuffer();
  buf.writeln('→ $method ${uri.path}${uri.query.isNotEmpty ? '?${uri.query}' : ''}');
  if (body != null) buf.writeln('  body: $body');
  dev.log(buf.toString().trimRight(), name: 'API');
}

void _logResponse(String method, Uri uri, http.Response response) {
  // A 5xx means we reached the server but it's broken (e.g. its DB is down).
  // That is NOT "online" in any useful sense — real requests will keep failing —
  // so treat it like an outage: mark offline so the app keeps working offline
  // and shows a "server error" state rather than a misleading "online". Any
  // non-5xx response (2xx/4xx) proves the server is serving, so mark online and
  // clear a stale "offline" state without waiting for a manual refresh.
  if (response.statusCode >= 500) {
    _connectivityNotifier?.markOffline();
  } else {
    _connectivityNotifier?.markOnline();
  }
  final ok = response.statusCode >= 200 && response.statusCode < 300;
  final tag = ok ? '✓' : '✗';
  dev.log(
    '$tag ${response.statusCode} $method ${uri.path} — ${response.body.length > 300 ? '${response.body.substring(0, 300)}…' : response.body}',
    name: 'API',
  );
}

// ---------------------------------------------------------------------------
// Low-level helpers
// ---------------------------------------------------------------------------

Future<Map<String, String>> _authHeaders() async {
  final token = await getToken();
  return {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };
}

dynamic _parse(http.Response response) {
  final body = _decodeResponseBody(response.body);
  if (response.statusCode >= 200 && response.statusCode < 300) {
    return body;
  }
  final serverMessage = _extractServerMessage(body);
  List<Map<String, dynamic>>? items;
  if (response.statusCode == 409 && body is Map<String, dynamic>) {
    final raw = body['items'];
    if (raw is List) {
      items = raw.whereType<Map<String, dynamic>>().toList();
    }
  }
  throw ApiException(
    _genericApiErrorMessage,
    response.statusCode,
    serverMessage: serverMessage,
    items: items,
  );
}

dynamic _decodeResponseBody(String responseBody) {
  if (responseBody.isEmpty) return null;
  try {
    return jsonDecode(responseBody);
  } catch (_) {
    return responseBody;
  }
}

String? _extractServerMessage(dynamic body) {
  if (body is Map<String, dynamic>) {
    final message = body['error'] ?? body['message'];
    if (message is String && message.trim().isNotEmpty) {
      return message.trim();
    }
  }
  if (body is String && body.trim().isNotEmpty) {
    return body.trim();
  }
  return null;
}

Map<String, dynamic> _asJsonMap(
  dynamic body, {
  int statusCode = 500,
  String? serverMessage,
}) {
  if (body is Map<String, dynamic>) {
    return body;
  }
  if (body is Map) {
    return Map<String, dynamic>.from(body);
  }
  throw ApiException(
    _genericApiErrorMessage,
    statusCode,
    serverMessage: serverMessage ?? 'Unexpected response format',
  );
}

// ---------------------------------------------------------------------------
// Token refresh serialisation — prevents the race condition where concurrent
// 401 responses each try to rotate the refresh token simultaneously.
// Only one refresh call runs at a time; others wait for it to complete and
// then reuse the result.
// ---------------------------------------------------------------------------

Future<bool>? _pendingRefresh;

/// Runs [call] with fresh auth headers. If the server returns 401 (access
/// token expired), silently refreshes and retries once before throwing.
/// Only forces logout when the server explicitly rejects the refresh token
/// (401/403). All other failures (network, 5xx, storage) are treated as
/// transient and the original request error is surfaced instead.
///
/// Concurrent 401s share a single refresh call to avoid token reuse detection.
Future<http.Response> _withAutoRefresh(
    Future<http.Response> Function(Map<String, String> headers) call) async {
  final response = await call(await _authHeaders());
  if (response.statusCode != 401) return response;

  // Serialise: if a refresh is already in flight, wait for it instead of
  // starting a second one (which would send a revoked token and trigger
  // reuse detection on the server).
  _pendingRefresh ??= refreshAccessToken().whenComplete(() {
    _pendingRefresh = null;
  });

  final bool refreshed;
  try {
    refreshed = await _pendingRefresh!;
  } on _TransientError {
    // Storage read failure, network error, 5xx, rate-limit — do NOT logout.
    // Surface as a generic request failure so the UI shows a normal error.
    rethrow;
  } catch (_) {
    // SocketException, ClientException, etc. — also transient.
    rethrow;
  }

  if (!refreshed) {
    // Refresh token is genuinely expired (after 30 days of no use).
    // Throw so the request fails with a clear message — do NOT auto-logout.
    // The user will see an error and can manually log in again if needed.
    throw ApiException('Session expired. Please log in again.', 401);
  }
  return call(await _authHeaders());
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final String? serverMessage;
  final List<Map<String, dynamic>>? items;

  ApiException(this.message, this.statusCode, {this.serverMessage, this.items});

  @override
  String toString() => message;
}

/// Thrown when a request could not reach the server at all — no DNS, no route,
/// connection refused, or a timeout. Distinct from [ApiException] (which means
/// the server WAS reached and returned an error). The UI uses this to show a
/// "No internet" message instead of a generic "Something went wrong".
class NetworkException implements Exception {
  final String message;
  const NetworkException([this.message = 'No internet connection']);

  @override
  String toString() => message;
}

/// True when [error] indicates the device could not reach the server — either an
/// explicit [NetworkException], or the raw socket/client errors that slip
/// through before classification. Used to pick the right UI message.
bool isNetworkError(Object? error) {
  if (error is NetworkException) return true;
  if (error is http.ClientException) return true;
  if (error is TimeoutException) return true;
  // dart:io SocketException — matched by name to avoid importing dart:io here
  // (this file is also compiled for web, where SocketException doesn't exist).
  final name = error.runtimeType.toString();
  return name == 'SocketException' || name == 'HttpException';
}

// ---------------------------------------------------------------------------
// Auth
// ---------------------------------------------------------------------------

Future<Map<String, dynamic>> login(String phone, String pin) async {
  final response = await _post(
    Uri.parse('$baseUrl/login'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone, 'pin': pin}),
  );
  return _parse(response);
}

/// Exchanges the stored refresh token for a new access+refresh token pair.
/// Saves both tokens on success (token rotation).
///
/// Returns true on success.
/// Returns false only when the server explicitly rejects the token (401/403) —
/// meaning the token is expired or revoked and the user must log in again.
/// Throws on network errors so the caller does NOT treat a WiFi blip as a
/// logged-out session.
Future<bool> refreshAccessToken() async {
  String? refreshToken;
  try {
    refreshToken = await getRefreshToken();
  } on PlatformException catch (e) {
    // Secure storage failed to decrypt the stored value (e.g. on Windows,
    // the DPAPI key backing flutter_secure_storage was rotated/corrupted).
    // This is NOT recoverable by going online, so it must NOT be treated
    // as a transient/offline error — surface it as a real auth failure so
    // the caller prompts the user to log in again.
    throw ApiException('Local session data is unreadable. Please log in again.', 401,
        serverMessage: 'secure_storage_unreadable: ${e.message}');
  }
  // No refresh token in storage — transient storage issue, do NOT log out.
  if (refreshToken == null) {
    throw const _TransientError('No refresh token in storage');
  }
  // Network errors propagate as exceptions — callers must not treat them as
  // auth failures.
  final response = await _post(
    Uri.parse('$baseUrl/refresh'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'refresh_token': refreshToken}),
  );
  if (response.statusCode == 200) {
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    // Server only returns a new access token — refresh token is unchanged.
    await saveAccessToken(body['access_token'] as String);
    return true;
  }
  // Only 401/403 mean the refresh token is genuinely expired/revoked.
  if (response.statusCode == 401 || response.statusCode == 403) {
    return false;
  }
  // 429, 500, 502, 503 etc. are transient — throw, do NOT log out.
  throw _TransientError('Refresh failed with status ${response.statusCode}');
}

/// Thrown when a refresh failure is transient (network, server error, rate
/// limit) and must NOT cause a forced logout.
class _TransientError implements Exception {
  final String message;
  const _TransientError(this.message);
}

Future<void> logoutApi() async {
  final refreshToken = await getRefreshToken();
  if (refreshToken == null) return;
  try {
    await _post(
      Uri.parse('$baseUrl/logout'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': refreshToken}),
    );
  } catch (_) {
    // Best-effort — local session will be cleared regardless
  }
}

/// Revokes all refresh tokens for the current user on the server
/// (signs out every device), then clears the local session.
Future<void> logoutAllDevices() async {
  try {
    await _authPost(Uri.parse('$baseUrl/logout-all'));
  } catch (_) {
    // Best-effort — local session will be cleared regardless
  }
}

Future<Map<String, dynamic>> register({
  required String businessName,
  required String businessType,
  String? address,
  required String phone,
  required bool inventoryEnabled,
  required bool hasBarcodeScanner,
  required String ownerName,
  required String ownerPhone,
  required String pin,
  String? gstNumber,
  String? panNumber,
  String? fssaiNumber,
  String? verifiedToken,
  bool acceptTerms = false,
}) async {
  final response = await _post(
    Uri.parse('$baseUrl/register'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'business_name': businessName,
      'business_type': businessType,
      'address': address,
      'phone': phone,
      'inventory_enabled': inventoryEnabled,
      'has_barcode_scanner': hasBarcodeScanner,
      'owner_name': ownerName,
      'owner_phone': ownerPhone,
      'pin': pin,
      // Optional tax identifiers — omitted entirely when left blank so the
      // server treats them as absent rather than empty strings.
      if (gstNumber != null && gstNumber.isNotEmpty) 'gst_number': gstNumber,
      if (panNumber != null && panNumber.isNotEmpty) 'pan_number': panNumber,
      if (fssaiNumber != null && fssaiNumber.isNotEmpty)
        'fssai_number': fssaiNumber,
      // Proof from /verify-otp that this owner phone passed the OTP; the
      // server always requires it for a non-admin sign-up.
      if (verifiedToken != null) 'verified_token': verifiedToken,
      // The sign-up consent box was ticked. The server records
      // its own current terms version against it.
      if (acceptTerms) 'accept_terms': true,
    }),
  );
  return _parse(response);
}

/// The owner agreed on the updated-terms screen. [termsVersion] must be the
/// one GET /license sent; the server answers 409 if the terms changed since.
Future<void> acceptTerms(String termsVersion) async {
  _parse(await _authPost(
    Uri.parse('$baseUrl/account/accept-terms'),
    body: jsonEncode({'terms_version': termsVersion}),
  ));
}

// ---------------------------------------------------------------------------
// OTP — WhatsApp verification
// ---------------------------------------------------------------------------

/// Sends an OTP to [phone] for [purpose] ('register' or 'forgot_pin').
/// Returns the response map. In dev mode the server returns `dev_otp`.
Future<Map<String, dynamic>> sendOtp(String phone, String purpose) async {
  final response = await _post(
    Uri.parse('$baseUrl/send-otp'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone, 'purpose': purpose}),
  );
  return _parse(response);
}

/// Verifies [otp] for [phone]+[purpose].
/// Returns `{ verified_token: '...' }` on success, throws [ApiException] on failure.
Future<Map<String, dynamic>> verifyOtp(String phone, String otp, String purpose) async {
  final response = await _post(
    Uri.parse('$baseUrl/verify-otp'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone, 'otp': otp, 'purpose': purpose}),
  );
  return _parse(response);
}

// ---------------------------------------------------------------------------
// Account deletion — unauthenticated, identity proven via WhatsApp OTP, same
// endpoints the public landing-page deletion form uses. See
// backend/src/routes/account.js. Used by the iOS-only in-app deletion sheet
// (Guideline 5.1.1(v) requires the request to be initiated inside the app).
// ---------------------------------------------------------------------------

/// Sends a deletion OTP to [phone]. Always "succeeds" server-side (no
/// enumeration) even if the phone has no account.
Future<Map<String, dynamic>> requestAccountDeletion(String phone) async {
  final response = await _post(
    Uri.parse('$baseUrl/account/deletion/request'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone}),
  );
  return _parse(response);
}

/// Verifies [otp] and schedules the account for deletion (30-day grace
/// period on the server). Returns `{ scheduled_for: '...' }` on success.
Future<Map<String, dynamic>> confirmAccountDeletion(
    String phone, String otp) async {
  final response = await _post(
    Uri.parse('$baseUrl/account/deletion/confirm'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone, 'otp': otp}),
  );
  return _parse(response);
}

/// Sends a receipt link to the customer's WhatsApp for the given [billId].
Future<Map<String, dynamic>> sendBillWhatsApp(String billId) async {
  final response = await _authPost(
    Uri.parse('$baseUrl/bills/send-whatsapp'),
    body: jsonEncode({'bill_id': billId}),
  );
  return _parse(response);
}

/// Returns { phone, message, receipt_url } for opening the user's own WhatsApp
/// (wa.me deep link) with a prefilled receipt message for [billId].
Future<Map<String, dynamic>> getBillWhatsAppText(String billId) async {
  final data = _parse(await _authGet(Uri.parse('$baseUrl/bills/$billId/whatsapp-text')));
  return Map<String, dynamic>.from(data as Map);
}

/// Single WhatsApp entry point. The backend decides by the business's
/// whatsapp_mode:
///   - 'api'      → it already sent the template; returns { mode:'api', sent:true }.
///   - 'deeplink' → returns { mode:'deeplink', phone, message } to open WhatsApp.
/// [phone] fills in a bill saved without one (and is stored on it); ignored
/// when the bill already has a phone. An A4/A5 paper size is sent along so the
/// receipt link opens the same invoice layout this device prints.
Future<Map<String, dynamic>> whatsAppBill(String billId, {String? phone}) async {
  final paper = await getPaperSize();
  final body = {
    if (phone != null) 'phone': phone,
    if (!PaperSizes.isThermal(paper)) 'paper': paper,
  };
  final data = _parse(await _authPost(
    Uri.parse('$baseUrl/bills/$billId/whatsapp'),
    body: body.isEmpty ? null : jsonEncode(body),
  ));
  return Map<String, dynamic>.from(data as Map);
}

/// Resets the PIN for the user associated with [verifiedToken].
Future<void> resetPin(String verifiedToken, String newPin) async {
  final response = await _post(
    Uri.parse('$baseUrl/reset-pin'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'verified_token': verifiedToken, 'new_pin': newPin}),
  );
  _parse(response);
}

// ---------------------------------------------------------------------------
// Items
// ---------------------------------------------------------------------------

Future<List<dynamic>> getItems({String? search, String? category}) async {
  final params = <String, String>{};
  if (search != null) params['search'] = search;
  if (category != null) params['category'] = category;

  final uri = Uri.parse('$baseUrl/items').replace(queryParameters: params.isEmpty ? null : params);
  return _parse(await _authGet(uri));
}

Future<Map<String, dynamic>> getItemByBarcode(String barcode) async {
  final uri = Uri.parse('$baseUrl/items').replace(queryParameters: {'barcode': barcode});
  return _parse(await _authGet(uri));
}

Future<List<String>> getTopSoldItemIds() async {
  return List<String>.from(_parse(await _authGet(Uri.parse('$baseUrl/items/top-sold'))));
}

Future<List<String>> getCategories() async {
  return List<String>.from(_parse(await _authGet(Uri.parse('$baseUrl/items/categories'))));
}

Future<Map<String, dynamic>> createItem(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/items'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateItem(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/items/$id'), body: jsonEncode(data)));
}

Future<void> deleteItem(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/items/$id')));
}

// --- Item photos (owner-only; customer-facing on the QR menu) --------------

/// One item's current photo URL (null when it has none), for the item form.
Future<String?> getItemImageUrl(String id) async =>
    _parse(await _authGet(Uri.parse('$baseUrl/items/$id')))['image_url'] as String?;

/// Owner-only list of items with their current [image_url]. Used by the Menu
/// Photos screen. [getItems] also carries image_url, for billing thumbnails
/// (Settings → "Show item photos").
Future<List<dynamic>> getItemsWithImages() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/items/with-images')));
}

/// Upload a compressed JPEG for [itemId]. [jpegBytes] must already be resized
/// and compressed on the device. Returns the new image_url (with a cache
/// buster). Sends the raw image bytes, not JSON.
Future<String> uploadItemImage(String itemId, List<int> jpegBytes) async {
  final uri = Uri.parse('$baseUrl/items/$itemId/image');
  final response = await _withAutoRefresh((h) {
    // Override the JSON content-type from _authHeaders with the raw image type;
    // keep the Authorization header.
    final headers = Map<String, String>.from(h)
      ..['Content-Type'] = 'image/jpeg';
    return _put(uri, headers: headers, body: jpegBytes);
  });
  final body = _parse(response) as Map<String, dynamic>;
  return body['image_url'] as String;
}

/// Remove [itemId]'s photo and clear its image_url.
Future<void> deleteItemImage(String itemId) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/items/$itemId/image')));
}

// Variants (sizes) — nested under an item.
Future<Map<String, dynamic>> createVariant(
    String itemId, Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/items/$itemId/variants'),
      body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateVariant(
    String itemId, String variantId, Map<String, dynamic> data) async {
  return _parse(await _authPut(
      Uri.parse('$baseUrl/items/$itemId/variants/$variantId'),
      body: jsonEncode(data)));
}

Future<void> deleteVariant(String itemId, String variantId) async {
  _parse(await _authDelete(
      Uri.parse('$baseUrl/items/$itemId/variants/$variantId')));
}

// ---------------------------------------------------------------------------
// Raw materials (restaurant ingredient inventory) + item recipes (BOM)
// ---------------------------------------------------------------------------

Future<List<dynamic>> getRawMaterials() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/raw-materials')));
}

Future<Map<String, dynamic>> createRawMaterial(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/raw-materials'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateRawMaterial(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/raw-materials/$id'), body: jsonEncode(data)));
}

Future<void> deleteRawMaterial(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/raw-materials/$id')));
}

/// The recipe (raw-material consumption) for a sellable item.
///
/// Pass [variantId] to read one size's recipe instead. An item WITHOUT sizes
/// keeps its recipe on the item; an item WITH sizes carries one per size, and a
/// sized line never falls back to the item's.
Future<List<dynamic>> getItemRecipe(String itemId, {String? variantId}) async {
  final path = variantId == null
      ? '$baseUrl/items/$itemId/recipe'
      : '$baseUrl/items/$itemId/variants/$variantId/recipe';
  return _parse(await _authGet(Uri.parse(path)));
}

/// Replaces one whole recipe — the item's, or [variantId]'s when given. [rows]
/// is a list of `{ raw_material_id, quantity }`.
Future<void> setItemRecipe(String itemId, List<Map<String, dynamic>> rows,
    {String? variantId}) async {
  final path = variantId == null
      ? '$baseUrl/items/$itemId/recipe'
      : '$baseUrl/items/$itemId/variants/$variantId/recipe';
  _parse(await _authPut(Uri.parse(path), body: jsonEncode({'rows': rows})));
}

// ---------------------------------------------------------------------------
// Staff
// ---------------------------------------------------------------------------

Future<List<dynamic>> getStaff() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/staff')));
}

Future<Map<String, dynamic>> createStaff(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/staff'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateStaff(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/staff/$id'), body: jsonEncode(data)));
}

Future<void> deleteStaff(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/staff/$id')));
}

// ---------------------------------------------------------------------------
// Tables
// ---------------------------------------------------------------------------

Future<List<dynamic>> getTables() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/tables')));
}

Future<Map<String, dynamic>> createTable(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/tables'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateTable(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/tables/$id'), body: jsonEncode(data)));
}

Future<void> deleteTable(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/tables/$id')));
}

// Price lists: every role reads them (billing prices from them); only the
// owner writes. Body: { name, adjust_pct, items: [{ item_id, variant_id, price }] }.
Future<List<dynamic>> getPriceLists() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/price-lists')));
}

Future<Map<String, dynamic>> createPriceList(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/price-lists'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updatePriceList(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/price-lists/$id'), body: jsonEncode(data)));
}

Future<void> deletePriceList(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/price-lists/$id')));
}

// Quotations (routes/quotations.js). Body: { customer_name, customer_phone,
// total, snapshot } where snapshot is a Bill-shaped map (Bill.toSnapshotJson).
// Converted by createBill with 'quotation_id'.
Future<List<dynamic>> getQuotations() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/quotations')));
}

Future<Map<String, dynamic>> createQuotation(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/quotations'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateQuotation(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/quotations/$id'), body: jsonEncode(data)));
}

Future<void> deleteQuotation(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/quotations/$id')));
}

/// Regenerate a table's QR token, invalidating the old sticker. Owner-only.
Future<Map<String, dynamic>> rotateTableQr(String id) async {
  return _parse(
      await _authPost(Uri.parse('$baseUrl/tables/$id/qr/rotate')));
}

/// Public customer-ordering base URL (the same host as the API, minus `/api`).
/// A table's QR encodes `$orderBaseUrl/<qr_token>`.
final String orderBaseUrl =
    '${baseUrl.endsWith('/api') ? baseUrl.substring(0, baseUrl.length - 4) : baseUrl}/order';

/// Full customer-menu URL encoded into a table's QR sticker.
String tableOrderUrl(String qrToken) => '$orderBaseUrl/$qrToken';

// ---------------------------------------------------------------------------
// Online store
// ---------------------------------------------------------------------------

/// Public online-store base URL (same host as the API, minus `/api`).
final String storeBaseUrl =
    '${baseUrl.endsWith('/api') ? baseUrl.substring(0, baseUrl.length - 4) : baseUrl}/store';

/// The shareable shop link. One per business, from `businesses.store_token`.
String storeUrl(String storeToken) => '$storeBaseUrl/$storeToken';

/// Is [slug] free to use as this shop's store link?
///
/// Returns `(available, error)` — [error] is a ready-to-show reason when it is
/// not, covering both "badly formed" and "already taken". Advisory only: the
/// profile save re-runs the same checks, so a link claimed by someone else in
/// between is still refused at save time.
Future<({bool available, String? error})> checkStoreLink(String slug) async {
  final r = _parse(await _authGet(Uri.parse(
      '$baseUrl/businesses/store-link/check?slug=${Uri.encodeQueryComponent(slug)}')));
  return (
    available: r['available'] == true,
    error: r['error'] as String?,
  );
}

/// Online orders awaiting a decision, plus anything decided in the last 24h.
Future<List<dynamic>> getOnlineOrders() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/online-orders')));
}

/// Accept an order — this is what creates the draft bill. [paymentVerified] is
/// the owner confirming the customer's UPI reference is real; nothing on the
/// server can check that for them.
Future<Map<String, dynamic>> acceptOnlineOrder(String id,
    {bool paymentVerified = false}) async {
  return _parse(await _authPost(
    Uri.parse('$baseUrl/online-orders/$id/accept'),
    body: jsonEncode({'payment_verified': paymentVerified}),
  ));
}

/// Decline an order. No bill is created; any advance is refunded by the shop.
Future<Map<String, dynamic>> rejectOnlineOrder(String id, String reason) async {
  return _parse(await _authPost(
    Uri.parse('$baseUrl/online-orders/$id/reject'),
    body: jsonEncode({'reason': reason}),
  ));
}

/// Upload the shop's own UPI QR image, shown to customers at checkout.
/// Returns the stored public URL.
Future<String> uploadStorePaymentQr(List<int> jpegBytes) async {
  final uri = Uri.parse('$baseUrl/businesses/store-qr');
  final response = await _withAutoRefresh((h) {
    final headers = Map<String, String>.from(h)..['Content-Type'] = 'image/jpeg';
    return _put(uri, headers: headers, body: jpegBytes);
  });
  final body = _parse(response) as Map<String, dynamic>;
  return body['store_payment_qr_url'] as String;
}

/// Remove the payment QR, so checkout stops asking customers to pay up front.
Future<void> deleteStorePaymentQr() async {
  _parse(await _authDelete(Uri.parse('$baseUrl/businesses/store-qr')));
}

/// Upload the shop logo (owner only). Returns the stored public URL.
Future<String> uploadBusinessLogo(List<int> jpegBytes) async {
  final uri = Uri.parse('$baseUrl/businesses/logo');
  final response = await _withAutoRefresh((h) {
    final headers = Map<String, String>.from(h)..['Content-Type'] = 'image/jpeg';
    return _put(uri, headers: headers, body: jpegBytes);
  });
  final body = _parse(response) as Map<String, dynamic>;
  return body['logo_url'] as String;
}

/// Remove the shop logo (owner only).
Future<void> deleteBusinessLogo() async {
  _parse(await _authDelete(Uri.parse('$baseUrl/businesses/logo')));
}

/// Save shop-wide preferences — any of major_category_order, paper_size,
/// kitchen_paper_size, kitchen_auto_print — so every device (and a reinstall)
/// gets them via [syncBusinessPrefs]. The caller has already saved them on
/// this device; a failure (offline) is only logged.
// ponytail: an offline save isn't retried, so the next sync brings back the
// server's older value. Queue it like offline bills if that bites.
Future<void> saveBusinessPrefs(Map<String, Object> prefs) async {
  try {
    _parse(await _authPut(Uri.parse('$baseUrl/businesses/prefs'),
        body: jsonEncode(prefs)));
  } catch (e) {
    dev.log('Prefs save failed: $e');
  }
}

/// Bring this device's cached preferences in line with the server's (from
/// login or /license). A null field was never saved on the server, so the
/// device keeps its own.
Future<void> syncBusinessPrefs(Map<String, dynamic> data) async {
  final order = data['major_category_order'];
  final businessId = await getBusinessId();
  if (order is List && businessId != null && businessId.isNotEmpty) {
    await saveMajorCategoryOrder(businessId, jsonEncode(order));
  }
  if (data['paper_size'] is String) await savePaperSize(data['paper_size']);
  if (data['kitchen_paper_size'] is String) {
    await saveKitchenPaperSize(data['kitchen_paper_size']);
  }
  // kitchen_auto_print is ignored: which device prints KOTs is that device's
  // own switch (getKotPrinterDevice), never a shop-wide value.
}

/// Bring this device's cached logo in line with the server's [url] and
/// [printLogo] flag (from login, /license or the owner's own change). The
/// bytes are only downloaded when the URL changed — its ?v= stamp changes on
/// every upload. A failed download keeps the old copy; never throws.
Future<void> syncBusinessLogo(String? url, bool printLogo) async {
  await savePrintLogo(printLogo);
  if (url == null || url.isEmpty) return saveLogo(null, null);
  if (url == await getLogoUrl()) return;
  try {
    final origin = baseUrl.endsWith('/api')
        ? baseUrl.substring(0, baseUrl.length - 4)
        : baseUrl;
    final res = await _get(Uri.parse(url.startsWith('http') ? url : '$origin$url'));
    if (res.statusCode == 200) await saveLogo(url, res.bodyBytes);
  } catch (e) {
    dev.log('Logo sync failed: $e');
  }
}

// ---------------------------------------------------------------------------
// Kitchen (restaurant Kitchen Display)
// ---------------------------------------------------------------------------

/// Active orders (draft bills) with per-item kitchen status.
Future<List<dynamic>> getKitchenOrders() async {
  // statuses=delivered: this app understands 'delivered' (older versions get
  // it reported as 'ready' — see routes/kitchen.js).
  return _parse(await _authGet(
      Uri.parse('$baseUrl/kitchen/orders?statuses=delivered')));
}

// KOTs (routes/kitchen.js) — issued by the server, printed by the one device
// switched on as the KOT printer (services/kot_printer.dart).

List<Map<String, dynamic>> _kotList(dynamic body) =>
    List<Map<String, dynamic>>.from(body as List);

/// The KOT printer's queue: unprinted slips, oldest first.
Future<List<Map<String, dynamic>>> getUnprintedKots() async => _kotList(
    _parse(await _authGet(Uri.parse('$baseUrl/kitchen/kots?status=unprinted'))));

/// One held order's KOTs, printed or not.
Future<List<Map<String, dynamic>>> getBillKots(String billId) async =>
    _kotList(_parse(await _authGet(Uri.parse('$baseUrl/kitchen/kots')
        .replace(queryParameters: {'bill_id': billId}))));

/// Claim [id] for printing on [deviceId]. False when another device has it
/// or it is already printed (409) — not an error.
Future<bool> claimKot(String id, String deviceId) async {
  try {
    _parse(await _authPost(Uri.parse('$baseUrl/kitchen/kots/$id/claim'),
        body: jsonEncode({'device_id': deviceId})));
    return true;
  } on ApiException catch (e) {
    if (e.statusCode == 409) return false;
    rethrow;
  }
}

Future<void> markKotPrinted(String id, String deviceId) async {
  _parse(await _authPost(Uri.parse('$baseUrl/kitchen/kots/$id/printed'),
      body: jsonEncode({'device_id': deviceId})));
}

/// Printing failed: release the claim so the next run retries it.
Future<void> markKotFailed(String id, String deviceId) async {
  _parse(await _authPost(Uri.parse('$baseUrl/kitchen/kots/$id/failed'),
      body: jsonEncode({'device_id': deviceId})));
}

/// Put a KOT back in the KOT printer's queue.
Future<void> reprintKot(String id) async {
  _parse(await _authPost(Uri.parse('$baseUrl/kitchen/kots/$id/reprint')));
}

/// Mark a single dish 'ready' or back to 'pending'.
Future<Map<String, dynamic>> markKitchenItem(
    String itemId, String kitchenStatus) async {
  return _parse(await _authPut(
    Uri.parse('$baseUrl/kitchen/items/$itemId'),
    body: jsonEncode({'kitchen_status': kitchenStatus}),
  ));
}

// ---------------------------------------------------------------------------
// Bills
// ---------------------------------------------------------------------------

Future<List<dynamic>> getBills({String? from, String? to, String? search}) async {
  final params = <String, String>{};
  if (from != null) params['from'] = from;
  if (to != null) params['to'] = to;
  if (search != null) params['search'] = search;

  final uri = Uri.parse('$baseUrl/bills').replace(queryParameters: params.isEmpty ? null : params);
  return _parse(await _authGet(uri));
}

Future<Map<String, dynamic>> getBill(String id) async {
  return _parse(await _authGet(Uri.parse('$baseUrl/bills/$id')));
}

/// Open orders (draft bills) that are NOT attached to a table — the queue shown
/// on the Open Orders page.
Future<List<dynamic>> getDraftBills() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/bills/drafts')));
}

Future<Map<String, dynamic>> createBill(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/bills'), body: jsonEncode(data)));
}

// ---------------------------------------------------------------------------
// Credit (udhaari)
// ---------------------------------------------------------------------------

/// Debtor list for the Credit tab — one entry per customer who owes money.
Future<List<dynamic>> getCreditCustomers() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/credit/customers')));
}

/// All unpaid credit bills for one customer (by phone), each with line items.
Future<List<dynamic>> getCreditCustomerBills(String phone) async {
  return _parse(await _authGet(
      Uri.parse('$baseUrl/credit/customers/${Uri.encodeComponent(phone)}/bills')));
}

/// The customer (party) statement for one phone: { customer, opening,
/// closing, total_debit, total_credit, rows } — bills, credit payments and
/// returns with a running balance. [from]/[to] are YYYY-MM-DD.
Future<Map<String, dynamic>> getCustomerStatement(String phone,
    {required String from, required String to}) async {
  final uri = Uri.parse(
          '$baseUrl/credit/customers/${Uri.encodeComponent(phone)}/statement')
      .replace(queryParameters: {'from': from, 'to': to});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// Lightweight outstanding-credit summary for one phone. Returns
/// { outstanding, unpaid_count, bill_ids }. Used on the billing screen.
Future<Map<String, dynamic>> getCreditSummary(String phone) async {
  final data = _parse(await _authGet(Uri.parse(
      '$baseUrl/credit/customers/${Uri.encodeComponent(phone)}/summary')));
  return Map<String, dynamic>.from(data as Map);
}

// ---------------------------------------------------------------------------
// Customers & campaigns (owner only)
// ---------------------------------------------------------------------------

/// One page of customers matching [params] (q, min_visits, max_visits,
/// min_spend, max_spend, recency, offers, sort, dir, limit, offset). Returns
/// { items, total, total_all, total_eligible, offset, limit }; limit=0 gives
/// just the counts.
Future<Map<String, dynamic>> getCustomers(Map<String, String> params) async {
  final data = _parse(await _authGet(
      Uri.parse('$baseUrl/customers').replace(queryParameters: params)));
  return Map<String, dynamic>.from(data as Map);
}

/// Ids of every customer matching [params] who can be messaged — "Select all"
/// across pages without loading them.
Future<List<String>> getCustomerIds(Map<String, String> params) async {
  final data = _parse(await _authGet(
      Uri.parse('$baseUrl/customers/ids').replace(queryParameters: params)));
  return ((data as Map)['ids'] as List).map((e) => e.toString()).toList();
}

/// One page of a customer's finalized bills, newest first, each with line
/// items. Returns { items, total, offset, limit }.
Future<Map<String, dynamic>> getCustomerBills(String customerId,
    {int offset = 0, int limit = 20}) async {
  final data = _parse(await _authGet(Uri.parse(
          '$baseUrl/customers/$customerId/bills')
      .replace(queryParameters: {'offset': '$offset', 'limit': '$limit'})));
  return Map<String, dynamic>.from(data as Map);
}

/// Stop (or resume) sending offers to a customer.
Future<void> setCustomerOptOut(String customerId, bool optedOut) async {
  _parse(await _authPut(
    Uri.parse('$baseUrl/customers/$customerId/opt-out'),
    body: jsonEncode({'opted_out': optedOut}),
  ));
}

/// Queues [message] to the given customers over WhatsApp. Returns
/// { queued, skipped, will_deliver }.
Future<Map<String, dynamic>> sendCustomerMessage(
    List<String> customerIds, String message) async {
  final data = _parse(await _authPost(
    Uri.parse('$baseUrl/customers/message'),
    body: jsonEncode({'customer_ids': customerIds, 'message': message}),
  ));
  return Map<String, dynamic>.from(data as Map);
}

// ---------------------------------------------------------------------------
// Warranties ("Retail & Warranty" shops — cashier/owner for records, owner
// only for field templates and delete)
// ---------------------------------------------------------------------------

/// One page of warranty records matching [params] (q, status, limit, offset).
/// Returns { items, total, offset, limit }.
Future<Map<String, dynamic>> getWarranties(Map<String, String> params) async {
  final data = _parse(await _authGet(
      Uri.parse('$baseUrl/warranties').replace(queryParameters: params)));
  return Map<String, dynamic>.from(data as Map);
}

Future<Map<String, dynamic>> getWarranty(String id) async {
  final data = _parse(await _authGet(Uri.parse('$baseUrl/warranties/$id')));
  return Map<String, dynamic>.from(data as Map);
}

/// Creates a warranty record. [body] matches routes/warranties.js' POST shape
/// (customer_name, customer_phone, item_id, item_name, category,
/// serial_number, purchase_date, warranty_months, extra_data, notes).
Future<Map<String, dynamic>> createWarranty(Map<String, dynamic> body) async {
  final data = _parse(await _authPost(
    Uri.parse('$baseUrl/warranties'),
    body: jsonEncode(body),
  ));
  return Map<String, dynamic>.from(data as Map);
}

Future<Map<String, dynamic>> updateWarranty(
    String id, Map<String, dynamic> body) async {
  final data = _parse(await _authPut(
    Uri.parse('$baseUrl/warranties/$id'),
    body: jsonEncode(body),
  ));
  return Map<String, dynamic>.from(data as Map);
}

Future<void> deleteWarranty(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/warranties/$id')));
}

/// Marks the given credit bills paid in one settlement with [paymentMode].
/// Returns the settled bills (with items) for building a merged receipt.
/// Pays credit bills from the Credit tab, all in [paymentMode]. [payments] is
/// one entry per bill: how much to pay on it (its whole due, or part of it —
/// the bill stays unpaid with the rest owing) and when it was paid (may be
/// back-dated, never before the bill's date). Returns the bills with their
/// payment history.
Future<Map<String, dynamic>> settleCreditBills(
    List<CreditPaymentInput> payments, String paymentMode) async {
  return _parse(await _authPost(
    Uri.parse('$baseUrl/credit/settle'),
    body: jsonEncode({
      'payment_mode': paymentMode,
      'payments': [
        for (final p in payments)
          {
            'bill_id': p.billId,
            'amount': p.amount,
            'paid_at': p.paidAt.toUtc().toIso8601String(),
          },
      ],
    }),
  ));
}

/// One bill's share of a Credit-tab payment, for [settleCreditBills].
typedef CreditPaymentInput = ({String billId, double amount, DateTime paidAt});

/// Sends ONE WhatsApp for a whole Credit-tab payment ([settlementId] from
/// [settleCreditBills]). Same reply shape as [whatsAppBill]: `mode` 'api'
/// (sent server-side) or 'deeplink' (`phone` + `message` to open).
Future<Map<String, dynamic>> whatsAppSettlement(String settlementId) async {
  final data = _parse(await _authPost(
    Uri.parse('$baseUrl/credit/settlements/$settlementId/whatsapp'),
  ));
  return Map<String, dynamic>.from(data as Map);
}

/// Settle a draft bill.
///
/// [paymentMode] is the tender money was actually taken in. A held bill stores
/// whatever was picked when it was parked, so reopening it and settling by a
/// different mode has to say so here — otherwise history, reports and the
/// credit ledger all keep reporting the original one. Omitted, the stored mode
/// stands.
/// [payments] — the parts of a split bill; sent only with paymentMode 'split'.
/// [collect] — old credit bills paid off with this one: bill id → amount. The
/// payment mode / parts then cover this bill AND those amounts; the server
/// pays the old bills first and keeps the rest on this one.
Future<Map<String, dynamic>> finalizeBill(String id,
    {String? paymentMode,
    List<Map<String, dynamic>>? payments,
    Map<String, double>? collect,
    // Warranty details captured at billing time (migration 065) — e.g. a
    // tyre's vehicle KM reading. Covers settling a draft that was held
    // before these were typed in.
    List<Map<String, String>>? warrantyExtraData,
    String? offerId}) async {
  final body = <String, dynamic>{
    if (paymentMode != null) 'payment_mode': paymentMode,
    if (payments != null) 'payments': payments,
    if (collect != null && collect.isNotEmpty)
      'collect': [
        for (final e in collect.entries)
          {'bill_id': e.key, 'amount': e.value},
      ],
    if (warrantyExtraData != null && warrantyExtraData.isNotEmpty)
      'warranty_extra_data': warrantyExtraData,
  };
  return _parse(await _authPut(
    Uri.parse('$baseUrl/bills/$id/finalize'),
    body: body.isEmpty ? null : jsonEncode(body),
  ));
}

/// Pay after print: the draft's bill was printed without a payment mode and
/// handed over. Its table shows as billed until it is finalized.
Future<Map<String, dynamic>> markBillPrinted(String id) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/bills/$id/mark-printed')));
}

/// Seats an open order at a free table, or moves it to another one. 409 when
/// the table already has an open order.
Future<Map<String, dynamic>> moveBillToTable(String id, String tableId) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/bills/$id/table'),
      body: jsonEncode({'table_id': tableId})));
}

Future<Map<String, dynamic>> addItemsToBill(String id, List<Map<String, dynamic>> items) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/bills/$id/add-items'), body: jsonEncode({'items': items})));
}

Future<Map<String, dynamic>> updateBillItems(
  String id,
  List<Map<String, dynamic>> items, {
  String? customerName,
  String? customerPhone,
  String? customerAddress,
  String? customerGstin,
  String? customerBirthday,
  String? customerAnniversary,
  double? discountAmount,
  /// Replaces the draft's additional charges when non-null (an empty list
  /// clears them); null leaves whatever the draft already carries.
  List<Map<String, dynamic>>? additionalCharges,
  /// The bill's price list id, or null for default prices. Left out (the
  /// default) the draft keeps whatever list it already has.
  Object? priceListId = _keepPriceList,
  /// A Hold: the kitchen gets a KOT for what changed. Settling leaves it off.
  bool sendKot = false,
  /// Why lines the kitchen already had were taken off — on the cancel KOT.
  String? cancelReason,
}) async {
  return _parse(await _authPut(
    Uri.parse('$baseUrl/bills/$id/update-items'),
    body: jsonEncode({
      'items': items,
      if (customerName != null) 'customer_name': customerName,
      if (customerPhone != null) 'customer_phone': customerPhone,
      if (customerAddress != null) 'customer_address': customerAddress,
      if (customerGstin != null) 'customer_gstin': customerGstin,
      if (customerBirthday != null) 'customer_birthday': customerBirthday,
      if (customerAnniversary != null)
        'customer_anniversary': customerAnniversary,
      if (discountAmount != null) 'discount_amount': discountAmount,
      if (sendKot) 'send_kot': true,
      if (cancelReason != null) 'cancel_reason': cancelReason,
      if (additionalCharges != null) 'additional_charges': additionalCharges,
      if (!identical(priceListId, _keepPriceList)) 'price_list_id': priceListId,
    }),
  ));
}

const _keepPriceList = Object();

/// [reason] (History's void dialog) rides as a query param — DELETE has no
/// body. The server stores it and prints it on the cancel KOT.
Future<void> voidBill(String id, {String? reason}) async {
  final uri = Uri.parse('$baseUrl/bills/$id').replace(
      queryParameters:
          reason == null || reason.isEmpty ? null : {'reason': reason});
  _parse(await _authDelete(uri));
}

// Sales returns (credit notes) on a settled bill.
Future<List<Map<String, dynamic>>> getReturns(String billId) async =>
    List<Map<String, dynamic>>.from(
        _parse(await _authGet(Uri.parse('$baseUrl/bills/$billId/returns'))) as List);

Future<Map<String, dynamic>> createReturn(String billId, Map<String, dynamic> data) async =>
    _parse(await _authPost(Uri.parse('$baseUrl/bills/$billId/returns'), body: jsonEncode(data)))
        as Map<String, dynamic>;

Future<void> deleteReturn(String billId, String returnId) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/bills/$billId/returns/$returnId')));
}

// ---------------------------------------------------------------------------
// License
// ---------------------------------------------------------------------------

Future<Map<String, dynamic>> getLicense() async {
  // ?v= tells the server which build this user runs (admin dashboard). A
  // failed lookup just leaves it off — never block the license check on it.
  String v = '';
  try {
    final info = await PackageInfo.fromPlatform();
    v = '?v=${Uri.encodeQueryComponent('${info.version}+${info.buildNumber}')}';
  } catch (_) {}
  final body = _parse(await _authGet(Uri.parse('$baseUrl/license$v')));
  return _asJsonMap(body, statusCode: 200);
}

// ---------------------------------------------------------------------------
// Reports
// ---------------------------------------------------------------------------

Future<Map<String, dynamic>> getTodayReport() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/reports/today')));
}

Future<Map<String, dynamic>> getReportSummary({required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/summary')
      .replace(queryParameters: {'from': from, 'to': to});
  return _parse(await _authGet(uri));
}

/// Last-7-days net sales per day, independent of the report period filter.
/// [date] is the device's local today (YYYY-MM-DD) so the window is correct
/// for non-UTC timezones. Returns { days: [{day, revenue}, …] } (7 entries).
Future<Map<String, dynamic>> getWeeklySales({String? date}) async {
  final uri = Uri.parse('$baseUrl/reports/weekly-sales').replace(
      queryParameters: date != null ? {'date': date} : null);
  final data = _parse(await _authGet(uri));
  return Map<String, dynamic>.from(data as Map);
}

/// GSTR-1 outward-supplies summary for a filing period.
///
/// Bills carry no buyer GSTIN, so every sale is B2C: the response has a
/// consolidated rate-wise `b2cs` list and an `hsn` summary, with no B2B
/// (invoice-wise) section. [from]/[to] are YYYY-MM-DD, inclusive.
Future<Map<String, dynamic>> getGstr1Report(
    {required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/gstr1')
      .replace(queryParameters: {'from': from, 'to': to});
  final data = _parse(await _authGet(uri));
  return Map<String, dynamic>.from(data as Map);
}

/// GSTR-2 — ITC summary of recorded purchases for a filing period.
///
/// Not a filed return (GSTR-2 was suspended in 2017); it is the inward-supply
/// summary used to reconcile against GSTR-2B and to fill GSTR-3B Table 4.
Future<Map<String, dynamic>> getGstr2Report(
    {required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/gstr2')
      .replace(queryParameters: {'from': from, 'to': to});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// GSTR-3B — the summary return that IS still filed monthly.
Future<Map<String, dynamic>> getGstr3bReport(
    {required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/gstr3b')
      .replace(queryParameters: {'from': from, 'to': to});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// The month's GST reports pack — b2b, b2cs, cdnr, hsn(b2b/b2c), docs,
/// GSTR-3B detailed, reconciliation, issues and the GSTR-1 portal JSON.
/// [month] is YYYY-MM.
Future<Map<String, dynamic>> getGstPack(String month) async {
  final uri = Uri.parse('$baseUrl/reports/gst-pack')
      .replace(queryParameters: {'month': month});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// Opening / closing stock per tracked item or size for [from]..[to].
Future<Map<String, dynamic>> getStockSummary(
    {required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/stock-summary')
      .replace(queryParameters: {'from': from, 'to': to});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// One item (or size) day by day: opening, in, out, closing.
Future<Map<String, dynamic>> getStockDaily(
    {required String from,
    required String to,
    String? itemId,
    String? variantId}) async {
  final uri = Uri.parse('$baseUrl/reports/stock-daily').replace(queryParameters: {
    'from': from,
    'to': to,
    if (itemId != null) 'item_id': itemId,
    if (variantId != null) 'variant_id': variantId,
  });
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// Net profit per item or size (sell price minus purchase-bill cost).
Future<Map<String, dynamic>> getItemProfit(
    {required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/item-profit')
      .replace(queryParameters: {'from': from, 'to': to});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// Any report page (backend routes/report_pages.js):
/// { summary, series, rows } for [from]..[to].
Future<Map<String, dynamic>> getReport(String name,
    {required String from, required String to}) async {
  final uri = Uri.parse('$baseUrl/reports/$name')
      .replace(queryParameters: {'from': from, 'to': to});
  return Map<String, dynamic>.from(_parse(await _authGet(uri)) as Map);
}

/// Reconcile a GSTR-2B statement against recorded vendor bills.
///
/// [invoices] is the pre-parsed portal data: the app extracts it on-device so
/// the payload stays small (the server body limit is 100KB, and a raw 2B file
/// can be several MB).
Future<Map<String, dynamic>> reconcileGstr2b({
  required String from,
  required String to,
  required List<Map<String, dynamic>> invoices,
}) async {
  final body = jsonEncode({'from': from, 'to': to, 'invoices': invoices});
  return Map<String, dynamic>.from(
      _parse(await _authPost(Uri.parse('$baseUrl/reports/gstr2b/reconcile'),
          body: body)) as Map);
}

/// Past customers matching [q] (a partial name or phone), for the billing
/// screen's autocomplete. Returns [] for queries shorter than 2 characters.
Future<List<Map<String, dynamic>>> searchCustomers(String q,
    {int limit = 8}) async {
  final uri = Uri.parse('$baseUrl/bills/customers/search')
      .replace(queryParameters: {'q': q, 'limit': '$limit'});
  final rows = _parse(await _authGet(uri)) as List;
  return rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

/// Charge descriptions this business has used on past bills (Delivery,
/// Packaging, ...), most-used first.
Future<List<ChargeSuggestion>> getChargeSuggestions({int limit = 20}) async {
  final uri = Uri.parse('$baseUrl/bills/charges/suggestions')
      .replace(queryParameters: {'limit': '$limit'});
  final rows = _parse(await _authGet(uri)) as List;
  return rows
      .map((e) => ChargeSuggestion.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}

// ---------------------------------------------------------------------------
// Vendor bills (purchase invoices)
// ---------------------------------------------------------------------------

Future<List<dynamic>> getVendorBills(
    {String? from, String? to, String? vendor, String? paymentStatus}) async {
  final params = <String, String>{};
  if (from != null) params['from'] = from;
  if (to != null) params['to'] = to;
  if (vendor != null && vendor.isNotEmpty) params['vendor'] = vendor;
  if (paymentStatus != null) params['payment_status'] = paymentStatus;
  final uri = Uri.parse('$baseUrl/vendor-bills')
      .replace(queryParameters: params.isEmpty ? null : params);
  return _parse(await _authGet(uri));
}

Future<Map<String, dynamic>> getVendorBill(String id) async =>
    Map<String, dynamic>.from(
        _parse(await _authGet(Uri.parse('$baseUrl/vendor-bills/$id'))) as Map);

Future<Map<String, dynamic>> createVendorBill(Map<String, dynamic> data) async =>
    Map<String, dynamic>.from(_parse(await _authPost(
        Uri.parse('$baseUrl/vendor-bills'), body: jsonEncode(data))) as Map);

/// A size's (or plain item's) open stock batches, oldest first — the
/// purchase form's "add to batch" picker.
Future<List<Map<String, dynamic>>> getStockBatches(
    {String? itemId, String? variantId}) async {
  final uri = Uri.parse('$baseUrl/stock-batches').replace(queryParameters: {
    if (variantId != null) 'variant_id': variantId else 'item_id': itemId!,
  });
  return (_parse(await _authGet(uri)) as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
}

/// Batch nos. used before, newest first: {code, received_date, items, open}.
Future<List<Map<String, dynamic>>> getBatchCodes() async =>
    (_parse(await _authGet(Uri.parse('$baseUrl/stock-batches/codes'))) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

/// Per-batch profit (owner): [status] 'open', 'settled' or 'all'.
Future<List<Map<String, dynamic>>> getStockBatchReport(String status) async =>
    (_parse(await _authGet(
            Uri.parse('$baseUrl/stock-batches/report?status=$status'))) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

Future<Map<String, dynamic>> updateVendorBill(
        String id, Map<String, dynamic> data) async =>
    Map<String, dynamic>.from(_parse(await _authPut(
        Uri.parse('$baseUrl/vendor-bills/$id'), body: jsonEncode(data))) as Map);

Future<void> deleteVendorBill(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/vendor-bills/$id')));
}

/// Distinct vendors seen on past bills, for the entry form's autocomplete.
Future<List<dynamic>> getVendors() async =>
    _parse(await _authGet(Uri.parse('$baseUrl/vendor-bills/vendors')));

/// Whether this shop may scan bills (admin switch + server set up), and how
/// many of this month's free scans are used: {enabled, used, limit}.
Future<Map<String, dynamic>> getPurchaseScanStatus() async =>
    Map<String, dynamic>.from(_parse(
        await _authGet(Uri.parse('$baseUrl/vendor-bills/scan/status'))) as Map);

/// Send a supplier bill (JPEG/PNG/WebP/PDF bytes) to be read by AI. Returns
/// {scan_id, draft, warnings, scans_used, scans_limit}; nothing is saved.
///
/// Bypasses the shared request plumbing on purpose: reading a bill takes
/// 10–60 s, past the 15 s [_requestTimeout], and its "couldn't read" 502 /
/// "not set up" 503 are answers about the BILL, not a server outage — through
/// [_logResponse] they would flip the whole app to offline.
Future<Map<String, dynamic>> scanPurchaseBill(
    List<int> bytes, String contentType) async {
  final uri = Uri.parse('$baseUrl/vendor-bills/scan');
  final response = await _withAutoRefresh((h) async {
    final headers = Map<String, String>.from(h)..['Content-Type'] = contentType;
    _logRequest('POST', uri, headers, body: '<${bytes.length} bytes>');
    // Above the server's worst case (2 AI attempts × 90 s, purchaseScan.js):
    // giving up first would show an error for a scan the server still counts.
    final r = await http
        .post(uri, headers: headers, body: bytes)
        .timeout(const Duration(minutes: 4));
    dev.log('${r.statusCode} POST ${uri.path}', name: 'API');
    return r;
  });
  return Map<String, dynamic>.from(_parse(response) as Map);
}

/// The original bill file a vendor bill was scanned from.
Future<List<int>> vendorBillAttachmentBytes(String id) async {
  final response =
      await _authGet(Uri.parse('$baseUrl/vendor-bills/$id/attachment'));
  if (response.statusCode != 200) _parse(response); // throws ApiException
  return response.bodyBytes;
}

// ---------------------------------------------------------------------------
// Expenses
// ---------------------------------------------------------------------------

Future<List<dynamic>> getExpenses({String? from, String? to, String? category}) async {
  final params = <String, String>{};
  if (from != null) params['from'] = from;
  if (to != null) params['to'] = to;
  if (category != null) params['category'] = category;
  final uri = Uri.parse('$baseUrl/expenses')
      .replace(queryParameters: params.isEmpty ? null : params);
  return _parse(await _authGet(uri));
}

Future<Map<String, dynamic>> createExpense(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/expenses'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateExpense(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/expenses/$id'), body: jsonEncode(data)));
}

Future<void> deleteExpense(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/expenses/$id')));
}

// ---------------------------------------------------------------------------
// Recurring Expenses
// ---------------------------------------------------------------------------

Future<List<dynamic>> getRecurringExpenses() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/expenses/recurring')));
}

Future<Map<String, dynamic>> createRecurringExpense(Map<String, dynamic> data) async {
  return _parse(await _authPost(Uri.parse('$baseUrl/expenses/recurring'), body: jsonEncode(data)));
}

Future<Map<String, dynamic>> updateRecurringExpense(String id, Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/expenses/recurring/$id'), body: jsonEncode(data)));
}

Future<void> deleteRecurringExpense(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/expenses/recurring/$id')));
}

Future<List<String>> getExpenseCategories() async {
  return List<String>.from(_parse(await _authGet(Uri.parse('$baseUrl/expenses/categories'))));
}

// ---------------------------------------------------------------------------
// Business profile
// ---------------------------------------------------------------------------

Future<Map<String, dynamic>> getBusinessProfile() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/businesses/profile')));
}

Future<Map<String, dynamic>> updateBusinessProfile(Map<String, dynamic> data) async {
  return _parse(await _authPut(Uri.parse('$baseUrl/businesses/profile'), body: jsonEncode(data)));
}

// ---------------------------------------------------------------------------
// Health check
// ---------------------------------------------------------------------------

/// Returns true if the backend is reachable and the DB is connected (a healthy
/// 200). Used by the startup gate where we need the server able to serve data.
/// The app's ONE reachability check — startup and recovery both use it.
///
/// Returns true only if the server is actually HEALTHY (/health returns 200 —
/// the DB is up and it can serve data). Used for connectivity RECOVERY: we go
/// "online" only when requests will actually succeed, so a server that responds
/// with a 5xx (up, but its database is down) keeps the app OFFLINE and the user
/// keeps billing offline instead of hitting failures. A socket error/timeout
/// (no internet, or server unreachable) also returns false.
///
/// A 429 is the exception: it is proof the server answered, so the network is
/// fine and we are online. Treating it as "offline" used to start the recovery
/// poll, which hammered /health and kept the limit exhausted — the app rate-
/// limiting itself into a permanent offline state.
Future<bool> checkReachable() async {
  try {
    final response = await _get(Uri.parse('$baseUrl/health'))
        .timeout(const Duration(seconds: 5));
    return response.statusCode == 200 || response.statusCode == 429;
  } catch (_) {
    return false;
  }
}

// ---------------------------------------------------------------------------
// FCM tokens
// ---------------------------------------------------------------------------

Future<void> registerFcmToken(String token) async {
  _parse(await _authPost(
    Uri.parse('$baseUrl/fcm/token'),
    body: jsonEncode({'token': token}),
  ));
}

Future<void> deleteFcmToken(String token) async {
  _parse(await _authPost(
    Uri.parse('$baseUrl/fcm/token/remove'),
    body: jsonEncode({'token': token}),
  ));
}

/// This user's own notification switches:
/// `{notify_low_stock: bool, notify_online_orders: bool}`.
Future<Map<String, dynamic>> getNotifyPrefs() async {
  return _parse(await _authGet(Uri.parse('$baseUrl/fcm/prefs')));
}

Future<void> updateNotifyPrefs(Map<String, bool> prefs) async {
  _parse(await _authPut(
    Uri.parse('$baseUrl/fcm/prefs'),
    body: jsonEncode(prefs),
  ));
}

// ---------------------------------------------------------------------------
// Loyalty, automatic messages, campaigns, vouchers (owner screens)
// ---------------------------------------------------------------------------

/// Saves a customer's birthday / anniversary ('YYYY-MM-DD') and notes. A null
/// value clears that field.
Future<void> updateCustomerProfile(String customerId,
    {String? birthday, String? anniversary, String? notes}) async {
  _parse(await _authPut(
    Uri.parse('$baseUrl/customers/$customerId'),
    body: jsonEncode(
        {'birthday': birthday, 'anniversary': anniversary, 'notes': notes}),
  ));
}

Future<Map<String, dynamic>> getLoyaltySettings() async => Map<String, dynamic>.from(
    _parse(await _authGet(Uri.parse('$baseUrl/loyalty/settings'))) as Map);

Future<Map<String, dynamic>> saveLoyaltySettings(
        Map<String, dynamic> settings) async =>
    Map<String, dynamic>.from(_parse(await _authPut(
        Uri.parse('$baseUrl/loyalty/settings'),
        body: jsonEncode(settings))) as Map);

/// Latest points-ledger rows (newest first) for one customer.
Future<List<dynamic>> getLoyaltyLedger(String customerId) async {
  final data = _parse(
      await _authGet(Uri.parse('$baseUrl/loyalty/customers/$customerId')));
  return List<dynamic>.from((data as Map)['ledger'] as List);
}

/// Owner adds (+) or removes (−) points by hand. Returns the new balance.
Future<int> adjustLoyaltyPoints(
    String customerId, int points, String note) async {
  final data = _parse(await _authPost(
    Uri.parse('$baseUrl/loyalty/customers/$customerId/adjust'),
    body: jsonEncode({'points': points, 'note': note}),
  ));
  return ((data as Map)['balance'] as num).toInt();
}

Future<Map<String, dynamic>> getEngagementSettings() async =>
    Map<String, dynamic>.from(
        _parse(await _authGet(Uri.parse('$baseUrl/engagement/settings'))) as Map);

Future<void> saveEngagementSettings(Map<String, dynamic> settings) async {
  _parse(await _authPut(Uri.parse('$baseUrl/engagement/settings'),
      body: jsonEncode(settings)));
}

/// The last automatic messages sent: [{ kind, status, created_at, name, phone }].
Future<List<dynamic>> getEngagementActivity() async {
  final data = _parse(await _authGet(Uri.parse('$baseUrl/engagement/activity')));
  return List<dynamic>.from((data as Map)['items'] as List);
}

/// Campaign drafts: { items: [{ id, name, message, audience, status, count }] }.
Future<Map<String, dynamic>> getCampaigns() async => Map<String, dynamic>.from(
    _parse(await _authGet(Uri.parse('$baseUrl/engagement/campaigns'))) as Map);

Future<void> createCampaign(String name, String message, String audience) async {
  _parse(await _authPost(Uri.parse('$baseUrl/engagement/campaigns'),
      body: jsonEncode(
          {'name': name, 'message': message, 'audience': audience})));
}

Future<void> updateCampaign(
    String id, String name, String message, String audience) async {
  _parse(await _authPut(Uri.parse('$baseUrl/engagement/campaigns/$id'),
      body: jsonEncode(
          {'name': name, 'message': message, 'audience': audience})));
}

Future<void> deleteCampaign(String id) async {
  _parse(await _authDelete(Uri.parse('$baseUrl/engagement/campaigns/$id')));
}

/// How many customers a campaign audience group reaches.
Future<int> getAudienceCount(String group) async {
  final data = _parse(await _authGet(Uri.parse('$baseUrl/engagement/audience')
      .replace(queryParameters: {'group': group})));
  return ((data as Map)['count'] as num).toInt();
}

/// Unused discount vouchers for a customer phone, best first.
Future<List<Map<String, dynamic>>> getOffers(String phone) async {
  final data = _parse(await _authGet(
      Uri.parse('$baseUrl/offers').replace(queryParameters: {'phone': phone})));
  return ((data as Map)['offers'] as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
}
