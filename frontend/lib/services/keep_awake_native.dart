import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:win32/win32.dart' as win;

/// Stops the KOT printer device from sleeping — a printer that dozes off
/// prints nothing until someone wakes it.
///
/// Android keeps the screen on (FLAG_KEEP_SCREEN_ON, MainActivity.kt);
/// Windows tells the OS this thread needs the system and display. iOS is not
/// offered: it suspends a backgrounded app whatever we ask.
bool get keepAwakeSupported => Platform.isAndroid || Platform.isWindows;

const _channel = MethodChannel('vittam/system_settings');

Future<void> setKeepAwake(bool on) async {
  try {
    if (Platform.isAndroid) {
      await _channel.invokeMethod('keepScreenOn', on);
    } else if (Platform.isWindows) {
      // ES_CONTINUOUS alone clears what an earlier call asked for.
      win.SetThreadExecutionState(on
          ? win.ES_CONTINUOUS | win.ES_SYSTEM_REQUIRED | win.ES_DISPLAY_REQUIRED
          : win.ES_CONTINUOUS);
    }
  } catch (e) {
    // A nicety: never let it stop the printer from running.
    debugPrint('Keep awake failed: $e');
  }
}
