import 'package:Vittam/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The KOT printer's per-device preferences (storage.dart).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a fresh install is NOT the KOT printer', () async {
    // It must not start claiming slips before anyone set it up.
    expect(await getKotPrinterDevice(), isFalse);
  });

  test('keep screen on defaults to on (a dozing printer prints nothing)',
      () async {
    expect(await getKotKeepAwake(), isTrue);
  });

  test('both switches are saved and read back', () async {
    await saveKotPrinterDevice(true);
    await saveKotKeepAwake(false);
    expect(await getKotPrinterDevice(), isTrue);
    expect(await getKotKeepAwake(), isFalse);
  });

  group('device id (who holds a KOT claim)', () {
    test('made once, then the same every time', () async {
      final a = await getDeviceId();
      final b = await getDeviceId();
      expect(a, b);
      expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
    });

    test('a kept id is used as it is', () async {
      SharedPreferences.setMockInitialValues({'device_id': 'counter-pc'});
      expect(await getDeviceId(), 'counter-pc');
    });

    test('two installs get different ids', () async {
      final a = await getDeviceId();
      SharedPreferences.setMockInitialValues({});
      expect(await getDeviceId(), isNot(a));
    });
  });
}
