import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The pages a user can pick to open the app on (Settings → Start page).
/// tables/openOrders/online/credit are Orders sub-tabs and match OrdersScreen's
/// tab names. A pick this user can't see (no Items for staff, no Kitchen in a
/// shop) falls back to Billing.
const startPages = [
  'billing', 'items', 'tables', 'openOrders', 'online', 'credit', 'kitchen',
  'warranty',
];

/// Per-device start page; null until prefs are read. Logout wipes prefs, so it
/// falls back to Billing.
class StartPageNotifier extends StateNotifier<String?> {
  StartPageNotifier() : super(null) {
    _load();
  }

  static const _key = 'start_page';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(_key) ?? 'billing';
  }

  Future<void> set(String page) async {
    state = page;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, page);
  }
}

final startPageProvider =
    StateNotifierProvider<StartPageNotifier, String?>((ref) => StartPageNotifier());

/// Orders sub-tab (by name) the shell asks OrdersScreen to open on at launch.
final ordersStartTabProvider = StateProvider<String?>((ref) => null);
