// Conditional import: a no-op on web, the real thing on Android/Windows.
export 'keep_awake_web.dart' if (dart.library.io) 'keep_awake_native.dart';
