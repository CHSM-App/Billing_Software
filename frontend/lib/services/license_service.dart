import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint, kIsWeb;
import '../api.dart';
import '../storage.dart';
import '../utils/platform_utils.dart' show isDesktopDevice;
import 'bill_settings.dart';

// ---------------------------------------------------------------------------
// LicenseStatus — result of a license check
// ---------------------------------------------------------------------------

enum LicenseState {
  /// Subscription active, within offline limit — allow app
  allowed,
  /// Subscription active, offline limit exceeded but within grace period
  /// — allow app but show warning banner
  grace,
  /// Offline limit + grace both exceeded — hard block until online
  blockedOffline,
  /// Subscription expired or suspended — hard block
  blockedSubscription,
  /// No subscription row yet (pending review) — hard block
  blockedPending,
  /// This business isn't allowed to use the app on the current device type
  /// (mobile vs desktop, per the subscription's allow_mobile/allow_desktop) —
  /// hard block. Going online can't fix it; it's an entitlement mismatch.
  blockedDevice,
}

class LicenseStatus {
  final LicenseState state;
  final int? daysUntilExpiry;      // for warning banner
  final int? graceDaysRemaining;   // how many grace days left
  /// The subscription's actual expiry date — set on [LicenseState.allowed] and
  /// [LicenseState.grace] so the Profile screen can show "Active till DATE"
  /// without re-deriving it from [daysUntilExpiry] (which is truncated days,
  /// not the real timestamp).
  final DateTime? expiresAt;
  /// Platform-admin kill switch for the online store (subscriptions.
  /// allow_online_store, migration 039) — separate from the OWNER's own
  /// businesses.store_enabled toggle. Only meaningful on [LicenseState.allowed]
  /// / [LicenseState.grace]: a blocked state never lets the user reach
  /// Settings anyway, so it is not threaded through the block logic at all —
  /// unlike allowMobile/allowDesktop this never changes [state] itself.
  /// Defaults true so an unset/never-cached value never hides the feature.
  final bool allowOnlineStore;
  /// True when the check failed because the local session (access/refresh
  /// token) is invalid or unreadable rather than because the device is
  /// offline. Callers should send the user to the login screen instead of
  /// showing an "offline"/"go online" message, since reconnecting can't fix
  /// a corrupted or expired local session.
  final bool sessionInvalid;

  /// The caller's role as the SERVER sees it right now, or null when offline
  /// (nothing was fetched) or the user row is gone.
  ///
  /// A role lives inside the 8-hour access token and is never re-checked, so a
  /// kitchen user demoted to captain kept the Kitchen screen — and kept taking
  /// orders — until that token expired. Callers compare this with the cached
  /// session role and end the session when they differ.
  final String? currentRole;

  /// False once an owner disables this staff account. Defaults true so an
  /// offline check — which fetches nothing — never locks anyone out.
  final bool accountActive;

  const LicenseStatus(
    this.state, {
    this.daysUntilExpiry,
    this.graceDaysRemaining,
    this.expiresAt,
    this.allowOnlineStore = true,
    this.sessionInvalid = false,
    this.currentRole,
    this.accountActive = true,
  });
}

// ---------------------------------------------------------------------------
// LicenseService
// ---------------------------------------------------------------------------

class LicenseService {
  LicenseService._();
  static final LicenseService instance = LicenseService._();

  // The shared, serialized store — never a second FlutterSecureStorage. On
  // Windows both would write the same file, and this cache's 8 parallel writes
  // were racing (and wiping) the login tokens. See [SecureStore].
  static final _secure = SecureStore.instance;

  // Keys in secure storage
  static const _keyStatus           = 'lic_status';
  static const _keyExpiresAt        = 'lic_expires_at';
  static const _keyMaxOfflineDays   = 'lic_max_offline_days';
  static const _keyGracePeriodDays  = 'lic_grace_period_days';
  static const _keyVerifiedAt       = 'lic_verified_at';
  static const _keyAllowMobile      = 'lic_allow_mobile';
  static const _keyAllowDesktop     = 'lic_allow_desktop';
  static const _keyAllowOnlineStore = 'lic_allow_online_store';

  // -------------------------------------------------------------------------
  // check() — call on every app startup after login
  //
  // If online:  fetch from server, update local cache, evaluate state
  // If offline: use cached data, evaluate against last_verified_at
  // -------------------------------------------------------------------------
  Future<LicenseStatus> check({required bool isOnline}) async {
    // Always try the online check first. `isOnline` is only a hint derived from a
    // DB-dependent /health probe with a short timeout, which false-negatives on a
    // slow/cold database even when the network and the license endpoint are fine
    // — that was falsely blocking users with "Go Online to Continue". _checkOnline
    // fetches the real license and, only if that request itself fails, falls back
    // to the cached offline evaluation. So attempting it is safe regardless of the
    // hint; we skip it only when we already know we're offline AND have a cache to
    // evaluate against.
    if (isOnline) return await _checkOnline();

    // Offline hint: if we have never cached a license there is nothing to evaluate
    // offline, so still try online once (the health probe may simply have timed
    // out). Otherwise trust the cache.
    // Guarded: secure storage throws when it cannot decrypt (Windows DPAPI key
    // rotated, Android keystore lost after a device-to-device restore). An
    // unreadable store is the same as no cache — fall through to the online
    // attempt, which fails cleanly instead of taking startup down with it.
    bool hasCache;
    try {
      hasCache = (await _secure.read(key: _keyVerifiedAt)) != null;
    } catch (e) {
      debugPrint('[LICENSE] cache probe failed: $e');
      hasCache = false;
    }
    if (!hasCache) return await _checkOnline();
    return await _checkOffline();
  }

  /// The cached license only — no network. Startup opens straight into the app
  /// on `allowed` and leaves the online check to the shell; anything else goes
  /// through [check]. Never throws (see [_checkOffline]).
  Future<LicenseStatus> checkCached() => _checkOffline();

  // Last error message — shown on the blocked screen when online check fails
  String? lastOnlineError;

  /// Legal terms (GET /license). True only for an owner who has not accepted
  /// the server's current version. A notifier, because many screens run the
  /// license check (startup, login, resume, Settings…): main_shell LISTENS and
  /// shows TermsAcceptScreen whenever it turns true, whoever fetched it.
  /// Only an online check can raise it; offline, nobody is asked.
  final termsRequired = ValueNotifier<bool>(false);
  String? termsVersion;

  Future<LicenseStatus> _checkOnline() async {
    lastOnlineError = null;
    try {
      final data = await getLicense();
      // Absent (older backend, or the flow switched off) → never ask.
      // Version first: a listener reacting to termsRequired reads it.
      termsVersion = data['terms_version'] as String?;
      termsRequired.value =
          data['terms_required'] == true && termsVersion != null;
      // ignore: avoid_print
      print('[LICENSE] server response: $data');

      // Device-access flags. Absent (older backend) → default allowed so we
      // never block on a field the server didn't send.
      final allowMobile  = data['allow_mobile']  as bool? ?? true;
      final allowDesktop = data['allow_desktop'] as bool? ?? true;
      final allowOnlineStore = data['allow_online_store'] as bool? ?? true;
      final currentRole = data['current_role'] as String?;
      final accountActive = data['account_active'] as bool? ?? true;

      // Save to secure storage
      await Future.wait([
        _secure.write(key: _keyStatus,          value: data['status'] as String),
        _secure.write(key: _keyExpiresAt,        value: data['expires_at'] as String),
        _secure.write(key: _keyMaxOfflineDays,   value: '${data['max_offline_days']}'),
        _secure.write(key: _keyGracePeriodDays,  value: '${data['grace_period_days']}'),
        _secure.write(key: _keyVerifiedAt,       value: data['verified_at'] as String),
        _secure.write(key: _keyAllowMobile,      value: allowMobile  ? '1' : '0'),
        _secure.write(key: _keyAllowDesktop,     value: allowDesktop ? '1' : '0'),
        _secure.write(key: _keyAllowOnlineStore, value: allowOnlineStore ? '1' : '0'),
      ]);

      // The effective online-store switch, refreshed on every open/resume. The
      // session cache is otherwise only written at login, so an owner toggle
      // flipped in the DB / on another device, or an admin revoking the
      // feature, never reached this device until the next re-login. Absent
      // (older backend) → leave the cached value alone rather than guessing.
      if (data['store_enabled'] is bool) {
        await updateStoreEnabled(data['store_enabled'] as bool);
      }
      // Same for the admin's Customers & campaigns switch (migration 048).
      if (data['allow_customers'] is bool) {
        await updateCustomersEnabled(data['allow_customers'] as bool);
      }
      // Shop logo + print opt-in: how an owner's change reaches staff devices.
      if (data['print_logo'] is bool) {
        await syncBusinessLogo(
            data['logo_url'] as String?, data['print_logo'] as bool);
      }
      // Shop-wide category order + printer options, same reason.
      await syncBusinessPrefs(data);
      // The owner's Quotations switch, same reason.
      if (data['quotations_enabled'] is bool) {
        await updateQuotationsEnabled(data['quotations_enabled'] as bool);
      }
      // The owner's staff price/discount lock, same reason.
      if (data['staff_can_edit_price'] is bool) {
        await updateStaffCanEditPrice(data['staff_can_edit_price'] as bool);
      }
      // The owner's "Maintain batches" switch, same reason.
      if (data['batch_tracking_enabled'] is bool) {
        await updateBatchTracking(data['batch_tracking_enabled'] as bool);
      }
      if (data['staff_see_cost'] is bool) {
        await updateStaffSeeCost(data['staff_see_cost'] as bool);
      }
      // Billing Setup, same reason. No key (older backend) = left alone.
      await BillSettings.sync(data);

      final result = _evaluate(
        status:          data['status'] as String,
        expiresAt:       DateTime.parse(data['expires_at'] as String),
        maxOfflineDays:  data['max_offline_days'] as int,
        gracePeriodDays: data['grace_period_days'] as int,
        verifiedAt:      DateTime.parse(data['verified_at'] as String),
        allowMobile:     allowMobile,
        allowDesktop:    allowDesktop,
        allowOnlineStore: allowOnlineStore,
        currentRole: currentRole,
        accountActive: accountActive,
      );

      // If server says blocked, clear local cache so offline fallback also blocks
      if (result.state == LicenseState.blockedSubscription ||
          result.state == LicenseState.blockedPending) {
        await clear();
      }

      return result;
    } on ApiException catch (e) {
      if (e.statusCode == 403) {
        final body = e.serverMessage ?? '';
        if (body.contains('no_subscription')) {
          return const LicenseStatus(LicenseState.blockedPending);
        }
        return const LicenseStatus(LicenseState.blockedSubscription);
      }
      // 401 means the access token was rejected and the auto-refresh in
      // api.dart also failed to recover it (refresh token expired, revoked,
      // or — on Windows — unreadable because the DPAPI-encrypted secure
      // storage blob was corrupted/rotated). None of those are fixed by
      // going online, so flag it distinctly instead of falling into the
      // "offline too long" bucket.
      if (e.statusCode == 401) {
        lastOnlineError = 'Server error (${e.statusCode}): ${e.message}';
        final offlineResult = await _checkOffline();
        return LicenseStatus(
          offlineResult.state,
          daysUntilExpiry: offlineResult.daysUntilExpiry,
          graceDaysRemaining: offlineResult.graceDaysRemaining,
          sessionInvalid: true,
        );
      }
      // Other API error (500 etc.) — store error and fall back to cached
      lastOnlineError = 'Server error (${e.statusCode}): ${e.message}';
      return await _checkOffline();
    } catch (e) {
      // Network error — store error and fall back to cached.
      lastOnlineError = e.toString();
      final offlineResult = await _checkOffline();

      // Distinguish a genuine network outage from a lost local credential.
      // On Windows the DPAPI-backed secure store can become unreadable (blob
      // rotated/corrupted, profile moved) while the SharedPreferences session
      // metadata survives — so the app looks "logged in" but every request
      // fails auth. Going online can never fix that, yet the user would be
      // stuck on the "Go Online to Continue" screen forever. Detect it: if the
      // refresh token can't be read, flag the session invalid so the caller
      // routes to the login screen instead.
      if (!await _hasReadableRefreshToken()) {
        return LicenseStatus(
          offlineResult.state,
          daysUntilExpiry: offlineResult.daysUntilExpiry,
          graceDaysRemaining: offlineResult.graceDaysRemaining,
          sessionInvalid: true,
        );
      }
      return offlineResult;
    }
  }

  /// True when a refresh token is present and readable in secure storage.
  /// Returns false both when the token is genuinely absent and when the
  /// secure store throws trying to decrypt it (the Windows DPAPI failure).
  Future<bool> _hasReadableRefreshToken() async {
    try {
      final token = await getRefreshToken();
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Evaluate the cached license with no network.
  ///
  /// NOTHING in here may throw. It is called from inside [check]'s catch
  /// blocks, and [check] is awaited by the startup future that the splash
  /// screen waits on — a throw here has nowhere to go and leaves the app on the
  /// logo forever. Every failure resolves to [LicenseState.blockedOffline]
  /// instead: a screen the user can actually act on.
  Future<LicenseStatus> _checkOffline() async {
    try {
      return await _checkOfflineUnsafe();
    } catch (e) {
      debugPrint('[LICENSE] offline cache unreadable: $e');
      return const LicenseStatus(LicenseState.blockedOffline);
    }
  }

  Future<LicenseStatus> _checkOfflineUnsafe() async {
    final values = await Future.wait([
      _secure.read(key: _keyStatus),
      _secure.read(key: _keyExpiresAt),
      _secure.read(key: _keyMaxOfflineDays),
      _secure.read(key: _keyGracePeriodDays),
      _secure.read(key: _keyVerifiedAt),
      _secure.read(key: _keyAllowMobile),
      _secure.read(key: _keyAllowDesktop),
      _secure.read(key: _keyAllowOnlineStore),
    ]);

    final status          = values[0];
    final expiresAtStr    = values[1];
    final maxOfflineDays  = int.tryParse(values[2] ?? '') ?? 30;
    final gracePeriodDays = int.tryParse(values[3] ?? '') ?? 5;
    final verifiedAtStr   = values[4];
    // Absent cache (old install, never fetched) → default allowed, so a missing
    // value never locks the user out of their own device.
    final allowMobile     = values[5] != '0';
    final allowDesktop    = values[6] != '0';
    // Absent (never cached) defaults open, same as allowMobile/allowDesktop.
    final allowOnlineStore = values[7] != '0';

    // Device-access is enforced FIRST — before the "no license cache" bailout —
    // so a forbidden device is blocked even when we're offline and the rest of
    // the license cache is missing. The device policy is a local fact once known.
    if (_deviceForbidden(allowMobile: allowMobile, allowDesktop: allowDesktop)) {
      return const LicenseStatus(LicenseState.blockedDevice);
    }

    // No cached license at all — never verified online
    if (status == null || expiresAtStr == null || verifiedAtStr == null) {
      return const LicenseStatus(LicenseState.blockedOffline);
    }

    return _evaluate(
      status:          status,
      expiresAt:       DateTime.parse(expiresAtStr),
      maxOfflineDays:  maxOfflineDays,
      gracePeriodDays: gracePeriodDays,
      verifiedAt:      DateTime.parse(verifiedAtStr),
      allowMobile:     allowMobile,
      allowDesktop:    allowDesktop,
      allowOnlineStore: allowOnlineStore,
    );
  }

  LicenseStatus _evaluate({
    required String status,
    required DateTime expiresAt,
    required int maxOfflineDays,
    required int gracePeriodDays,
    required DateTime verifiedAt,
    bool allowMobile = true,
    bool allowDesktop = true,
    bool allowOnlineStore = true,
    String? currentRole,
    bool accountActive = true,
  }) {
    // Device-access entitlement — checked first because it's independent of the
    // subscription's time/status. "Desktop" = Windows native or web; everything
    // else (Android/iOS) is mobile. A forbidden device is a hard block that
    // going online can't fix.
    final onDesktop = kIsWeb || isDesktopDevice;
    if (onDesktop && !allowDesktop) {
      return const LicenseStatus(LicenseState.blockedDevice);
    }
    if (!onDesktop && !allowMobile) {
      return const LicenseStatus(LicenseState.blockedDevice);
    }

    final now = DateTime.now().toUtc();

    // Subscription expired or suspended
    if (status == 'expired' || status == 'suspended') {
      return const LicenseStatus(LicenseState.blockedSubscription);
    }
    if (status == 'pending') {
      return const LicenseStatus(LicenseState.blockedPending);
    }

    // Subscription itself expired (client-side check)
    if (expiresAt.isBefore(now)) {
      return const LicenseStatus(LicenseState.blockedSubscription);
    }

    // Days since last online verification
    final offlineDays = now.difference(verifiedAt).inDays;

    if (offlineDays <= maxOfflineDays) {
      // Within offline limit — allowed
      final daysUntilExpiry = expiresAt.difference(now).inDays;
      return LicenseStatus(LicenseState.allowed,
          daysUntilExpiry: daysUntilExpiry, expiresAt: expiresAt,
          allowOnlineStore: allowOnlineStore, currentRole: currentRole,
          accountActive: accountActive);
    }

    final totalAllowed = maxOfflineDays + gracePeriodDays;
    if (offlineDays <= totalAllowed) {
      // In grace period — show warning
      final graceDaysRemaining = totalAllowed - offlineDays;
      return LicenseStatus(LicenseState.grace,
          graceDaysRemaining: graceDaysRemaining, expiresAt: expiresAt,
          allowOnlineStore: allowOnlineStore, currentRole: currentRole,
          accountActive: accountActive);
    }

    // Exceeded offline limit + grace — hard block
    return const LicenseStatus(LicenseState.blockedOffline);
  }

  /// True when the current build is running on a "desktop" device (Windows
  /// native or web). Android/iOS report false. This is a purely local fact —
  /// it never depends on the network.
  static bool get isDesktop => kIsWeb || isDesktopDevice;

  /// Whether the current device type is blocked given a device policy.
  /// Returns true when this device is NOT allowed.
  static bool _deviceForbidden({required bool allowMobile, required bool allowDesktop}) {
    final onDesktop = isDesktop;
    if (onDesktop && !allowDesktop) return true;
    if (!onDesktop && !allowMobile) return true;
    return false;
  }

  /// Persist the device policy (called from login and every /license fetch) so
  /// it survives offline relaunches and mid-session resume checks. `null` means
  /// "unknown" and is stored as allowed.
  Future<void> cacheDevicePolicy({bool? allowMobile, bool? allowDesktop}) async {
    await Future.wait([
      _secure.write(key: _keyAllowMobile,  value: (allowMobile  ?? true) ? '1' : '0'),
      _secure.write(key: _keyAllowDesktop, value: (allowDesktop ?? true) ? '1' : '0'),
    ]);
  }

  /// Immediate, network-free device-access check against an explicit policy
  /// (e.g. the flags returned in the login response). Also caches the policy.
  /// Returns [LicenseState.blockedDevice] if this device isn't allowed, else
  /// null (caller proceeds with the normal license flow).
  Future<LicenseState?> checkDevicePolicy({bool? allowMobile, bool? allowDesktop}) async {
    await cacheDevicePolicy(allowMobile: allowMobile, allowDesktop: allowDesktop);
    final forbidden = _deviceForbidden(
      allowMobile: allowMobile ?? true,
      allowDesktop: allowDesktop ?? true,
    );
    // ignore: avoid_print
    print('[LICENSE] device check — isDesktop=$isDesktop '
        'allowMobile=$allowMobile allowDesktop=$allowDesktop forbidden=$forbidden');
    return forbidden ? LicenseState.blockedDevice : null;
  }

  /// Network-free re-check of the LAST KNOWN device policy from cache. Used on
  /// app resume to enforce a policy change mid-session. If no policy was ever
  /// cached, treats the device as allowed (we can't lock out before we knew).
  Future<bool> isDeviceBlockedByCache() async {
    final m = await _secure.read(key: _keyAllowMobile);
    final d = await _secure.read(key: _keyAllowDesktop);
    return _deviceForbidden(allowMobile: m != '0', allowDesktop: d != '0');
  }

  /// Clear cached license (call on logout)
  Future<void> clear() async {
    // A new login starts clean: the previous user's terms answer is not theirs.
    termsRequired.value = false;
    termsVersion = null;
    await Future.wait([
      _secure.delete(key: _keyStatus),
      _secure.delete(key: _keyExpiresAt),
      _secure.delete(key: _keyMaxOfflineDays),
      _secure.delete(key: _keyGracePeriodDays),
      _secure.delete(key: _keyVerifiedAt),
      _secure.delete(key: _keyAllowMobile),
      _secure.delete(key: _keyAllowDesktop),
      _secure.delete(key: _keyAllowOnlineStore),
    ]);
  }
}
