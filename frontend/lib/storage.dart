import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/secure_store_backup_stub.dart'
    if (dart.library.io) 'services/secure_store_backup_io.dart' as backup;

/// Print paper-size options and helpers. The stored value is one of these
/// string constants; `mm58`/`mm80`/`mm112` print thermal ESC/POS, `a5`/`a4`
/// generate a PDF invoice via the OS print dialog.
class PaperSizes {
  static const String mm58  = 'mm58';
  static const String mm80  = 'mm80';
  static const String mm112 = 'mm112';
  static const String a5    = 'a5';
  static const String a4    = 'a4';

  static const List<String> all = [mm58, mm80, mm112, a5, a4];

  /// True for the ESC/POS thermal roll sizes (as opposed to the PDF page sizes).
  static bool isThermal(String size) =>
      size == mm58 || size == mm80 || size == mm112;

  /// Printable dot-width for a thermal size @ 203dpi: 58mm = 384, 80mm = 576,
  /// 112mm (4 inch, 104mm print area) = 832. Defaults to 80mm for any
  /// non-thermal value.
  static int thermalDots(String size) =>
      size == mm58 ? 384 : size == mm112 ? 832 : 576;
}

// ---------------------------------------------------------------------------
// SecureStore — the ONE FlutterSecureStorage the app uses, with every call
// run strictly one after another.
//
// Why: on Windows, flutter_secure_storage keeps every key in a single DPAPI-
// encrypted file, and each write is load-whole-file → change one key →
// rewrite-whole-file, with no locking. Two overlapping calls (the license
// cache writes 8 keys at once; login writes both tokens at once; API calls
// read the token meanwhile) either lose each other's keys, or a read lands on
// a half-written file — which the plugin treats as corrupt and DELETES,
// wiping the tokens. Next launch finds no session: "logged out on restart".
// Serializing all access through one queue removes the race on every
// platform; the cost is microseconds per call. A kill mid-write is handled by
// the backup in secure_store_backup_io.dart.
// ---------------------------------------------------------------------------

class SecureStore {
  SecureStore._();
  static final SecureStore instance = SecureStore._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    wOptions: WindowsOptions(),
  );

  Future<void> _tail = Future.value();
  bool _checkedLive = false;

  /// Runs [op] after every previously queued call has finished. A failing call
  /// is reported to its own caller only and never blocks the queue.
  ///
  /// Serializing alone is not enough on Windows: the app can still be killed
  /// mid-write, tearing the file (see secure_store_backup_io.dart). So a call
  /// that fails is retried once from the last good backup, and every write
  /// refreshes that backup.
  Future<T> _serial<T>(Future<T> Function() op, {bool mutates = false}) {
    final result = _tail.then((_) async {
      if (!_checkedLive) {
        _checkedLive = true;
        // A torn file deleted by the plugin on an earlier run.
        if (await backup.liveMissing()) await backup.restore('file missing');
      }
      T value;
      try {
        value = await op();
      } catch (e) {
        if (!await backup.restore(e)) rethrow;
        value = await op();
      }
      if (mutates) {
        try {
          await backup.snapshot();
        } catch (e) {
          debugPrint('[SECURE] backup failed: $e'); // never fail the write
        }
      }
      return value;
    });
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<String?> read({required String key}) =>
      _serial(() => _storage.read(key: key));

  Future<void> write({required String key, required String value}) =>
      _serial(() => _storage.write(key: key, value: value), mutates: true);

  Future<void> delete({required String key}) =>
      _serial(() => _storage.delete(key: key), mutates: true);

  Future<void> deleteAll() =>
      _serial(() => _storage.deleteAll(), mutates: true);
}

// ---------------------------------------------------------------------------
// AuthStorage — single access point for all session persistence.
//
// Security split:
//   flutter_secure_storage  →  access_token, refresh_token
//     • Android: EncryptedSharedPreferences (AES-256, key in Android Keystore)
//     • iOS/macOS: Keychain
//     • Windows: DPAPI
//     • Web: localStorage (no OS keystore available on web)
//
//   SharedPreferences  →  everything else (user name, role, business info)
//     Non-credential metadata; no security benefit from encrypting.
// ---------------------------------------------------------------------------

class AuthStorage {
  AuthStorage._();
  static final AuthStorage instance = AuthStorage._();

  static final _secure = SecureStore.instance;

  // Secure storage keys
  static const _keyAccessToken  = 'access_token';
  static const _keyRefreshToken = 'refresh_token';

  // SharedPreferences keys
  static const _keyUserId           = 'user_id';
  static const _keyUserName         = 'user_name';
  static const _keyUserPhone        = 'user_phone';
  static const _keyUserRole         = 'user_role';
  static const _keyBusinessId       = 'business_id';
  static const _keyBusinessName     = 'business_name';
  static const _keyBusinessType     = 'business_type';
  static const _keyInventoryEnabled = 'inventory_enabled';
  static const _keyWarrantyEnabled  = 'warranty_enabled';
  static const _keyHasBarcodeScanner = 'has_barcode_scanner';
  static const _keyGstEnabled       = 'gst_enabled';
  static const _keyRoundOffEnabled  = 'round_off_enabled';
  static const _keyShowItemNo       = 'show_item_no';
  static const _keyQuotationsEnabled = 'quotations_enabled';
  // Owner's lock (migration 076): false = only the owner may edit a line's
  // price or give a discount. Absent (sessions saved before it) = allowed.
  static const _keyStaffCanEditPrice = 'staff_can_edit_price';
  // "Maintain batches" (migration 079): purchase cost per lot, shown while
  // billing. Absent (sessions saved before it) = off.
  static const _keyBatchTracking = 'batch_tracking_enabled';
  // May staff see purchase cost while billing? Absent = yes (as before).
  static const _keyStaffSeeCost = 'staff_see_cost';
  // Online store master switch. Cached in the session so the shell knows
  // whether to poll the online-order queue at all, without a profile fetch
  // (which is owner-only — a cashier could never answer the question).
  static const _keyStoreEnabled     = 'store_enabled';
  // Admin entitlement for Customers & campaigns (subscriptions.allow_customers).
  // Absent on sessions saved before it existed — read as enabled.
  static const _keyCustomersEnabled = 'customers_enabled';
  // Cached GST invoice details, refreshed whenever the business profile is
  // fetched — used so the thermal receipt can print GSTIN even offline.
  static const _keyGstNumber        = 'gst_number';
  static const _keyBusinessAddress  = 'business_address';
  // Shop's contact number, printed under the address so a customer holding the
  // receipt can call about an order or a return.
  static const _keyBusinessPhone    = 'business_phone';
  static const _keyDefaultSacCode   = 'default_sac_code';
  // FSSAI license number — printed on the receipt for food businesses when set.
  static const _keyFssaiNumber      = 'fssai_number';
  // Offline bill numbering: 'INV-<deviceTag>-<seq>' e.g. INV-a7f4-0001.
  //   • _keyDeviceTag — a 4-char random tag generated ONCE per install, so two
  //     devices billing offline never produce the same number.
  //   • _keyOfflineSeq — a monotonic counter (4 digits, grows past 9999 —
  //     never wraps, a repeat would fail the unique bill_number on sync) that
  //     persists across offline sessions and continues where it left off.
  //     From FY 2027-28 each financial year gets its own counter
  //     ('offline_bill_seq_27') and number: '27ABCD-0001'.
  // The number is kept as-is on sync (it's printed and given to the customer),
  // so it must be globally unique — the device tag guarantees that.
  static const _keyDeviceTag        = 'offline_device_tag';
  static const _keyOfflineSeq       = 'offline_bill_seq';
  // Chosen print paper size: 'mm58' | 'mm80' | 'mm112' | 'a5' | 'a4'. Defaults to 'mm80'
  // (current behaviour). 'mm58'/'mm80'/'mm112' print thermal ESC/POS; 'a5'/'a4' generate
  // a PDF invoice via the OS print dialog.
  static const _keyPaperSize        = 'paper_size';
  // Kitchen (KOT) printing. Independent of the billing paper size above: the
  // kitchen commonly runs a second, narrower roll, and a shop that prints
  // A4 invoices still wants a thermal ticket for the cooks.
  // This device is the shop's KOT printer (per device, never synced: the shop
  // has one or two, and a waiter's phone must not start claiming slips).
  static const _keyKotPrinterDevice = 'kot_printer_device';
  // Keep the KOT printer's screen on so it doesn't sleep and stop printing.
  static const _keyKotKeepAwake = 'kot_keep_awake';
  // Random id naming this install to the server when it claims a KOT.
  static const _keyDeviceId = 'device_id';
  static const _keyKitchenPaperSize = 'kitchen_paper_size';
  static const _keyRecentNetworkPrinters = 'recent_network_printers';
  // Ad-hoc warranty/extra-detail labels typed on the spot (e.g. "Vehicle",
  // "IMEI"), newest first — offered as suggestions so a label typed once
  // doesn't need retyping on the next bill. Business-specific vocabulary, so
  // it's cleared on logout like the rest of the session (unlike the printer
  // list above, which is per-device).
  static const _keyWarrantyLabelSuggestions = 'warranty_label_suggestions';

  // -------------------------------------------------------------------------
  // Write
  // -------------------------------------------------------------------------

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String userId,
    required String userName,
    String? userPhone,
    required String userRole,
    required String businessId,
    required String businessName,
    required String businessType,
    bool inventoryEnabled = false,
    bool warrantyEnabled = false,
    bool hasBarcodeScanner = false,
    bool gstEnabled = false,
    bool roundOffEnabled = false,
    bool showItemNo = false,
    bool quotationsEnabled = false,
    bool staffCanEditPrice = true,
    bool batchTrackingEnabled = false,
    bool staffSeeCost = true,
    bool storeEnabled = false,
    bool customersEnabled = true,
  }) async {
    // Tokens go to secure storage
    await Future.wait([
      _secure.write(key: _keyAccessToken, value: accessToken),
      _secure.write(key: _keyRefreshToken, value: refreshToken),
    ]);

    // Metadata goes to shared prefs
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_keyUserId, userId),
      prefs.setString(_keyUserName, userName),
      prefs.setString(_keyUserPhone, userPhone ?? ''),
      prefs.setString(_keyUserRole, userRole),
      prefs.setString(_keyBusinessId, businessId),
      prefs.setString(_keyBusinessName, businessName),
      prefs.setString(_keyBusinessType, businessType),
      prefs.setBool(_keyInventoryEnabled, inventoryEnabled),
      prefs.setBool(_keyWarrantyEnabled, warrantyEnabled),
      prefs.setBool(_keyHasBarcodeScanner, hasBarcodeScanner),
      prefs.setBool(_keyGstEnabled, gstEnabled),
      prefs.setBool(_keyRoundOffEnabled, roundOffEnabled),
      prefs.setBool(_keyShowItemNo, showItemNo),
      prefs.setBool(_keyQuotationsEnabled, quotationsEnabled),
      prefs.setBool(_keyStaffCanEditPrice, staffCanEditPrice),
      prefs.setBool(_keyBatchTracking, batchTrackingEnabled),
      prefs.setBool(_keyStaffSeeCost, staffSeeCost),
      prefs.setBool(_keyStoreEnabled, storeEnabled),
      prefs.setBool(_keyCustomersEnabled, customersEnabled),
    ]);
  }

  Future<void> updateBusinessName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBusinessName, name);
  }

  /// Update a cached business flag in the session so its provider reflects the
  /// change immediately (without waiting for a re-login).
  Future<void> updateInventoryEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyInventoryEnabled, enabled);
  }

  Future<void> updateWarrantyEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyWarrantyEnabled, enabled);
  }

  Future<void> updateHasBarcodeScanner(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHasBarcodeScanner, enabled);
  }

  Future<void> updateGstEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyGstEnabled, enabled);
  }

  Future<void> updateRoundOffEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRoundOffEnabled, enabled);
  }

  Future<void> updateShowItemNo(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShowItemNo, enabled);
  }

  Future<void> updateQuotationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyQuotationsEnabled, enabled);
  }

  Future<void> updateStaffCanEditPrice(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyStaffCanEditPrice, enabled);
  }

  Future<void> updateBatchTracking(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyBatchTracking, enabled);
  }

  Future<void> updateStaffSeeCost(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyStaffSeeCost, enabled);
  }

  Future<void> updateStoreEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyStoreEnabled, enabled);
  }

  Future<void> updateCustomersEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCustomersEnabled, enabled);
  }

  /// Cache the GST invoice details from the business profile so the thermal
  /// receipt can print the GSTIN / address / default SAC even without a live
  /// profile fetch. Values are cleared (empty string) when not set.
  Future<void> saveGstProfile({
    String? gstNumber,
    String? businessAddress,
    String? businessPhone,
    String? defaultSacCode,
    String? fssaiNumber,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_keyGstNumber, gstNumber ?? ''),
      prefs.setString(_keyBusinessAddress, businessAddress ?? ''),
      prefs.setString(_keyBusinessPhone, businessPhone ?? ''),
      prefs.setString(_keyDefaultSacCode, defaultSacCode ?? ''),
      prefs.setString(_keyFssaiNumber, fssaiNumber ?? ''),
    ]);
  }

  Future<Map<String, String>> getGstProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'gst_number': prefs.getString(_keyGstNumber) ?? '',
      'business_address': prefs.getString(_keyBusinessAddress) ?? '',
      'business_phone': prefs.getString(_keyBusinessPhone) ?? '',
      'default_sac_code': prefs.getString(_keyDefaultSacCode) ?? '',
      'fssai_number': prefs.getString(_keyFssaiNumber) ?? '',
    };
  }

  // Shop logo, cached as bytes so receipts can print it offline. logo_url is
  // the server path it was downloaded from (with its ?v= stamp), so a re-sync
  // only downloads again when the owner actually changed the logo.
  static const _keyLogoUrl = 'logo_url';
  static const _keyLogoB64 = 'logo_b64';
  static const _keyPrintLogo = 'print_logo';

  Future<String?> getLogoUrl() async =>
      (await SharedPreferences.getInstance()).getString(_keyLogoUrl);

  /// Store the downloaded logo for [url], or clear both when [url] is null.
  Future<void> saveLogo(String? url, List<int>? bytes) async {
    final prefs = await SharedPreferences.getInstance();
    if (url == null || bytes == null) {
      await prefs.remove(_keyLogoUrl);
      await prefs.remove(_keyLogoB64);
      return;
    }
    await prefs.setString(_keyLogoB64, base64Encode(bytes));
    await prefs.setString(_keyLogoUrl, url);
  }

  Future<Uint8List?> getLogoBytes() async {
    final b64 = (await SharedPreferences.getInstance()).getString(_keyLogoB64);
    return b64 == null ? null : base64Decode(b64);
  }

  Future<void> savePrintLogo(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_keyPrintLogo, on);

  Future<bool> getPrintLogo() async =>
      (await SharedPreferences.getInstance()).getBool(_keyPrintLogo) ?? false;

  // Charge-description suggestions (Delivery, Packaging, ...) cached per
  // business as a JSON list, so the billing screen can offer them instantly
  // and while offline. Keyed by business so a different login on the same
  // device never sees another shop's charges.
  static String _keyChargeSuggestions(String businessId) =>
      'charge_suggestions_$businessId';

  // Major-category display order — the device's copy of the shop-wide order
  // (businesses.major_category_order), refreshed by syncBusinessPrefs. The
  // paper sizes and kitchen auto-print below are cached the same way. Stored
  // as a JSON string list; the provider owns decoding it and merging in majors
  // this device has never seen before. Keyed by business for the same reason
  // as charge suggestions above.
  static String _keyMajorCategoryOrder(String businessId) =>
      'major_category_order_$businessId';

  Future<void> saveMajorCategoryOrder(String businessId, String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMajorCategoryOrder(businessId), json);
  }

  Future<String?> getMajorCategoryOrder(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyMajorCategoryOrder(businessId));
  }

  // How often this device has settled bills in each payment mode, as a JSON
  // map mode → count. The billing screen's "+" (add a payment) picks the
  // most-used mode not already on the bill. Per device and per business: it
  // describes this counter's habits.
  static String _keyPaymentModeUse(String businessId) =>
      'payment_mode_use_$businessId';

  Future<void> savePaymentModeUse(String businessId, String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPaymentModeUse(businessId), json);
  }

  Future<String?> getPaymentModeUse(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPaymentModeUse(businessId));
  }

  // Price lists (Party, Wholesale, ...) as the raw GET /price-lists JSON, so
  // billing can still price from them offline. Per business, like the rest.
  static String _keyPriceLists(String businessId) => 'price_lists_$businessId';

  Future<void> savePriceLists(String businessId, String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPriceLists(businessId), json);
  }

  Future<String?> getPriceLists(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPriceLists(businessId));
  }

  Future<void> saveChargeSuggestions(String businessId, String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyChargeSuggestions(businessId), json);
  }

  Future<String?> getChargeSuggestions(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyChargeSuggestions(businessId));
  }

  /// A stable 4-char UPPERCASE tag unique to THIS install, generated once and
  /// reused. Embedded in offline bill numbers so two devices billing offline
  /// never produce the same number. Letters only, without the look-alike I and
  /// O, so it reads apart from the year and counter around it ('27ABCD-0001').
  /// Existing installs keep their saved tag, digits and all, upper-cased on
  /// read (no regeneration — that would break the number's continuity).
  Future<String> getDeviceTag() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_keyDeviceTag);
    if (existing != null && existing.isNotEmpty) return existing.toUpperCase();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    final rng = Random.secure();
    final tag = List.generate(4, (_) => chars[rng.nextInt(chars.length)]).join();
    await prefs.setString(_keyDeviceTag, tag);
    return tag;
  }

  /// Builds the next OFFLINE bill number: `INV-<deviceTag>-<seq>`, e.g.
  /// 'INV-a7f4-0001'. The counter persists and continues across offline
  /// sessions. This number is kept verbatim when the bill later syncs — it's
  /// printed and handed to the customer, so it must not change; the device tag
  /// keeps it globally unique. From FY 2027-28 (IST, from 1 April) the counter
  /// restarts each year and the number is `<yy><tag>-<seq>`, '27ABCD-0001':
  /// no 'INV' (the tag already marks it offline, and the business prefix
  /// can't push it past GST's 16 characters), and the leading year digits keep
  /// stripBillPrefix from cutting it down to a bare '0001' that would look like
  /// the server's bill (server bills: 'INV-27-0001', see billNumber.js).
  Future<String> nextOfflineBillNumber() async {
    final prefs = await SharedPreferences.getInstance();
    final tag = await getDeviceTag();
    final fy = financialYearTag(DateTime.now());
    final key = fy == null ? _keyOfflineSeq : '${_keyOfflineSeq}_$fy';
    final next = (prefs.getInt(key) ?? 0) + 1;
    await prefs.setInt(key, next);
    return offlineBillNumber(fy, tag, next);
  }

  /// 'INV-AB12-0001' before FY 2027-28 (fy null), '27ABCD-0001' from it.
  static String offlineBillNumber(String? fy, String tag, int seq) {
    final n = seq.toString().padLeft(4, '0');
    return fy == null ? 'INV-$tag-$n' : '$fy$tag-$n';
  }

  /// The FY's 2-digit start year in IST ('27' for Apr 2027 – Mar 2028), or
  /// null before FY 2027-28, when bills carry no year.
  static String? financialYearTag(DateTime now) {
    final ist = now.toUtc().add(const Duration(minutes: 330));
    final fy = ist.month < 4 ? ist.year - 1 : ist.year;
    return fy >= 2027 ? (fy % 100).toString().padLeft(2, '0') : null;
  }

  Future<void> savePaperSize(String size) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPaperSize, size);
  }

  /// The chosen print paper size, defaulting to 80mm thermal.
  Future<String> getPaperSize() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_keyPaperSize);
    return PaperSizes.all.contains(s) ? s! : PaperSizes.mm80;
  }

  Future<void> saveKotPrinterDevice(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyKotPrinterDevice, on);
  }

  /// Whether this device prints the shop's KOTs. Off by default — a device
  /// that has never set up a kitchen printer must not start claiming slips.
  Future<bool> getKotPrinterDevice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyKotPrinterDevice) ?? false;
  }

  Future<void> saveKotKeepAwake(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyKotKeepAwake, on);
  }

  /// Keep the screen on while this device is the KOT printer. On by default:
  /// a printer that dozes off prints nothing until someone wakes it.
  Future<bool> getKotKeepAwake() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyKotKeepAwake) ?? true;
  }

  /// This install's id, made on first use. Not a hardware id — only tells the
  /// server which device holds a KOT claim.
  Future<String> getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_keyDeviceId);
    if (id != null) return id;
    final rnd = Random.secure();
    final made = List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await prefs.setString(_keyDeviceId, made);
    return made;
  }

  Future<void> saveKitchenPaperSize(String size) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyKitchenPaperSize, size);
  }

  /// Kitchen roll width. Thermal only — a KOT is a slip torn off at the pass,
  /// so the A5/A4 PDF path the billing size allows is meaningless here and an
  /// A4 value left over from the billing setting must never leak in.
  Future<String> getKitchenPaperSize() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_keyKitchenPaperSize);
    return (s != null && PaperSizes.isThermal(s)) ? s : PaperSizes.mm80;
  }

  /// Wi-Fi/LAN printer addresses ("ip:port") added on this device, newest
  /// first — offered as one-tap fills in the add-printer dialog so an IP is
  /// typed once, not every time.
  Future<List<String>> getRecentNetworkPrinters() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_keyRecentNetworkPrinters) ?? const [];
  }

  Future<void> rememberNetworkPrinter(String address) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getStringList(_keyRecentNetworkPrinters) ?? const [];
    await prefs.setStringList(_keyRecentNetworkPrinters,
        [address, ...previous.where((a) => a != address)].take(5).toList());
  }

  /// Ad-hoc extra-detail labels typed before, newest first.
  Future<List<String>> getWarrantyLabelSuggestions() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_keyWarrantyLabelSuggestions) ?? const [];
  }

  /// Remembers [labels] (ad-hoc labels just used on a saved bill/warranty
  /// record) so they're offered as suggestions next time — same
  /// newest-first, deduped, capped pattern as [rememberNetworkPrinter].
  /// Dedup is case-insensitive so "Vehicle" and "vehicle" collapse to one
  /// suggestion (keeping whichever casing was typed most recently).
  Future<void> rememberWarrantyLabels(Iterable<String> labels) async {
    final toAdd = labels.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (toAdd.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getStringList(_keyWarrantyLabelSuggestions) ?? const [];
    final merged = [...toAdd.reversed, ...previous];
    final seen = <String>{};
    final deduped = <String>[];
    for (final label in merged) {
      if (seen.add(label.toLowerCase())) deduped.add(label);
    }
    await prefs.setStringList(
        _keyWarrantyLabelSuggestions, deduped.take(20).toList());
  }

  Future<void> saveAccessToken(String accessToken) =>
      _secure.write(key: _keyAccessToken, value: accessToken);

  Future<void> saveRefreshToken(String refreshToken) =>
      _secure.write(key: _keyRefreshToken, value: refreshToken);

  // -------------------------------------------------------------------------
  // Read
  // -------------------------------------------------------------------------

  Future<String?> getAccessToken() => _secure.read(key: _keyAccessToken);

  Future<String?> getRefreshToken() => _secure.read(key: _keyRefreshToken);

  Future<String?> getBusinessId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBusinessId);
  }

  Future<String?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserId);
  }

  /// The session as the app sees it — prefs only. Deliberately does NOT touch
  /// secure storage: whether someone is logged in must not hinge on a token
  /// read succeeding at startup (requests read the token themselves).
  Future<Map<String, dynamic>> getSession() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'user_id'          : prefs.getString(_keyUserId),
      'user_name'        : prefs.getString(_keyUserName),
      'user_phone'       : prefs.getString(_keyUserPhone),
      'user_role'        : prefs.getString(_keyUserRole),
      'business_id'      : prefs.getString(_keyBusinessId),
      'business_name'    : prefs.getString(_keyBusinessName),
      'business_type'    : prefs.getString(_keyBusinessType),
      'inventory_enabled': prefs.getBool(_keyInventoryEnabled) ?? false,
      'warranty_enabled' : prefs.getBool(_keyWarrantyEnabled) ?? false,
      'has_barcode_scanner': prefs.getBool(_keyHasBarcodeScanner) ?? false,
      'gst_enabled'      : prefs.getBool(_keyGstEnabled) ?? false,
      'round_off_enabled': prefs.getBool(_keyRoundOffEnabled) ?? false,
      'show_item_no'     : prefs.getBool(_keyShowItemNo) ?? false,
      'quotations_enabled': prefs.getBool(_keyQuotationsEnabled) ?? false,
      'staff_can_edit_price': prefs.getBool(_keyStaffCanEditPrice) ?? true,
      'batch_tracking_enabled': prefs.getBool(_keyBatchTracking) ?? false,
      'staff_see_cost': prefs.getBool(_keyStaffSeeCost) ?? true,
      'store_enabled'    : prefs.getBool(_keyStoreEnabled) ?? false,
      'customers_enabled': prefs.getBool(_keyCustomersEnabled) ?? true,
    };
  }

  // -------------------------------------------------------------------------
  // Clear — wipes both stores completely on logout
  // -------------------------------------------------------------------------

  /// Prefs keys that are device preferences, not session data. These are read
  /// back and restored after the wipe so logging out doesn't reset them.
  /// The printer hardware on this device doesn't change with who is signed in,
  /// so the chosen printers ('active_printer' / 'kitchen_printer', owned by
  /// PrinterService), paper sizes, the KOT printer switches and the device
  /// id survive too.
  static const _keysSurvivingLogout = [
    'app_language',
    'active_printer',
    'kitchen_printer',
    _keyPaperSize,
    _keyKitchenPaperSize,
    _keyKotPrinterDevice,
    _keyKotKeepAwake,
    _keyDeviceId,
    _keyRecentNetworkPrinters,
  ];

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    final preserved = <String, Object>{
      for (final key in _keysSurvivingLogout)
        if (prefs.get(key) != null) key: prefs.get(key)!,
    };

    await Future.wait([
      _secure.deleteAll(),
      prefs.clear(),
    ]);

    for (final MapEntry(:key, :value) in preserved.entries) {
      switch (value) {
        case String v:
          await prefs.setString(key, v);
        case bool v:
          await prefs.setBool(key, v);
        case List v:
          await prefs.setStringList(key, v.cast<String>());
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Top-level shims — keep existing call sites working without changes.
// All delegate to AuthStorage.instance.
// ---------------------------------------------------------------------------

Future<void> saveSession({
  required String accessToken,
  required String refreshToken,
  required String userId,
  required String userName,
  String? userPhone,
  required String userRole,
  required String businessId,
  required String businessName,
  required String businessType,
  bool inventoryEnabled = false,
  bool warrantyEnabled = false,
  bool hasBarcodeScanner = false,
  bool gstEnabled = false,
  bool roundOffEnabled = false,
  bool showItemNo = false,
  bool quotationsEnabled = false,
  bool staffCanEditPrice = true,
  bool batchTrackingEnabled = false,
  bool staffSeeCost = true,
  bool storeEnabled = false,
  bool customersEnabled = true,
}) => AuthStorage.instance.saveSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: userId,
      userName: userName,
      userPhone: userPhone,
      userRole: userRole,
      businessId: businessId,
      businessName: businessName,
      businessType: businessType,
      inventoryEnabled: inventoryEnabled,
      warrantyEnabled: warrantyEnabled,
      hasBarcodeScanner: hasBarcodeScanner,
      gstEnabled: gstEnabled,
      roundOffEnabled: roundOffEnabled,
      showItemNo: showItemNo,
      quotationsEnabled: quotationsEnabled,
      staffCanEditPrice: staffCanEditPrice,
      batchTrackingEnabled: batchTrackingEnabled,
      staffSeeCost: staffSeeCost,
      storeEnabled: storeEnabled,
      customersEnabled: customersEnabled,
    );

Future<void> updateBusinessName(String name)   => AuthStorage.instance.updateBusinessName(name);
Future<String?> getToken()                     => AuthStorage.instance.getAccessToken();
Future<String?> getRefreshToken()              => AuthStorage.instance.getRefreshToken();
Future<void>    saveAccessToken(String token)  => AuthStorage.instance.saveAccessToken(token);
Future<Map<String, dynamic>> getSession()      => AuthStorage.instance.getSession();
Future<String?> getBusinessId()                => AuthStorage.instance.getBusinessId();
Future<String?> getUserId()                    => AuthStorage.instance.getUserId();
Future<void>    clearSession()                 => AuthStorage.instance.clearSession();
Future<String?> getLogoUrl()                   => AuthStorage.instance.getLogoUrl();
Future<void>    saveLogo(String? url, List<int>? bytes) => AuthStorage.instance.saveLogo(url, bytes);
Future<Uint8List?> getLogoBytes()              => AuthStorage.instance.getLogoBytes();
Future<void>    savePrintLogo(bool on)         => AuthStorage.instance.savePrintLogo(on);
Future<bool>    getPrintLogo()                 => AuthStorage.instance.getPrintLogo();
Future<void>    saveCachedChargeSuggestions(String businessId, String json) =>
    AuthStorage.instance.saveChargeSuggestions(businessId, json);
Future<String?> getCachedChargeSuggestions(String businessId) =>
    AuthStorage.instance.getChargeSuggestions(businessId);
Future<void>    saveMajorCategoryOrder(String businessId, String json) =>
    AuthStorage.instance.saveMajorCategoryOrder(businessId, json);
Future<String?> getMajorCategoryOrder(String businessId) =>
    AuthStorage.instance.getMajorCategoryOrder(businessId);
Future<void>    saveCachedPriceLists(String businessId, String json) =>
    AuthStorage.instance.savePriceLists(businessId, json);
Future<String?> getCachedPriceLists(String businessId) =>
    AuthStorage.instance.getPriceLists(businessId);
Future<void>    savePaymentModeUse(String businessId, String json) =>
    AuthStorage.instance.savePaymentModeUse(businessId, json);
Future<String?> getPaymentModeUse(String businessId) =>
    AuthStorage.instance.getPaymentModeUse(businessId);
Future<String>  nextOfflineBillNumber()        => AuthStorage.instance.nextOfflineBillNumber();
Future<String>  getDeviceTag()                 => AuthStorage.instance.getDeviceTag();
Future<void>    savePaperSize(String size)     => AuthStorage.instance.savePaperSize(size);
Future<String>  getPaperSize()                 => AuthStorage.instance.getPaperSize();
Future<void>    saveKotPrinterDevice(bool on)  => AuthStorage.instance.saveKotPrinterDevice(on);
Future<bool>    getKotPrinterDevice()          => AuthStorage.instance.getKotPrinterDevice();
Future<void>    saveKotKeepAwake(bool on)      => AuthStorage.instance.saveKotKeepAwake(on);
Future<bool>    getKotKeepAwake()              => AuthStorage.instance.getKotKeepAwake();
Future<String>  getDeviceId()                  => AuthStorage.instance.getDeviceId();
Future<void>    saveKitchenPaperSize(String s) => AuthStorage.instance.saveKitchenPaperSize(s);
Future<String>  getKitchenPaperSize()          => AuthStorage.instance.getKitchenPaperSize();
Future<List<String>> getRecentNetworkPrinters() => AuthStorage.instance.getRecentNetworkPrinters();
Future<void>    rememberNetworkPrinter(String address) =>
    AuthStorage.instance.rememberNetworkPrinter(address);
Future<List<String>> getWarrantyLabelSuggestions() =>
    AuthStorage.instance.getWarrantyLabelSuggestions();
Future<void>    rememberWarrantyLabels(Iterable<String> labels) =>
    AuthStorage.instance.rememberWarrantyLabels(labels);
Future<void>    updateInventoryEnabled(bool e) => AuthStorage.instance.updateInventoryEnabled(e);
Future<void>    updateWarrantyEnabled(bool e)  => AuthStorage.instance.updateWarrantyEnabled(e);
Future<void>    updateHasBarcodeScanner(bool e) => AuthStorage.instance.updateHasBarcodeScanner(e);
Future<void>    updateGstEnabled(bool e)       => AuthStorage.instance.updateGstEnabled(e);
Future<void>    updateRoundOffEnabled(bool e)  => AuthStorage.instance.updateRoundOffEnabled(e);
Future<void>    updateShowItemNo(bool e)       => AuthStorage.instance.updateShowItemNo(e);
Future<void>    updateQuotationsEnabled(bool e) => AuthStorage.instance.updateQuotationsEnabled(e);
Future<void>    updateStaffCanEditPrice(bool e) => AuthStorage.instance.updateStaffCanEditPrice(e);
Future<void>    updateBatchTracking(bool e)    => AuthStorage.instance.updateBatchTracking(e);
Future<void>    updateStaffSeeCost(bool e)     => AuthStorage.instance.updateStaffSeeCost(e);
Future<void>    updateStoreEnabled(bool e)     => AuthStorage.instance.updateStoreEnabled(e);
Future<void>    updateCustomersEnabled(bool e) => AuthStorage.instance.updateCustomersEnabled(e);
Future<void>    saveGstProfile({String? gstNumber, String? businessAddress, String? businessPhone, String? defaultSacCode, String? fssaiNumber}) =>
    AuthStorage.instance.saveGstProfile(gstNumber: gstNumber, businessAddress: businessAddress, businessPhone: businessPhone, defaultSacCode: defaultSacCode, fssaiNumber: fssaiNumber);
Future<Map<String, String>> getGstProfile()    => AuthStorage.instance.getGstProfile();
