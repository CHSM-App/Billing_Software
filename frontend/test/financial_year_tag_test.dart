import 'package:Vittam/models/models.dart' show stripBillPrefix;
import 'package:Vittam/storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Offline bill numbers take the FY (IST, from 1 April) from FY 2027-28 on —
/// the same cutover as BILL_SEQ_SQL in backend/src/billNumber.js.
void main() {
  test('no year tag before FY 2027-28', () {
    expect(AuthStorage.financialYearTag(DateTime.utc(2026, 12, 22)), isNull);
    // 31 Mar 2027 23:59 IST is still FY 2026-27.
    expect(AuthStorage.financialYearTag(DateTime.utc(2027, 3, 31, 18, 29)), isNull);
  });

  test('FY start year from 1 April IST', () {
    // 1 Apr 2027 00:00 IST = 31 Mar 18:30 UTC.
    expect(AuthStorage.financialYearTag(DateTime.utc(2027, 3, 31, 18, 30)), '27');
    expect(AuthStorage.financialYearTag(DateTime.utc(2028, 2, 10)), '27');
    expect(AuthStorage.financialYearTag(DateTime.utc(2028, 4, 1)), '28');
  });

  test('offline number: INV-tag before the cutover, year-led without INV after', () {
    expect(AuthStorage.offlineBillNumber(null, 'AB12', 7), 'INV-AB12-0007');
    expect(AuthStorage.offlineBillNumber('27', 'ABCD', 1), '27ABCD-0001');
    expect(AuthStorage.offlineBillNumber('27', 'ABCD', 10000), '27ABCD-10000');
    // Year digits lead, so the receipt's prefix strip leaves it whole.
    expect(stripBillPrefix('27ABCD-0001'), '27ABCD-0001');
  });
}
