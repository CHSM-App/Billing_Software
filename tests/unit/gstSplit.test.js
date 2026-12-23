const { gstSplit } = require('../../src/vendorBillMath');

describe('gstSplit', () => {
  test('120 incl. 5%: summary and totals both 2.86 / 2.85', () => {
    // taxable 114.2857, tax 5.7143; stored bills.tax_amount 5.71.
    const r = gstSplit([{ rate: 5, taxable: 114.2857, tax: 5.714285 }], 5.71);
    expect(r.groups[0]).toMatchObject({ tax: 5.71, cgst: 2.86, sgst: 2.85 });
    expect([r.cgst, r.sgst]).toEqual([2.86, 2.85]);
  });

  test('rounding paise land on the largest group; groups add back to the stored tax', () => {
    // 0.005 + 0.005 rounds to 0.02 per group sum, stored total 0.01.
    const r = gstSplit([{ rate: 5, tax: 0.005 }, { rate: 12, tax: 0.0049 }], 0.01);
    expect(r.groups.reduce((s, g) => s + g.tax, 0)).toBeCloseTo(0.01, 10);
    expect(Math.round((r.cgst + r.sgst) * 100)).toBe(1);
  });

  test('totals are the sum of the group halves', () => {
    const r = gstSplit([{ rate: 5, tax: 0.01 }, { rate: 12, tax: 0.01 }], 0.02);
    expect([r.cgst, r.sgst]).toEqual([0.02, 0]);
  });

  test('no groups (or drifted data) falls back to halving the stored tax', () => {
    expect(gstSplit([], 5.71)).toMatchObject({ cgst: 2.86, sgst: 2.85 });
    expect(gstSplit([{ rate: 5, tax: 1 }], 5.71)).toMatchObject({ cgst: 2.86, sgst: 2.85 });
  });
});
