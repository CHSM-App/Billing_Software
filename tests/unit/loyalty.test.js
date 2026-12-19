jest.mock('../../src/db', () => require('../helpers/db').makeDbMock().mockPool);
const { pointsFor, clampRedeem } = require('../../src/loyalty');

const S = { enabled: true, earn_points: 200, earn_per_amount: 1000, point_value: 1,
  min_redeem_points: 0, max_redeem_pct: 100 };

describe('pointsFor', () => {
  test('200 points per ₹1,000, rounded down', () => {
    expect(pointsFor(1000, S)).toBe(200);
    expect(pointsFor(999, S)).toBe(199);
    expect(pointsFor(4.9, S)).toBe(0);
  });
  test('nothing for zero / negative / bad rule', () => {
    expect(pointsFor(0, S)).toBe(0);
    expect(pointsFor(-5, S)).toBe(0);
    expect(pointsFor(100, { ...S, earn_per_amount: 0 })).toBe(0);
  });
});

describe('clampRedeem', () => {
  const base = { requested: 500, balance: 300, headroom: 1000, subtotal: 1000 };
  test('never above the balance', () => expect(clampRedeem(base, S)).toBe(300));
  test('never above the room left on the bill', () =>
    expect(clampRedeem({ ...base, balance: 900, headroom: 120 }, S)).toBe(120));
  test('respects max % of the bill', () =>
    expect(clampRedeem({ ...base, balance: 900 }, { ...S, max_redeem_pct: 20 })).toBe(200));
  test('point value scales the points', () =>
    expect(clampRedeem({ ...base, balance: 900, requested: 900 }, { ...S, point_value: 2 })).toBe(500));
  test('below the minimum redeem is nothing', () =>
    expect(clampRedeem(base, { ...S, min_redeem_points: 400 })).toBe(0));
  test('disabled is nothing', () => expect(clampRedeem(base, { ...S, enabled: false })).toBe(0));
  test('garbage request is nothing', () =>
    expect(clampRedeem({ ...base, requested: NaN }, S)).toBe(0));
});

describe('sweep → points message', () => {
  const { pool } = require('../../src/db');
  const whatsapp = require('../../src/whatsapp');
  const { sweep } = require('../../src/loyalty');
  const q = () => pool.request().query;
  const row = { bill_id: 'B1', points: 120, customer_id: 'C1', phone: '9000000011', balance: 450, shop: 'Demo Shop' };
  // calls in order: settings, db clock, earn insert, void insert, new earns, campaign row, status update
  const script = (extra) => {
    q().mockReset();
    q().mockResolvedValueOnce({ recordset: [{ enabled: 1, enabled_at: new Date(0), earn_points: 200, earn_per_amount: 1000 }] })
      .mockResolvedValueOnce({ recordset: [{ t: new Date() }] })
      .mockResolvedValueOnce({ recordset: [] })
      .mockResolvedValueOnce({ recordset: [] })
      .mockResolvedValueOnce({ recordset: [row] });
    extra();
  };
  let send;
  beforeEach(() => { send = jest.spyOn(whatsapp, 'sendPointsMessage').mockResolvedValue({ sent: true }); });
  afterEach(() => { send.mockRestore(); delete process.env.WHATSAPP_TPL_POINTS; });

  test('no template configured: nothing is sent', async () => {
    script(() => {});
    await sweep('biz');
    expect(send).not.toHaveBeenCalled();
  });
  test('sends earned + balance once and records it', async () => {
    process.env.WHATSAPP_TPL_POINTS = '77';
    script(() => q().mockResolvedValueOnce({ recordset: [{ id: 'M1' }] }).mockResolvedValueOnce({ recordset: [] }));
    await sweep('biz');
    expect(send).toHaveBeenCalledWith({ phone: '9000000011', shopName: 'Demo Shop', earned: 120, balance: 450 });
    expect(q()).toHaveBeenLastCalledWith(expect.stringContaining('UPDATE campaign_messages'));
  });
  test('already messaged for this bill: not sent again', async () => {
    process.env.WHATSAPP_TPL_POINTS = '77';
    script(() => q().mockRejectedValueOnce(Object.assign(new Error('dup'), { number: 2627 })));
    await sweep('biz');
    expect(send).not.toHaveBeenCalled();
  });
});
