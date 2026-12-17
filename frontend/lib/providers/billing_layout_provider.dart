import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Billing screen layout (Settings → Billing screen layout, or the header
/// toggle): 'standard' is the category-section list, 'menu' the two-pane
/// Menu View. Per device, like the start page; logout wipes prefs, so it falls
/// back to Standard.
class BillingLayoutNotifier extends StateNotifier<String> {
  BillingLayoutNotifier() : super('standard') {
    _load();
  }

  static const _key = 'billing_layout';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved != null && mounted) state = saved;
  }

  Future<void> set(String layout) async {
    state = layout;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, layout);
  }
}

final billingLayoutProvider =
    StateNotifierProvider<BillingLayoutNotifier, String>(
        (ref) => BillingLayoutNotifier());
