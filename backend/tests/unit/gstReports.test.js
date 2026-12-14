const { gstinValid, uqcFor, classify, buildDocs, buildPack, posLabel } = require('../../src/gstReports');

const OWN = '27AAPFU0939F1ZV';          // Maharashtra
const INTRA_BUYER = '27ABCDE1234F1Z0';  // Maharashtra, valid checksum
const INTER_BUYER = '29AAGCB7383J1Z4';  // Karnataka

const line = (o) => ({ item_name: 'Soap', hsn_code: '3401', unit: 'piece', quantity: 1, tax_rate: 18, ...o });
const bill = (o) => ({
  bill_number: 'INV-0001', finalized_at: new Date('2026-12-05T10:00:00Z'),
  customer_name: null, customer_address: null, customer_gstin: null, supply_type: null,
  subtotal: 100, discount_amount: 0, round_off: 0, charges_amount: 0, total: 118,
  lines: [line({ unit_price: 100, line_total: 118 })],
  ...o,
});
const pack = (o = {}) => buildPack({
  business: { name: 'Shop', gstin: OWN, state: 'Maharashtra' }, month: '2026-12',
  bills: [], voided: [], returns: [], vendorBills: [], ...o,
});

describe('gstinValid', () => {
  test('accepts a real GSTIN and rejects a wrong check digit or bad state', () => {
    expect(gstinValid(OWN)).toBe(true);
    expect(gstinValid('27AAPFU0939F1ZW')).toBe(false);
    expect(gstinValid('28AAPFU0939F1ZV')).toBe(false); // 28 isn't a state code
    expect(gstinValid('')).toBe(false);
  });
});

test('uqcFor maps app units, falls back to OTH, and SAC is NA', () => {
  expect(uqcFor('kg', '1006')).toBe('KGS-KILOGRAMS');
  expect(uqcFor(null, '1006')).toBe('NOS-NUMBERS');
  expect(uqcFor('tray', '1006')).toBe('OTH-OTHERS');
  expect(uqcFor('piece', '996331')).toBe('NA');
});

describe('classify', () => {
  test('the flag wins; an unflagged bill with a GSTIN is B2B', () => {
    expect(classify({ supply_type: 'B2B', customer_gstin: INTRA_BUYER }, '27').b2b).toBe(true);
    expect(classify({ supply_type: 'B2C', customer_gstin: INTRA_BUYER }, '27').b2b).toBe(false);
    expect(classify({ supply_type: null, customer_gstin: INTRA_BUYER }, '27').b2b).toBe(true);
    expect(classify({ supply_type: null, customer_gstin: null }, '27').b2b).toBe(false);
  });

  test('B2B without a valid GSTIN is B2C, flagged', () => {
    const c = classify({ supply_type: 'B2B', customer_gstin: '27XXXXX' }, '27');
    expect(c).toMatchObject({ b2b: false, badGstin: true, pos: '27', inter: false });
  });

  test('POS comes from the buyer GSTIN', () => {
    expect(classify({ customer_gstin: INTER_BUYER }, '27')).toMatchObject({ pos: '29', inter: true });
  });
});

describe('buildPack — GSTR-1', () => {
  test('a multi-rate B2B invoice is one row per rate with the same invoice value', () => {
    const p = pack({
      bills: [bill({
        customer_gstin: INTRA_BUYER, customer_name: 'Acme', subtotal: 200, total: 223,
        lines: [line({ unit_price: 100, line_total: 118 }), line({ unit_price: 100, line_total: 105, tax_rate: 5 })],
      })],
    });
    expect(p.gstr1.b2b).toHaveLength(2);
    expect(p.gstr1.b2b.map((r) => r.rate)).toEqual([5, 18]);
    expect(p.gstr1.b2b.every((r) => r.invoice_value === 223)).toBe(true);
    expect(p.gstr1.b2b[1]).toMatchObject({
      gstin: INTRA_BUYER, invoice_date: '05-Dec-26', pos: '27-Maharashtra', reverse_charge: 'N',
      invoice_type: 'Regular B2B', taxable_value: 100, cgst: 9, sgst: 9, igst: 0,
    });
    expect(p.gstr1.b2cs).toHaveLength(0);
  });

  test('an inter-state B2B invoice is IGST', () => {
    const p = pack({ bills: [bill({ customer_gstin: INTER_BUYER })] });
    expect(p.gstr1.b2b[0]).toMatchObject({ pos: '29-Karnataka', igst: 18, cgst: 0, sgst: 0 });
    expect(p.gstr3b.sections[0].totals).toMatchObject({ igst: 18, cgst: 0 });
  });

  test('B2C sales and B2C credit notes net into b2cs; B2B credit notes go to cdnr', () => {
    const p = pack({
      bills: [bill({}), bill({ bill_number: 'INV-0002', customer_gstin: INTRA_BUYER })],
      returns: [
        { return_number: 'CN-0001', returned_at: '2026-12-06', total: 59, bill_number: 'INV-0001',
          lines: [line({ quantity: 1, net_amount: 50, tax_amount: 9 })] },
        { return_number: 'CN-0002', returned_at: '2026-12-07', total: 118, bill_number: 'INV-0002',
          customer_gstin: INTRA_BUYER, lines: [line({ net_amount: 100, tax_amount: 18 })] },
      ],
    });
    expect(p.gstr1.b2cs).toEqual([expect.objectContaining({ type: 'OE', pos: '27-Maharashtra', rate: 18, taxable_value: 50, cgst: 4.5, sgst: 4.5 })]);
    expect(p.gstr1.cdnr).toEqual([expect.objectContaining({ note_number: 'CN-0002', note_type: 'C', taxable_value: 100 })]);
    expect(p.reconciliation.filter((c) => c.result === 'FAIL').map((c) => c.check)).toEqual([]);
  });

  test('HSN splits B2B from B2C, includes 0% B2C sales, and skips zero-value lines', () => {
    const p = pack({
      bills: [
        bill({ customer_gstin: INTRA_BUYER }),
        bill({ bill_number: 'INV-0002', subtotal: 150, total: 150,
          lines: [line({ hsn_code: '0401', unit: 'litre', quantity: 3, unit_price: 50, line_total: 150, tax_rate: 0 }),
            line({ unit_price: 0, line_total: 0 })] }),
      ],
    });
    expect(p.gstr1.hsn_b2b).toEqual([expect.objectContaining({ hsn: '3401', uqc: 'NOS-NUMBERS', taxable_value: 100, total_value: 118 })]);
    expect(p.gstr1.hsn_b2c).toEqual([expect.objectContaining({ hsn: '0401', uqc: 'LTR-LITRES', quantity: 3, rate: 0, taxable_value: 150 })]);
    expect(p.gstr3b.sections.find((s) => s.key === '3.1(c)').totals.taxable_value).toBe(150);
    expect(p.gstr1.exemp.map((r) => r.nil)).toEqual([0, 0, 0, 150]);
    expect(p.issues.map((i) => i.type)).toContain('zero_value');
  });

  test('flags a bad B2B GSTIN, missing HSN and an invoice value that does not add up', () => {
    const p = pack({
      bills: [bill({ supply_type: 'B2B', customer_gstin: 'BAD', total: 200, lines: [line({ hsn_code: null, unit_price: 100, line_total: 118 })] })],
    });
    expect(p.issues.map((i) => i.type).sort()).toEqual(['bad_gstin', 'missing_hsn', 'value_mismatch']);
    expect(p.gstr1.b2b).toHaveLength(0);
    expect(p.reconciliation.find((c) => c.check === 'Data issues found').result).toBe('FAIL');
  });
});

describe('buildDocs', () => {
  test('splits series by prefix, counts cancelled and reports gaps', () => {
    const { rows, gaps } = buildDocs('Invoices for outward supply', [
      { number: 'INV-0001' }, { number: 'INV-0002', cancelled: true }, { number: 'INV-0005' },
      { number: 'INV-AB12-0001' },
    ]);
    expect(rows).toEqual([
      { nature: 'Invoices for outward supply', from: 'INV-0001', to: 'INV-0005', total: 3, cancelled: 1, net_issued: 2 },
      { nature: 'Invoices for outward supply', from: 'INV-AB12-0001', to: 'INV-AB12-0001', total: 1, cancelled: 0, net_issued: 1 },
    ]);
    expect(gaps).toEqual([{ prefix: 'INV-', missing: [3, 4] }]);
  });
});

describe('buildPack — GSTR-3B purchases', () => {
  const vb = (o) => ({
    invoice_number: 'P1', invoice_date: '2026-12-03', vendor_name: 'Supplier', vendor_gstin: INTRA_BUYER,
    subtotal: 100, discount_amount: 0, cgst_amount: 9, sgst_amount: 9, igst_amount: 0, cess_amount: 0,
    itc_eligible: true, reverse_charge: false, is_interstate: false,
    lines: [{ quantity: 1, unit_price: 100, line_total: 118, tax_rate: 18 }], ...o,
  });

  test('sorts ITC into 4A(5), 4A(3)/3.1(d) and 4D(2), and nets the liability', () => {
    const p = pack({
      bills: [bill({})],
      vendorBills: [
        vb({}),
        vb({ invoice_number: 'P2', reverse_charge: true, cgst_amount: 5, sgst_amount: 5 }),
        vb({ invoice_number: 'P3', itc_eligible: false, cgst_amount: 1, sgst_amount: 1 }),
      ],
    });
    const s = Object.fromEntries(p.gstr3b.sections.map((x) => [x.key, x]));
    expect(s['4(A)(5)'].totals.cgst).toBe(9);
    expect(s['4(A)(3)'].totals.cgst).toBe(5);
    expect(s['3.1(d)'].totals.cgst).toBe(5);
    expect(s['4(D)(2)'].totals.cgst).toBe(1);
    // CGST payable 9 (sale) + 5 (RCM) − ITC 14 = 0
    expect(p.gstr3b.summary.find((h) => h.head === 'CGST')).toEqual({ head: 'CGST', payable: 14, net_itc: 14, net_liability: 0 });
  });

  test('0% purchase lines go to table 5; an out-of-state vendor with CGST is flagged', () => {
    const p = pack({
      vendorBills: [vb({ vendor_gstin: INTER_BUYER, subtotal: 200,
        lines: [{ quantity: 1, unit_price: 100, line_total: 118, tax_rate: 18 }, { quantity: 1, unit_price: 100, line_total: 100, tax_rate: 0 }] })],
    });
    expect(p.gstr3b.sections.find((x) => x.key === '5-intra').totals.taxable_value).toBe(100);
    expect(p.issues.map((i) => i.type)).toContain('itc_head');
  });
});

test('portal JSON carries the period, b2b invoices and doc series', () => {
  const p = pack({ bills: [bill({ customer_gstin: INTER_BUYER })] });
  expect(p.portal_json).toMatchObject({
    gstin: OWN, fp: '122026',
    b2b: [{ ctin: INTER_BUYER, inv: [{ inum: 'INV-0001', idt: '05-12-2026', val: 118, pos: '29', inv_typ: 'R',
      itms: [{ num: 1, itm_det: { txval: 100, rt: 18, iamt: 18, camt: 0, samt: 0, csamt: 0 } }] }] }],
    doc_issue: { doc_det: [{ doc_num: 1, docs: [{ from: 'INV-0001', to: 'INV-0001', totnum: 1, cancel: 0, net_issue: 1 }] }] },
  });
  expect(posLabel('27')).toBe('27-Maharashtra');
});
