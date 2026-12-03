import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:Vittam/api.dart';
import 'package:Vittam/storage.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'business_id': 'biz1'}));

  test('server values replace the device copy', () async {
    await savePaperSize(PaperSizes.mm80);
    await syncBusinessPrefs({
      'major_category_order': ['Tea', 'Snacks'],
      'paper_size': 'mm58',
      'kitchen_paper_size': 'mm112',
      'kitchen_auto_print': true,
    });
    expect(await getMajorCategoryOrder('biz1'), '["Tea","Snacks"]');
    expect(await getPaperSize(), PaperSizes.mm58);
    expect(await getKitchenPaperSize(), PaperSizes.mm112);
    expect(await getKitchenAutoPrint(), true);
  });

  test('never saved on the server (nulls): the device keeps its own', () async {
    await savePaperSize(PaperSizes.mm58);
    await saveKitchenAutoPrint(true);
    await syncBusinessPrefs({
      'major_category_order': null,
      'paper_size': null,
      'kitchen_paper_size': null,
      'kitchen_auto_print': null,
    });
    expect(await getPaperSize(), PaperSizes.mm58);
    expect(await getKitchenAutoPrint(), true);
  });
}
