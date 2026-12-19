// =============================================================================
// GST reports pack — GSTR-1 detail (b2b, b2cs, cdnr, hsn, docs), a voucher-level
// GSTR-3B working, cross-checks and the GSTR-1 portal JSON for one month.
//
// Pure: takes the rows routes/reports.js (GET /gst-pack) reads and returns the
// reports. Column headers follow the GST Offline Tool.
//
// Money rules are the GSTR-1 endpoint's (routes/reports.js):
//   taxable = qty × unit_price × ratio, tax = (line_total − qty × unit_price) × ratio
//   ratio   = (subtotal − discount) / subtotal — the bill discount, spread
// Everything is summed unrounded; only the output is rounded.
//
// Place of supply: a B2B bill's comes from the buyer's GSTIN. Bills carry no
// buyer state, so every B2C sale is a counter sale in the business's own state
// — which is why there is no b2cl and GSTR-3B 3.2 is always empty.
// Sales carry no cess: every cess figure on the sales side is 0.
// =============================================================================

'use strict';

const { GSTIN_RE, r2, gstHalves } = require('./vendorBillMath');

const STATES = {
  '01': 'Jammu and Kashmir', '02': 'Himachal Pradesh', '03': 'Punjab', '04': 'Chandigarh',
  '05': 'Uttarakhand', '06': 'Haryana', '07': 'Delhi', '08': 'Rajasthan', '09': 'Uttar Pradesh',
  '10': 'Bihar', '11': 'Sikkim', '12': 'Arunachal Pradesh', '13': 'Nagaland', '14': 'Manipur',
  '15': 'Mizoram', '16': 'Tripura', '17': 'Meghalaya', '18': 'Assam', '19': 'West Bengal',
  '20': 'Jharkhand', '21': 'Odisha', '22': 'Chhattisgarh', '23': 'Madhya Pradesh', '24': 'Gujarat',
  '26': 'Dadra and Nagar Haveli and Daman and Diu', '27': 'Maharashtra', '29': 'Karnataka',
  '30': 'Goa', '31': 'Lakshadweep', '32': 'Kerala', '33': 'Tamil Nadu', '34': 'Puducherry',
  '35': 'Andaman and Nicobar Islands', '36': 'Telangana', '37': 'Andhra Pradesh', '38': 'Ladakh',
  '97': 'Other Territory', '99': 'Centre Jurisdiction',
};

/** "27-Maharashtra" — the Place Of Supply format. */
const posLabel = (code) => (STATES[code] ? `${code}-${STATES[code]}` : code || '');

const CH = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

/** Format AND the 15th-character checksum (mod 36, alternate weights 1/2). */
function gstinValid(g) {
  if (typeof g !== 'string' || !GSTIN_RE.test(g) || !STATES[g.slice(0, 2)]) return false;
  let sum = 0;
  for (let i = 0; i < 14; i++) {
    const p = CH.indexOf(g[i]) * (i % 2 ? 2 : 1);
    sum += Math.floor(p / 36) + (p % 36);
  }
  return CH[(36 - (sum % 36)) % 36] === g[14];
}

// App units (routes/items.js) → GST UQC. Anything else is OTH-OTHERS.
const UQC = {
  piece: 'NOS-NUMBERS', kg: 'KGS-KILOGRAMS', g: 'GMS-GRAMMES', litre: 'LTR-LITRES',
  ml: 'MLT-MILILITRE', metre: 'MTR-METERS', dozen: 'DOZ-DOZENS', packet: 'PAC-PACKS',
  box: 'BOX-BOX', bottle: 'BTL-BOTTLES', pair: 'PRS-PAIRS', set: 'SET-SETS',
  bundle: 'BDL-BUNDLES', bag: 'BAG-BAGS', sqft: 'SQF-SQUARE FEET', ton: 'TON-TONNES',
  quintal: 'QTL-QUINTAL', roll: 'ROL-ROLLS', case: 'CAS-CASES', carton: 'CTN-CARTONS',
};
const uqcFor = (unit, hsn) => (String(hsn).startsWith('99')
  ? 'NA' : UQC[String(unit || 'piece').toLowerCase()] || 'OTH-OTHERS');

const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const iso = (d) => (d instanceof Date ? d.toISOString() : String(d || '')).slice(0, 10);
/** dd-MMM-yy, the Offline Tool's date format. */
const dmy = (d) => { const [y, m, dd] = iso(d).split('-'); return `${dd}-${MON[m - 1]}-${y.slice(2)}`; };
/** dd-mm-yyyy, the portal JSON's. */
const dmyJson = (d) => iso(d).split('-').reverse().join('-');

/** IGST, or the CGST/SGST halves, for a (unrounded) tax figure. */
function heads(tax, inter) {
  if (inter) return { igst: r2(tax), cgst: 0, sgst: 0 };
  const [cgst, sgst] = gstHalves(tax);
  return { igst: 0, cgst, sgst };
}

/**
 * B2B when flagged so (bills.supply_type, migration 086), or — on bills from
 * before the flag — when a buyer GSTIN was entered. A "B2B" bill without a
 * valid GSTIN can't be filed as one: it is reported as B2C and listed as an issue.
 */
function classify(bill, ownCode) {
  const g = String(bill.customer_gstin || '').trim().toUpperCase();
  const wantsB2b = bill.supply_type === 'B2B' || (bill.supply_type == null && g !== '');
  const b2b = wantsB2b && gstinValid(g);
  const pos = b2b ? g.slice(0, 2) : ownCode;
  return { b2b, gstin: b2b ? g : null, pos, inter: pos !== ownCode, badGstin: wantsB2b && !b2b };
}

/** A bill's lines priced: [{ ...line, hsn, rate, taxable, tax }]. */
function pricedLines(bill, defaultSac) {
  const sub = Number(bill.subtotal) || 0;
  const ratio = sub > 0 ? (sub - (Number(bill.discount_amount) || 0)) / sub : 1;
  return bill.lines.map((l) => {
    const net = Number(l.quantity) * Number(l.unit_price);
    return {
      ...l,
      hsn: String(l.hsn_code || defaultSac || '').trim(),
      rate: l.tax_rate == null ? null : Number(l.tax_rate),
      taxable: net * ratio,
      tax: (Number(l.line_total) - net) * ratio,
    };
  });
}

/** A credit note's lines (already discounted when stored). */
const pricedReturnLines = (ret, defaultSac) => ret.lines.map((l) => ({
  ...l,
  hsn: String(l.hsn_code || defaultSac || '').trim(),
  rate: l.tax_rate == null ? null : Number(l.tax_rate),
  taxable: Number(l.net_amount),
  tax: Number(l.tax_amount),
}));

/** Group lines by rate: [{ rate, taxable, tax }], rate order. */
function byRate(lines) {
  const m = new Map();
  for (const l of lines) {
    const g = m.get(l.rate) || { rate: l.rate, taxable: 0, tax: 0 };
    g.taxable += l.taxable;
    g.tax += l.tax;
    m.set(l.rate, g);
  }
  return [...m.values()].sort((a, b) => a.rate - b.rate);
}

const sumBy = (rows, k) => r2(rows.reduce((s, r) => s + (Number(r[k]) || 0), 0));
const taxed = (l) => l.rate > 0 && l.taxable !== 0;
const nil = (l) => (l.rate === 0) && l.taxable !== 0;

/** HSN summary (Table 12) for [{ hsn, unit, item_name, quantity, rate, taxable, tax, inter, sign }]. */
function buildHsn(lines) {
  const m = new Map();
  for (const l of lines) {
    if (l.rate == null || l.taxable === 0) continue;
    const uqc = uqcFor(l.unit, l.hsn);
    const key = `${l.hsn}|${uqc}|${l.rate}`;
    const g = m.get(key) || { hsn: l.hsn, uqc, rate: l.rate, qty: 0, taxable: 0, igstTax: 0, intraTax: 0, names: new Map() };
    g.qty += l.sign * Number(l.quantity);
    g.taxable += l.sign * l.taxable;
    if (l.inter) g.igstTax += l.sign * l.tax; else g.intraTax += l.sign * l.tax;
    if (l.item_name) g.names.set(l.item_name, (g.names.get(l.item_name) || 0) + 1);
    m.set(key, g);
  }
  return [...m.values()]
    .sort((a, b) => (a.hsn === b.hsn ? a.rate - b.rate : a.hsn < b.hsn ? -1 : 1))
    .map((g) => {
      const [cgst, sgst] = gstHalves(g.intraTax);
      const igst = r2(g.igstTax);
      const description = [...g.names.entries()].sort((a, b) => b[1] - a[1])[0]?.[0] || '';
      return {
        hsn: g.hsn, description, uqc: g.uqc,
        quantity: Math.round(g.qty * 1000) / 1000,
        total_value: r2(g.taxable + g.igstTax + g.intraTax),
        rate: g.rate, taxable_value: r2(g.taxable),
        igst, cgst, sgst, cess: 0,
      };
    });
}

/**
 * Documents issued (Table 13). A series is the number's prefix before its
 * trailing digits, so CN- and INV- (and each offline device's INV-AB12-) are
 * rows of their own. Total = numbers issued, cancelled included; gaps inside
 * a series are returned for the issues list.
 */
function buildDocs(nature, docs) {
  const series = new Map();
  for (const d of docs) {
    const m = /^(.*?)(\d+)$/.exec(String(d.number || ''));
    if (!m) continue;
    const s = series.get(m[1]) || [];
    s.push({ n: Number(m[2]), number: d.number, cancelled: !!d.cancelled });
    series.set(m[1], s);
  }
  const rows = [];
  const gaps = [];
  for (const [prefix, list] of series) {
    list.sort((a, b) => a.n - b.n);
    const seen = new Set(list.map((d) => d.n));
    const missing = [];
    for (let n = list[0].n + 1; n < list[list.length - 1].n; n++) if (!seen.has(n)) missing.push(n);
    if (missing.length) gaps.push({ prefix, missing });
    const cancelled = list.filter((d) => d.cancelled).length;
    rows.push({
      nature, from: list[0].number, to: list[list.length - 1].number,
      total: list.length, cancelled, net_issued: list.length - cancelled,
    });
  }
  return { rows, gaps };
}

const section = (key, title, rows, note) => ({
  key, title, note: note || null, rows,
  totals: ['taxable_value', 'igst', 'cgst', 'sgst', 'cess']
    .reduce((t, k) => ({ ...t, [k]: sumBy(rows, k) }), {}),
});
const notTracked = (key, title) => section(key, title, [], 'Not tracked in Vittam');

/**
 * Build the whole pack.
 *
 * input: {
 *   business: { name, gstin, state }, month: 'YYYY-MM', defaultSac,
 *   bills:   [{ bill_number, finalized_at, customer_name, customer_address, customer_gstin,
 *               supply_type, subtotal, discount_amount, total, round_off, charges_amount,
 *               lines: [{ item_name, hsn_code, unit, quantity, unit_price, line_total, tax_rate }] }],
 *   voided:  [{ bill_number }],                     // cancelled invoices of the month
 *   returns: [{ return_number, returned_at, total, bill_number, customer_name, customer_address,
 *               customer_gstin, supply_type,
 *               lines: [{ item_name, hsn_code, unit, quantity, net_amount, tax_amount, tax_rate }] }],
 *   vendorBills: [{ invoice_number, invoice_date, vendor_name, vendor_gstin, vendor_state,
 *               subtotal, discount_amount, cgst_amount, sgst_amount, igst_amount, cess_amount,
 *               itc_eligible, reverse_charge, is_interstate,
 *               lines: [{ quantity, unit_price, line_total, tax_rate }] }],
 * }
 */
function buildPack(input) {
  const { business, month, defaultSac = '' } = input;
  const ownGstin = String(business.gstin || '').toUpperCase();
  const ownCode = ownGstin.slice(0, 2);
  const issues = [];
  const issue = (type, ref, message) => issues.push({ type, ref, message });

  // --- Sales ---------------------------------------------------------------
  const b2b = [];
  const b2cGroups = new Map();
  const hsnB2bLines = [];
  const hsnB2cLines = [];
  const out31a = [];
  const out31c = [];
  let nilB2bIntra = 0, nilB2bInter = 0, nilB2cIntra = 0;
  const hsnLengths = new Set();

  const addB2c = (pos, inter, rate, taxable, tax) => {
    const key = `${pos}|${rate}`;
    const g = b2cGroups.get(key) || { pos, inter, rate, taxable: 0, tax: 0 };
    g.taxable += taxable;
    g.tax += tax;
    b2cGroups.set(key, g);
  };
  const lineChecks = (ref, lines) => {
    for (const l of lines) {
      if (l.taxable === 0) { issue('zero_value', ref, `Zero-value line: ${l.item_name || ''}`); continue; }
      if (l.rate == null) issue('missing_rate', ref, `No GST rate: ${l.item_name || ''}`);
      if (!l.hsn) issue('missing_hsn', ref, `No HSN/SAC: ${l.item_name || ''}`);
      else {
        hsnLengths.add(l.hsn.length);
        if (l.hsn.length < 4) issue('short_hsn', ref, `HSN ${l.hsn} has fewer than 4 digits (${l.item_name || ''})`);
      }
    }
  };

  for (const bill of input.bills) {
    const c = classify(bill, ownCode);
    const ref = bill.bill_number;
    if (c.badGstin) issue('bad_gstin', ref, `Marked B2B but GSTIN "${bill.customer_gstin || ''}" is missing or invalid — reported as B2C`);
    const lines = pricedLines(bill, defaultSac);
    lineChecks(ref, lines);

    const value = Number(bill.total) - (Number(bill.discount_amount) || 0) + (Number(bill.round_off) || 0);
    const linesSum = lines.reduce((s, l) => s + l.taxable + l.tax, 0)
      + (Number(bill.charges_amount) || 0) + (Number(bill.round_off) || 0);
    if (Math.abs(value - linesSum) > 1) {
      issue('value_mismatch', ref, `Invoice value ${r2(value)} differs from its lines (${r2(linesSum)}) by more than ₹1`);
    }

    const rated = lines.filter(taxed);
    for (const g of byRate(rated)) {
      if (c.b2b) {
        b2b.push({
          gstin: c.gstin, receiver_name: bill.customer_name || '', invoice_number: bill.bill_number,
          invoice_date: dmy(bill.finalized_at), invoice_value: r2(value), pos: posLabel(c.pos),
          reverse_charge: 'N', applicable_pct: '', invoice_type: 'Regular B2B', ecom_gstin: '',
          rate: g.rate, taxable_value: r2(g.taxable), cess: 0,
          ...heads(g.tax, c.inter), _pos: c.pos, _idt: dmyJson(bill.finalized_at),
        });
      } else addB2c(c.pos, c.inter, g.rate, g.taxable, g.tax);
    }
    const tTaxable = rated.reduce((s, l) => s + l.taxable, 0);
    const tTax = rated.reduce((s, l) => s + l.tax, 0);
    const voucher = {
      date: dmy(bill.finalized_at), number: bill.bill_number, party: bill.customer_name || '',
      short_add: String(bill.customer_address || '').slice(0, 40),
    };
    if (rated.length) out31a.push({ ...voucher, taxable_value: r2(tTaxable), ...heads(tTax, c.inter), cess: 0 });

    const nilTaxable = lines.filter(nil).reduce((s, l) => s + l.taxable, 0);
    if (nilTaxable) {
      out31c.push({ ...voucher, taxable_value: r2(nilTaxable), igst: 0, cgst: 0, sgst: 0, cess: 0 });
      if (!c.b2b) nilB2cIntra += nilTaxable;
      else if (c.inter) nilB2bInter += nilTaxable;
      else nilB2bIntra += nilTaxable;
    }
    for (const l of lines) (c.b2b ? hsnB2bLines : hsnB2cLines).push({ ...l, inter: c.inter, sign: 1 });
  }
  if (hsnLengths.size > 1) {
    issue('hsn_length_mixed', null, `HSN codes have mixed lengths (${[...hsnLengths].sort().join(', ')} digits) — use one length`);
  }

  // --- Credit notes: B2B ones go to cdnr; B2C ones come off b2cs -------------
  const cdnr = [];
  for (const ret of input.returns) {
    const c = classify(ret, ownCode);
    const lines = pricedReturnLines(ret, defaultSac);
    const rated = lines.filter(taxed);
    for (const g of byRate(rated)) {
      if (c.b2b) {
        cdnr.push({
          gstin: c.gstin, receiver_name: ret.customer_name || '', note_number: ret.return_number,
          note_date: dmy(ret.returned_at), note_type: 'C', pos: posLabel(c.pos), reverse_charge: 'N',
          note_supply_type: 'Regular B2B', note_value: r2(ret.total), applicable_pct: '',
          rate: g.rate, taxable_value: r2(g.taxable), cess: 0,
          ...heads(g.tax, c.inter), _pos: c.pos, _ndt: dmyJson(ret.returned_at),
        });
      } else addB2c(c.pos, c.inter, g.rate, -g.taxable, -g.tax);
    }
    const tTaxable = rated.reduce((s, l) => s + l.taxable, 0);
    const tTax = rated.reduce((s, l) => s + l.tax, 0);
    const voucher = {
      date: dmy(ret.returned_at), number: ret.return_number, party: ret.customer_name || '',
      short_add: String(ret.customer_address || '').slice(0, 40),
    };
    if (rated.length) {
      const h = heads(tTax, c.inter);
      out31a.push({ ...voucher, taxable_value: -r2(tTaxable), igst: -h.igst, cgst: -h.cgst, sgst: -h.sgst, cess: 0 });
    }
    const nilTaxable = lines.filter(nil).reduce((s, l) => s + l.taxable, 0);
    if (nilTaxable) {
      out31c.push({ ...voucher, taxable_value: -r2(nilTaxable), igst: 0, cgst: 0, sgst: 0, cess: 0 });
      if (!c.b2b) nilB2cIntra -= nilTaxable;
      else if (c.inter) nilB2bInter -= nilTaxable;
      else nilB2bIntra -= nilTaxable;
    }
    for (const l of lines) (c.b2b ? hsnB2bLines : hsnB2cLines).push({ ...l, inter: c.inter, sign: -1 });
  }

  // ponytail: no b2cl — B2C POS is always our own state (no buyer state on bills).
  const b2cs = [...b2cGroups.values()]
    .filter((g) => r2(g.taxable) !== 0)
    .sort((a, b) => (a.pos === b.pos ? a.rate - b.rate : a.pos < b.pos ? -1 : 1))
    .map((g) => ({
      type: 'OE', pos: posLabel(g.pos), applicable_pct: '', rate: g.rate,
      taxable_value: r2(g.taxable), cess: 0, ecom_gstin: '',
      ...heads(g.tax, g.inter), _pos: g.pos, _inter: g.inter,
    }));
  const b2csSummary = {
    taxable_value: sumBy(b2cs, 'taxable_value'),
    igst: sumBy(b2cs, 'igst'), cgst: sumBy(b2cs, 'cgst'), sgst: sumBy(b2cs, 'sgst'),
  };
  b2csSummary.total_tax = r2(b2csSummary.igst + b2csSummary.cgst + b2csSummary.sgst);

  // GST Offline Tool "exemp" sheet. Only nil-rated (0%) sales are tracked;
  // exempt and non-GST columns stay 0.
  const exemp = [
    { description: 'Inter-State supplies to registered persons', nil: r2(nilB2bInter), exempted: 0, non_gst: 0 },
    { description: 'Intra-State supplies to registered persons', nil: r2(nilB2bIntra), exempted: 0, non_gst: 0 },
    { description: 'Inter-State supplies to unregistered persons', nil: 0, exempted: 0, non_gst: 0 },
    { description: 'Intra-State supplies to unregistered persons', nil: r2(nilB2cIntra), exempted: 0, non_gst: 0 },
  ];
  const hsnB2b = buildHsn(hsnB2bLines);
  const hsnB2c = buildHsn(hsnB2cLines);

  // --- Documents -------------------------------------------------------------
  const inv = buildDocs('Invoices for outward supply', [
    ...input.bills.map((b) => ({ number: b.bill_number })),
    ...input.voided.map((b) => ({ number: b.bill_number, cancelled: true })),
  ]);
  const cn = buildDocs('Credit Note', input.returns.map((r) => ({ number: r.return_number })));
  for (const g of [...inv.gaps, ...cn.gaps]) {
    const shown = g.missing.slice(0, 10).map((n) => `${g.prefix}${n}`).join(', ');
    issue('number_gap', g.prefix, `Numbers missing in series ${g.prefix}: ${shown}${g.missing.length > 10 ? ` (+${g.missing.length - 10} more)` : ''}`);
  }
  const docs = [...inv.rows, ...cn.rows];

  // --- Purchases (GSTR-3B 3.1(d), 4, 5) -------------------------------------
  const in31d = [], itcRcm = [], itcOther = [], itcIneligible = [], exInter = [], exIntra = [];
  for (const vb of input.vendorBills) {
    const sub = Number(vb.subtotal) || 0;
    const ratio = sub > 0 ? (sub - (Number(vb.discount_amount) || 0)) / sub : 1;
    let taxable = 0, exempt = 0;
    for (const l of vb.lines || []) {
      const v = Number(l.quantity) * Number(l.unit_price) * ratio;
      if (Number(l.tax_rate) > 0) taxable += v; else exempt += v;
    }
    const gstin = String(vb.vendor_gstin || '').toUpperCase();
    const row = {
      date: dmy(vb.invoice_date), number: vb.invoice_number, party: vb.vendor_name || '',
      short_add: String(vb.vendor_state || '').slice(0, 40),
      taxable_value: r2(taxable), igst: r2(vb.igst_amount), cgst: r2(vb.cgst_amount),
      sgst: r2(vb.sgst_amount), cess: r2(vb.cess_amount),
    };
    const hasTax = row.igst || row.cgst || row.sgst || row.cess;
    if (gstin && ownCode && gstin.slice(0, 2) !== ownCode && (row.cgst || row.sgst)) {
      issue('itc_head', vb.invoice_number, `${vb.vendor_name || 'Vendor'} is in another state (${gstin.slice(0, 2)}) but the bill has CGST/SGST — ITC should be IGST`);
    }
    if (hasTax) {
      if (vb.reverse_charge) {
        in31d.push(row);
        if (vb.itc_eligible) itcRcm.push(row); else itcIneligible.push(row);
      } else if (gstin) {
        (vb.itc_eligible ? itcOther : itcIneligible).push(row);
      }
    }
    if (exempt) {
      (vb.is_interstate ? exInter : exIntra).push({ ...row, taxable_value: r2(exempt), igst: 0, cgst: 0, sgst: 0, cess: 0 });
    }
  }

  const s31a = section('3.1(a)', 'Outward taxable supplies (other than zero rated, nil rated and exempted)', out31a);
  const s31d = section('3.1(d)', 'Inward supplies (liable to reverse charge)', in31d);
  const s4a3 = section('4(A)(3)', 'Inward supplies liable to reverse charge (other than 1 & 2)', itcRcm);
  const s4a5 = section('4(A)(5)', 'All other ITC', itcOther);
  const itcA = ['igst', 'cgst', 'sgst', 'cess'].reduce((t, k) => ({ ...t, [k]: r2(s4a3.totals[k] + s4a5.totals[k]) }), {});
  const itcB = { igst: 0, cgst: 0, sgst: 0, cess: 0 };
  const netItc = ['igst', 'cgst', 'sgst', 'cess'].reduce((t, k) => ({ ...t, [k]: r2(itcA[k] - itcB[k]) }), {});
  const payable = ['igst', 'cgst', 'sgst', 'cess'].reduce((t, k) => ({ ...t, [k]: r2(s31a.totals[k] + s31d.totals[k]) }), {});

  const gstr3b = {
    title: 'GSTR-3B Detailed Report',
    sections: [
      s31a,
      notTracked('3.1(b)', 'Outward taxable supplies (zero rated)'),
      section('3.1(c)', 'Other outward supplies (nil rated, exempted)', out31c),
      s31d,
      notTracked('3.1(e)', 'Non-GST outward supplies'),
      section('3.2', 'Inter-state supplies to unregistered persons, composition dealers and UIN holders', [],
        'Bills carry no buyer state: every B2C sale is treated as intra-state'),
      notTracked('4(A)(1)', 'Import of goods'),
      notTracked('4(A)(2)', 'Import of services'),
      s4a3,
      notTracked('4(A)(4)', 'Inward supplies from ISD'),
      s4a5,
      notTracked('4(B)(1)', 'ITC reversed as per rules 42 & 43 of CGST Rules'),
      notTracked('4(B)(2)', 'ITC reversed — others'),
      notTracked('4(D)(1)', 'ITC reclaimed'),
      section('4(D)(2)', 'Ineligible ITC u/s 16(4) & other restrictions', itcIneligible),
      section('5-inter', 'Exempt, nil-rated and non-GST inward supplies — inter-state', exInter),
      section('5-intra', 'Exempt, nil-rated and non-GST inward supplies — intra-state', exIntra),
    ],
    itc_available: itcA,
    itc_reversed: itcB,
    net_itc: netItc,
    summary: ['igst', 'cgst', 'sgst', 'cess'].map((k) => ({
      head: k.toUpperCase(), payable: payable[k], net_itc: netItc[k], net_liability: r2(payable[k] - netItc[k]),
    })),
  };

  // --- Cross-checks ----------------------------------------------------------
  const tax = (rows) => r2(sumBy(rows, 'igst') + sumBy(rows, 'cgst') + sumBy(rows, 'sgst'));
  const check = (name, left, right) => {
    const difference = r2(left - right);
    return { check: name, left: r2(left), right: r2(right), difference, result: Math.abs(difference) < 1 ? 'PASS' : 'FAIL' };
  };
  const b2bNet = sumBy(b2b, 'taxable_value') - sumBy(cdnr, 'taxable_value');
  const invoicesNet = inv.rows.reduce((s, r) => s + r.net_issued, 0);
  const reconciliation = [
    check('b2b − cdnr + b2cs taxable = GSTR-3B 3.1(a) taxable', b2bNet + b2csSummary.taxable_value, s31a.totals.taxable_value),
    check('hsn(b2b) taxable = b2b − cdnr taxable + B2B nil', sumBy(hsnB2b, 'taxable_value'), b2bNet + nilB2bIntra + nilB2bInter),
    check('hsn(b2c) taxable = b2cs taxable + B2C nil', sumBy(hsnB2c, 'taxable_value'), b2csSummary.taxable_value + nilB2cIntra),
    check('HSN tax = b2b − cdnr + b2cs tax', tax(hsnB2b) + tax(hsnB2c), tax(b2b) - tax(cdnr) + b2csSummary.total_tax),
    check('docs: invoices issued (net of cancelled) = sales bills', invoicesNet, input.bills.length),
    check('Data issues found', issues.length, 0),
  ];

  // --- GSTR-1 portal JSON ----------------------------------------------------
  const [y, m] = month.split('-');
  const itm = (r, i) => ({
    num: i + 1,
    itm_det: { txval: r.taxable_value, rt: r.rate, iamt: r.igst, camt: r.cgst, samt: r.sgst, csamt: 0 },
  });
  const group = (rows, key) => rows.reduce((acc, r) => acc.set(r[key], [...(acc.get(r[key]) || []), r]), new Map());
  const hsnJson = (rows) => rows.map((r, i) => ({
    num: i + 1, hsn_sc: r.hsn, desc: r.description, uqc: r.uqc.split('-')[0], qty: r.quantity,
    rt: r.rate, txval: r.taxable_value, iamt: r.igst, camt: r.cgst, samt: r.sgst, csamt: 0,
  }));
  const portalJson = {
    gstin: ownGstin,
    fp: `${m}${y}`,
    b2b: [...group(b2b, 'gstin')].map(([ctin, rows]) => ({
      ctin,
      inv: [...group(rows, 'invoice_number')].map(([inum, irows]) => ({
        inum, idt: irows[0]._idt, val: irows[0].invoice_value, pos: irows[0]._pos,
        rchrg: 'N', inv_typ: 'R', itms: irows.map(itm),
      })),
    })),
    b2cs: b2cs.map((r) => ({
      sply_ty: r._inter ? 'INTER' : 'INTRA', pos: r._pos, typ: 'OE', rt: r.rate,
      txval: r.taxable_value, iamt: r.igst, camt: r.cgst, samt: r.sgst, csamt: 0,
    })),
    cdnr: [...group(cdnr, 'gstin')].map(([ctin, rows]) => ({
      ctin,
      nt: [...group(rows, 'note_number')].map(([ntNum, nrows]) => ({
        ntty: 'C', nt_num: ntNum, nt_dt: nrows[0]._ndt, val: nrows[0].note_value, pos: nrows[0]._pos,
        rchrg: 'N', inv_typ: 'R', itms: nrows.map(itm),
      })),
    })),
    nil: {
      inv: [
        { sply_ty: 'INTRAB2B', expt_amt: 0, nil_amt: r2(nilB2bIntra), ngsup_amt: 0 },
        { sply_ty: 'INTRB2B', expt_amt: 0, nil_amt: r2(nilB2bInter), ngsup_amt: 0 },
        { sply_ty: 'INTRAB2C', expt_amt: 0, nil_amt: r2(nilB2cIntra), ngsup_amt: 0 },
        { sply_ty: 'INTRB2C', expt_amt: 0, nil_amt: 0, ngsup_amt: 0 },
      ],
    },
    hsn: { hsn_b2b: hsnJson(hsnB2b), hsn_b2c: hsnJson(hsnB2c) },
    doc_issue: {
      doc_det: [
        { doc_num: 1, doc_typ: 'Invoices for outward supply', rows: inv.rows },
        { doc_num: 5, doc_typ: 'Credit Note', rows: cn.rows },
      ].filter((d) => d.rows.length).map((d) => ({
        doc_num: d.doc_num, doc_typ: d.doc_typ,
        docs: d.rows.map((r, i) => ({
          num: i + 1, from: r.from, to: r.to, totnum: r.total, cancel: r.cancelled, net_issue: r.net_issued,
        })),
      })),
    },
  };

  // Internal helper fields stay out of the report rows.
  const clean = (rows) => rows.map((r) => Object.fromEntries(Object.entries(r).filter(([k]) => !k.startsWith('_'))));

  return {
    business: { name: business.name || '', gstin: ownGstin, state: business.state || '', state_code: ownCode },
    period: month,
    gstr1: {
      b2b: clean(b2b), b2cs: clean(b2cs), b2cs_summary: b2csSummary, cdnr: clean(cdnr), exemp,
      hsn_b2b: hsnB2b, hsn_b2c: hsnB2c, docs,
    },
    gstr3b,
    reconciliation,
    issues,
    portal_json: portalJson,
  };
}

module.exports = { STATES, posLabel, gstinValid, uqcFor, classify, buildHsn, buildDocs, buildPack };
