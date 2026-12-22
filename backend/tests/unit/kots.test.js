// stockLedger (BUSINESS_DATE_SQL) pulls in the pool; keep it off the network.
jest.mock('../../src/db', () => require('../helpers/db').makeDbMock().mockPool);

const { kotDelta, issueKot } = require('../../src/kots');

// A dish row as DISHES_SQL returns it: on the order now (cur) vs sent so far.
const dish = (item_name, cur, sent, extra = {}) =>
  ({ bill_status: 'draft', kot_count: sent ? 1 : 0, item_id: 'i-' + item_name, variant_id: null, item_name, cur, sent, ...extra });

describe('kotDelta', () => {
  test('a new order sends every dish', () => {
    const { add, cancel } = kotDelta([dish('Thali', 2, 0), dish('Lassi', 1, 0)]);
    expect(add.map((l) => [l.item_name, l.quantity])).toEqual([['Thali', 2], ['Lassi', 1]]);
    expect(cancel).toEqual([]);
  });

  test('an add-on sends only the extra', () => {
    const { add, cancel } = kotDelta([dish('Thali', 3, 2), dish('Naan', 2, 0), dish('Lassi', 1, 1)]);
    expect(add.map((l) => [l.item_name, l.quantity])).toEqual([['Thali', 1], ['Naan', 2]]);
    expect(cancel).toEqual([]);
  });

  test('a reduction is a negative cancel line', () => {
    const { add, cancel } = kotDelta([dish('Lassi', 1, 3), dish('Thali', 0, 2)]);
    expect(add).toEqual([]);
    expect(cancel.map((l) => [l.item_name, l.quantity])).toEqual([['Lassi', -2], ['Thali', -2]]);
  });

  test('re-adding a cancelled dish sends it again', () => {
    // Sent 1, cancelled 1 (sum 0), now back on the order.
    expect(kotDelta([dish('Lassi', 1, 0)]).add[0].quantity).toBe(1);
  });

  test('closing takes back everything sent, ignoring what is on the order', () => {
    const { add, cancel } = kotDelta([dish('Thali', 2, 2), dish('Naan', 1, 0)], { closing: true });
    expect(add).toEqual([]);
    expect(cancel.map((l) => [l.item_name, l.quantity])).toEqual([['Thali', -2]]);
  });

  test('decimal quantities compare exactly', () => {
    expect(kotDelta([dish('Paneer', 0.3, 0.1 + 0.2)])).toEqual({ add: [], cancel: [] });
    expect(kotDelta([dish('Paneer', 1.5, 1)]).add[0].quantity).toBe(0.5);
  });

  test('the empty row of a bill with no dishes yields nothing', () => {
    expect(kotDelta([{ bill_status: 'draft', kot_count: 0, item_name: null }])).toEqual({ add: [], cancel: [] });
  });
});

describe('issueKot', () => {
  // A transaction whose first query answers DISHES_SQL with `rows` and whose
  // inserts answer with sequential KOT numbers. Records each insert's inputs.
  function fakeTx(rows) {
    const inserts = [];
    let next = 41;
    return {
      inserts,
      request() {
        const inputs = {};
        const r = {
          input(name, _t, v) { inputs[name] = v; return r; },
          query: jest.fn(async (q) => {
            if (q.includes('INSERT INTO kots')) {
              inserts.push(inputs);
              return { recordset: [{ kot_no: next++ }] };
            }
            return { recordset: rows };
          }),
        };
        return r;
      },
    };
  }

  test('first round is a "new" KOT', async () => {
    const tx = fakeTx([dish('Thali', 2, 0)]);
    const kots = await issueKot(tx, 'biz', 'bill', { userId: 'u1' });
    expect(kots).toHaveLength(1);
    expect(kots[0]).toMatchObject({ kind: 'new', kot_no: 41 });
    expect(tx.inserts[0]).toMatchObject({ kind: 'new', created_by: 'u1', qty0: 2, item_name0: 'Thali' });
  });

  test('a later round is an "addon"', async () => {
    const tx = fakeTx([dish('Thali', 3, 2)]);
    const [kot] = await issueKot(tx, 'biz', 'bill', {});
    expect(kot.kind).toBe('addon');
    expect(kot.items).toEqual([expect.objectContaining({ item_name: 'Thali', quantity: 1 })]);
  });

  test('add and cancel in one save are two KOTs, numbered in turn', async () => {
    const tx = fakeTx([dish('Naan', 2, 0, { kot_count: 1 }), dish('Lassi', 0, 1)]);
    const kots = await issueKot(tx, 'biz', 'bill', { reason: 'Guest cancelled' });
    expect(kots.map((k) => [k.kind, k.kot_no])).toEqual([['addon', 41], ['cancel', 42]]);
    expect(tx.inserts[1]).toMatchObject({ reason: 'Guest cancelled', qty0: -1 });
  });

  test('taking back a sent dish without a reason still cancels it', async () => {
    const [kot] = await issueKot(fakeTx([dish('Lassi', 0, 1)]), 'biz', 'bill', {});
    expect(kot).toMatchObject({ kind: 'cancel', reason: 'Not given' });
  });

  test('addOnly (a QR diner) ignores reductions and needs no reason', async () => {
    const tx = fakeTx([dish('Naan', 1, 0, { kot_count: 1 }), dish('Lassi', 0, 1)]);
    const kots = await issueKot(tx, 'biz', 'bill', { addOnly: true });
    expect(kots.map((k) => k.kind)).toEqual(['addon']);
  });

  test('closing cancels everything sent, with a default reason', async () => {
    const tx = fakeTx([dish('Thali', 2, 2, { bill_status: 'voided' })]);
    const [kot] = await issueKot(tx, 'biz', 'bill', { closing: true });
    expect(kot).toMatchObject({ kind: 'cancel', reason: 'Order cancelled' });
  });

  test('a settled bill never talks to the kitchen', async () => {
    const tx = fakeTx([dish('Thali', 3, 2, { bill_status: 'finalized' })]);
    expect(await issueKot(tx, 'biz', 'bill', {})).toEqual([]);
    expect(tx.inserts).toEqual([]);
  });

  test('a retail shop holds orders but has no kitchen: no KOT', async () => {
    const tx = fakeTx([dish('Soap', 2, 0, { business_type: 'retail' })]);
    expect(await issueKot(tx, 'biz', 'bill', {})).toEqual([]);
  });

  test('nothing changed → no KOT', async () => {
    const tx = fakeTx([dish('Thali', 2, 2)]);
    expect(await issueKot(tx, 'biz', 'bill', {})).toEqual([]);
  });
});
