import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api.dart';
import '../../providers.dart';
import '../../screens/login_screen.dart';
import '../../screens/main_shell.dart';
import '../../screens/license_screen.dart';
import '../../services/offline_service.dart';
import '../../services/license_service.dart';
import '../../services/notification_service.dart';
import '../../services/realtime_service.dart';

/// Runs the real app startup — offline cleanup, connectivity, session
/// validation and the license check — and RETURNS the screen the app should
/// land on. It never navigates itself; the caller (the splash) navigates once
/// the minimum splash time has also elapsed, so the splash is shown exactly
/// once with no intermediate loader.
///
/// Side effects that must run before entering the app (notification init,
/// realtime socket, connectivity wiring, clearing an invalid session) still
/// happen here.
///
/// [onLicenseUnblocked] is invoked from the license-blocked screen once the
/// user resolves the block, and should navigate to the app shell.
Future<Widget> resolveStartupDestination(
  WidgetRef ref, {
  required void Function(BuildContext context, LicenseStatus licenseStatus)
      onLicenseUnblocked,
}) async {
  // Reset any bills/drafts stuck in 'syncing' from a previous crash.
  // Housekeeping only — it must never decide where the user lands. When it
  // threw (offline DB unopenable or missing a table), the splash's catch-all
  // sent a perfectly logged-in user to the login screen on every start.
  try {
    await OfflineService.instance.resetStaleSyncing();
    await OfflineService.instance.resetStaleSyncingDrafts();
  } catch (e) {
    debugPrint('[STARTUP] offline cleanup skipped: $e');
  }

  // Retry reading the session up to 3 times — SharedPreferences can return
  // empty on the first read after a cold boot or system-level app kill.
  bool hasSession = false;
  for (int attempt = 0; attempt < 3; attempt++) {
    try {
      await ref.read(sessionProvider.future);
      hasSession = true;
      break;
    } catch (_) {
      if (attempt < 2) {
        await Future.delayed(const Duration(milliseconds: 300));
        ref.invalidate(sessionProvider);
      }
    }
  }

  if (!hasSession) {
    return const LoginScreen();
  }

  // Init notifications now that we have an authenticated session
  NotificationService.instance.init();

  // Open the real-time WebSocket for live cross-device updates
  // (kitchen / tables / open-orders).
  RealtimeService.instance.start();

  // Wire connectivity notifier into api.dart
  final notifier = ref.read(connectivityProvider.notifier);
  setConnectivityNotifier(notifier);

  // Fast path: a license verified recently enough is already cached, so open
  // the app now instead of waiting on the network (a slow line held the splash
  // for 15–40 s). MainShell runs the online check right after it opens and
  // still blocks on whatever the server says. Grace / blocked / no cache take
  // the online path below, as before.
  final cached = await LicenseService.instance.checkCached();
  if (cached.state == LicenseState.allowed) {
    // Not awaited: only marks the app offline when the server is unreachable,
    // so the first sale on a dead line saves offline instead of waiting 15 s.
    unawaited(checkReachable().then((ok) {
      if (!ok) notifier.markOffline();
    }));
    return MainShell(licenseStatus: cached);
  }

  // checkReachable, not a plain 200-only health check: a 429 means the server
  // ANSWERED, so the shop is online. Reading it as offline pushed a merely
  // rate-limited till down the cached-license path for no reason.
  final ok = await checkReachable();
  if (!ok) notifier.markOffline();

  // --- License check ---
  final licenseStatus = await LicenseService.instance.check(isOnline: ok);

  // The check may have refreshed the cached store_enabled flag, and the session
  // above was read before that. Re-read it so the shell gates the online-order
  // tab on what the server just said, not on what login cached.
  await ref.read(sessionProvider.notifier).refresh();

  if (licenseStatus.sessionInvalid) {
    // Local session (access/refresh token) is invalid or unreadable —
    // reconnecting won't fix this, so send the user straight to login
    // instead of showing a misleading "go online" screen.
    await ref.read(sessionProvider.notifier).clear();
    return const LoginScreen();
  }

  if (licenseStatus.state == LicenseState.blockedOffline ||
      licenseStatus.state == LicenseState.blockedSubscription ||
      licenseStatus.state == LicenseState.blockedPending ||
      licenseStatus.state == LicenseState.blockedDevice) {
    return LicenseBlockedScreen(
      reason: licenseStatus.state,
      onUnblocked: onLicenseUnblocked,
    );
  }

  return MainShell(licenseStatus: licenseStatus);
}
