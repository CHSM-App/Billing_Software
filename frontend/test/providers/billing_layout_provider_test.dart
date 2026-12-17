import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:Vittam/providers/billing_layout_provider.dart';

void main() {
  test('billing layout defaults to standard and survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    expect(first.read(billingLayoutProvider), 'standard');
    await first.read(billingLayoutProvider.notifier).set('menu');
    first.dispose();

    // A fresh container stands in for an app restart.
    final second = ProviderContainer();
    second.read(billingLayoutProvider);
    await Future<void>.delayed(Duration.zero);
    expect(second.read(billingLayoutProvider), 'menu');
    second.dispose();
  });
}
