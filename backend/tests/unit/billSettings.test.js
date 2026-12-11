const { parse, normalize, defaults, shopPhones, noteText } = require('../../src/billSettings');

test('the shop note prints only when switched on', () => {
  expect(noteText(parse(null))).toBe('');
  expect(noteText(parse(normalize({ note: ' Free delivery ' }).value))).toBe('');
  expect(noteText(parse(normalize({ show_note: true, note: ' Free delivery ' }).value))).toBe('Free delivery');
});

test('pay after print is off until the owner switches it on', () => {
  expect(parse(null).pay_after_print).toBe(false);
  expect(parse(normalize({ pay_after_print: true }).value).pay_after_print).toBe(true);
  expect(normalize({ pay_after_print: 'yes' }).error).toBeTruthy();
});

test('ask price on add is off until the owner switches it on', () => {
  expect(parse(null).ask_price_on_add).toBe(false);
  expect(parse(normalize({ ask_price_on_add: true }).value).ask_price_on_add).toBe(true);
});

describe('billSettings', () => {
  test('NULL / bad JSON → defaults (today\'s bill: everything on, bank off)', () => {
    for (const t of [null, '', 'not json', '[]', '42']) {
      expect(parse(t)).toEqual(defaults());
    }
    expect(parse(null).show_cashier).toBe(true);
    expect(parse(null).show_bank).toBe(false);
  });

  test('parse keeps saved values, ignores wrong types', () => {
    const s = parse(JSON.stringify({ show_cashier: false, show_gstin: 'no', bank: { ifsc: 'SBIN0001234', note: 5 } }));
    expect(s.show_cashier).toBe(false);
    expect(s.show_gstin).toBe(true);
    expect(s.bank.ifsc).toBe('SBIN0001234');
    expect(s.bank.note).toBe('');
  });

  test('normalize round-trips and cleans bank fields', () => {
    const r = normalize({ show_bank: true, extra: 1, bank: { account_no: '1234 5678 90', ifsc: 'sbin0001234', bank_name: ' SBI ' } });
    expect(r.error).toBeUndefined();
    const s = parse(r.value);
    expect(s.show_bank).toBe(true);
    expect(s.bank).toMatchObject({ account_no: '1234567890', ifsc: 'SBIN0001234', bank_name: 'SBI' });
    expect(JSON.parse(r.value).extra).toBeUndefined();
  });

  test('normalize rejects bad input', () => {
    expect(normalize(null).error).toBeTruthy();
    expect(normalize([]).error).toBeTruthy();
    expect(normalize({ show_bank: 'yes' }).error).toBeTruthy();
    expect(normalize({ bank: { ifsc: 'SBIN1234' } }).error).toMatch(/IFSC/);
    expect(normalize({ bank: { account_no: '12AB' } }).error).toMatch(/Account/);
    expect(normalize({ bank: { note: 'x'.repeat(201) } }).error).toBeTruthy();
    expect(normalize({ alt_phone: 'call me' }).error).toMatch(/alternate/);
    expect(normalize({ note: 'x'.repeat(301) }).error).toMatch(/Note/);
  });

  test('warranty details print by default, and the toggle round-trips', () => {
    expect(parse(null).show_warranty_details).toBe(true);
    const r = normalize({ show_warranty_details: false });
    expect(r.error).toBeUndefined();
    expect(parse(r.value).show_warranty_details).toBe(false);
  });

  test('default bill detail labels: empty by default, cleaned and capped', () => {
    expect(parse(null).detail_labels).toEqual([]);
    const r = normalize({ detail_labels: [' Vehicle No ', '', 'KM reading', 'Vehicle No'] });
    expect(r.error).toBeUndefined();
    expect(parse(r.value).detail_labels).toEqual(['Vehicle No', 'KM reading']);
    expect(parse(JSON.stringify({ detail_labels: ['A', 5, ' '] })).detail_labels).toEqual(['A']);
    expect(normalize({ detail_labels: 'Vehicle No' }).error).toBeTruthy();
    expect(normalize({ detail_labels: ['A', 5] }).error).toBeTruthy();
    expect(normalize({ detail_labels: Array.from({ length: 11 }, (_, i) => `L${i}`) }).error).toMatch(/At most 10/);
    expect(normalize({ detail_labels: ['x'.repeat(101)] }).error).toMatch(/100 characters/);
  });

  test('UPI QR: off by default, needs a valid UPI ID to turn on', () => {
    expect(parse(null)).toMatchObject({ show_upi_qr: false, upi_id: '' });
    expect(parse(normalize({ show_upi_qr: true, upi_id: ' shop@okhdfcbank ' }).value))
      .toMatchObject({ show_upi_qr: true, upi_id: 'shop@okhdfcbank' });
    expect(normalize({ show_upi_qr: true }).error).toMatch(/UPI/);
    expect(normalize({ upi_id: 'not a upi' }).error).toMatch(/UPI/);
  });

  test('alternate number is saved and printed after the main one', () => {
    const s = parse(normalize({ alt_phone: ' 9822012345 ' }).value);
    expect(s.alt_phone).toBe('9822012345');
    expect(shopPhones('9876500000', s)).toBe('9876500000\n9822012345');
    expect(shopPhones(null, s)).toBe('9822012345');
    expect(shopPhones('9876500000', parse(null))).toBe('9876500000');
  });

  test('alternate number must be an Indian mobile', () => {
    for (const bad of ['02366-262626', '5123456789', '98220123456', '98220 12345']) {
      expect(normalize({ alt_phone: bad }).error).toMatch(/alternate/);
    }
  });

  test('alternate number label prints before it; empty label prints none', () => {
    const s = parse(normalize({ alt_phone: '9822012345', alt_phone_label: ' GPay ' }).value);
    expect(s.alt_phone_label).toBe('GPay');
    expect(shopPhones('9876500000', s)).toBe('9876500000\nGPay: 9822012345');
    expect(normalize({ alt_phone_label: 'x'.repeat(21) }).error).toMatch(/label/);
    // A label with no number prints nothing extra.
    expect(shopPhones('9876500000', parse(normalize({ alt_phone_label: 'GPay' }).value)))
      .toBe('9876500000');
  });
});
