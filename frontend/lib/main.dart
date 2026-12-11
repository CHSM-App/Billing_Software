import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'l10n/l10n_ext.dart';
import 'providers.dart';
import 'theme/app_theme.dart';
import 'services/offline_service.dart';
import 'core/services/remote_config_service.dart';
import 'features/splash/vittam_splash_screen.dart';

// Desktop-only SQLite FFI init — imported only on non-web builds.
import 'services/ffi_init_stub.dart'
    if (dart.library.io) 'services/ffi_init_native.dart' as ffi;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    ffi.initFfi();
  }

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Remote Config drives the force-update gate (see VittamSplashScreen). Init
  // is best-effort: a fetch failure just leaves defaults so the app still opens.
  try {
    await VittamRemoteConfig.instance.initialize();
  } catch (_) {}

  // Best-effort: this runs BEFORE runApp, so an exception here means the user
  // gets no app at all — a blank window. A corrupt or unopenable database is
  // exactly what a crash mid-write while offline leaves behind, so it must not
  // be fatal. The app opens without the offline queue and says so when a sale
  // cannot be saved, which beats a black screen with no way back.
  try {
    await OfflineService.instance.init();
  } catch (e, st) {
    debugPrint('Offline database failed to open: $e\n$st');
  }

  runApp(const ProviderScope(child: BillingApp()));
}

/// App-wide messenger key so background tasks can surface a SnackBar even after
/// the originating screen has been popped (e.g. optimistic draft-save failures).
final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class BillingApp extends ConsumerWidget {
  const BillingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);

    return MaterialApp(
      title: 'Vittam',
      scaffoldMessengerKey: rootMessengerKey,
      debugShowCheckedModeBanner: false,
      // Rebuilt on language change — Marathi swaps the type scale to a
      // Devanagari-capable font.
      theme: buildAppTheme(language.code),
      // A large phone-wide font setting (common on cashier phones) blew every
      // screen up until the cart and totals no longer fit. Allow a little
      // enlargement for readability, but not past 1.1×.
      // iOS renders the same sizes visibly smaller, so it gets a fixed 1.15× on top.
      builder: (context, child) {
        if (defaultTargetPlatform != TargetPlatform.iOS) {
          return MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: child!,
          );
        }
        final mq = MediaQuery.of(context);
        final userScale = mq.textScaler.clamp(maxScaleFactor: 1.1).scale(14) / 14;
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(userScale * 1.15)),
          child: child!,
        );
      },
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const VittamSplashScreen(),
    );
  }
}

