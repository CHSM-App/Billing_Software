import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api.dart';
import '../storage.dart';
import 'keep_awake.dart';
import 'printer_service.dart';

/// Prints the shop's KOTs on the device switched on as the KOT printer.
///
/// The server issues every KOT (backend/src/kots.js) and keeps it unprinted
/// until a device claims it, prints it and reports back — so a slip is never
/// lost to a sleeping screen, and two printer devices never both print it.
///
/// Runs from the app shell, not the Kitchen tab: whichever tab is open, and
/// whoever is signed in, the switch alone decides. Woken by the realtime 'kot'
/// event, a 15 s timer (in case a socket event is missed) and app resume.
class KotPrinter {
  KotPrinter._();
  static final KotPrinter instance = KotPrinter._();

  /// Web can't reach a thermal printer, and iOS suspends a backgrounded app,
  /// so neither is offered as the KOT printer.
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.iOS;

  /// The last print failure, or null once a slip prints again. The shell
  /// shows it, so a printer that is off or out of paper is noticed.
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  Timer? _timer;
  bool _busy = false;
  bool _again = false;

  /// Start or stop to match this device's switch. Call on shell mount, app
  /// resume and whenever the switch (or keep-awake) changes.
  Future<void> refresh() async {
    final on = supported && await getKotPrinterDevice();
    if (on) {
      _timer ??= Timer.periodic(const Duration(seconds: 15), (_) => kick());
    } else {
      _timer?.cancel();
      _timer = null;
      lastError.value = null;
    }
    await setKeepAwake(on && keepAwakeSupported && await getKotKeepAwake());
    if (on) kick();
  }

  /// Stop on logout. The switch itself survives (a device preference).
  void stop() {
    _timer?.cancel();
    _timer = null;
    unawaited(setKeepAwake(false));
  }

  /// Something may be waiting: print it. A kick during a run is remembered
  /// and the queue is read again once the run ends.
  void kick() {
    if (_timer == null) return;
    if (_busy) {
      _again = true;
      return;
    }
    unawaited(_drain());
  }

  /// One slip at a time, oldest first — two jobs sent at once collide on a
  /// Bluetooth link (the same reason PrinterService.printBills pauses).
  Future<void> _drain() async {
    _busy = true;
    try {
      do {
        _again = false;
        final kots = await getUnprintedKots();
        if (kots.isEmpty) break;
        final device = await getDeviceId();
        final dots = PaperSizes.thermalDots(await getKitchenPaperSize());
        for (final kot in kots) {
          final id = '${kot['id']}';
          // Lost the claim: another printer device has it. Not an error.
          if (!await claimKot(id, device)) continue;
          try {
            await PrinterService.instance.printKitchenTicket(kot, paperDots: dots);
          } catch (e) {
            // Printer off or out of paper: let the slip go back to the queue
            // and stop — the rest would fail the same way. The timer retries.
            lastError.value = '$e';
            await markKotFailed(id, device).catchError((_) {});
            return;
          }
          lastError.value = null;
          await markKotPrinted(id, device);
        }
      } while (_again);
    } catch (e) {
      // Offline or a server hiccup: the timer tries again shortly.
      debugPrint('KOT printer run failed: $e');
    } finally {
      _busy = false;
    }
  }
}
