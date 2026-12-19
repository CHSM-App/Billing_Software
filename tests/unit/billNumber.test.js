const { stripBillPrefix } = require('../../src/billNumber');

describe('stripBillPrefix', () => {
  test('drops the default INV prefix', () => {
    expect(stripBillPrefix('INV-0007')).toBe('0007');
  });

  test('drops a custom letter prefix', () => {
    expect(stripBillPrefix('VT-0042')).toBe('0042');
  });

  test('keeps the device tag on offline-numbered bills', () => {
    expect(stripBillPrefix('INV-a7f4-0001')).toBe('a7f4-0001');
  });

  test('returns prefix-less numbers unchanged', () => {
    expect(stripBillPrefix('0007')).toBe('0007');
    expect(stripBillPrefix('2024/0007')).toBe('2024/0007');
  });

  test('tolerates null/undefined', () => {
    expect(stripBillPrefix(null)).toBe('');
    expect(stripBillPrefix(undefined)).toBe('');
  });
});

describe('nextBillNumber', () => {
  const txReturning = (row, seen = {}) => ({
    request: () => ({
      input() { return this; },
      query: async (q) => { seen.sql = q; return { recordset: row ? [row] : [] }; },
    }),
  });
  const { nextBillNumber } = require('../../src/billNumber');

  test('continues from the highest server number, not the bill count', async () => {
    const seen = {};
    expect(await nextBillNumber(txReturning({ cnt: 3, bill_prefix: 'INV' }, seen), 'b')).toBe('INV-0004');
    // Offline numbers (INV-AB12-0001) have a non-digit suffix and must be excluded.
    expect(seen.sql).toMatch(/NOT LIKE '%\[\^0-9\]%'/);
    expect(seen.sql).not.toMatch(/COUNT\(\*\)/);
  });

  test('starts at 0001 with the default prefix', async () => {
    expect(await nextBillNumber(txReturning({ cnt: 0, bill_prefix: null }), 'b')).toBe('INV-0001');
    expect(await nextBillNumber(txReturning(null), 'b')).toBe('INV-0001');
  });
});
