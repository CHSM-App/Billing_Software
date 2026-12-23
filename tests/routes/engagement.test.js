const request = require('supertest');
const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();

jest.mock('../../src/db', () => mockPool);
jest.mock('../../src/customers', () => ({
  ...jest.requireActual('../../src/customers'),
  upsertCustomer: jest.fn(() => Promise.resolve()),
  syncCustomers: jest.fn(() => Promise.resolve()),
  customersAllowed: jest.fn(async () => true),
}));
jest.mock('../../src/caption', () => ({
  LANGUAGES: { en: 'English', mr: 'Marathi', hi: 'Hindi' },
  isConfigured: jest.fn(() => true),
  generateCaptions: jest.fn(async () => ['one', 'two', 'three']),
}));
jest.mock('../../src/engagement', () => ({
  ...jest.requireActual('../../src/engagement'),
  runAll: jest.fn(async () => ({ businesses: 2, queued: 3 })),
}));

const app = require('../../src/server');
const { authHeader } = require('../helpers/auth');
const { runAll } = require('../../src/engagement');

const owner = () => authHeader({ role: 'owner' });
// getSettings reads two result sets (settings row, template rows).
beforeEach(() => {
  mockRequest.reset();
  mockRequest.query.mockImplementation(() =>
    Promise.resolve({ recordset: [], recordsets: [[], []], rowsAffected: [1] }));
  runAll.mockClear();
});

describe('owner API', () => {
  test.each(['cashier', 'server'])('%s gets 403', async (role) => {
    expect((await request(app).get('/api/engagement/settings').set(authHeader({ role }))).status).toBe(403);
  });

  test('everything is off by default, with the default wording', async () => {
    const res = await request(app).get('/api/engagement/settings').set(owner());
    expect(res.status).toBe(200);
    expect(res.body).toMatchObject({ birthday_on: false, miss_you_on: false, max_per_30d: 4 });
    expect(res.body.templates.birthday).toContain('{name}');
  });

  test.each([
    [{ max_per_30d: 0 }], [{ birthday_days_before: 31 }], [{ miss_you_fallback_days: 3.5 }],
    [{ templates: { sale: 'hi' } }], [{ templates: { birthday: 'x'.repeat(401) } }],
  ])('rejects %j', async (body) => {
    expect((await request(app).put('/api/engagement/settings').set(owner()).send(body)).status).toBe(400);
  });

  test('saves flags', async () => {
    const res = await request(app).put('/api/engagement/settings').set(owner())
      .send({ birthday_on: true, templates: { birthday: 'Hi {name}!' } });
    expect(res.status).toBe(200);
  });
});

describe('daily trigger', () => {
  const OLD = process.env.ENGAGEMENT_RUN_KEY;
  afterEach(() => { process.env.ENGAGEMENT_RUN_KEY = OLD; });

  test('off when no key is configured', async () => {
    delete process.env.ENGAGEMENT_RUN_KEY;
    expect((await request(app).post('/internal/engagement/run')).status).toBe(401);
    expect((await request(app).post('/internal/engagement/run').set('Authorization', 'Bearer ')).status).toBe(401);
    expect(runAll).not.toHaveBeenCalled();
  });

  test('wrong key is refused, right key runs', async () => {
    process.env.ENGAGEMENT_RUN_KEY = 'secret-key';
    expect((await request(app).post('/internal/engagement/run').set('Authorization', 'Bearer nope')).status).toBe(401);
    const ok = await request(app).post('/internal/engagement/run').set('Authorization', 'Bearer secret-key');
    expect(ok.status).toBe(200);
    expect(ok.body).toEqual({ businesses: 2, queued: 3 });
  });
});

describe('preview', () => {
  test('renders the default wording with a sample name', async () => {
    const res = await request(app).get('/api/engagement/preview?kind=birthday').set(owner());
    expect(res.status).toBe(200);
    expect(res.body.message).toContain('Hi Asha');
  });
  test('unknown kind is 400', async () => {
    expect((await request(app).get('/api/engagement/preview?kind=sale').set(owner())).status).toBe(400);
  });
});

describe('caption', () => {
  const caption = require('../../src/caption');
  const post = (b) => request(app).post('/api/engagement/caption').set(owner()).send(b);
  test('returns captions and sends nothing', async () => {
    const res = await post({ idea: 'Sunday 20% off pizza', language: 'mr' });
    expect(res.status).toBe(200);
    expect(res.body.captions).toEqual(['one', 'two', 'three']);
  });
  test.each([[{ idea: 'hi' }], [{ idea: 'x'.repeat(301) }], [{ idea: 'good offer', language: 'fr' }]])('rejects %j', async (b) => {
    expect((await post(b)).status).toBe(400);
  });
  test('503 when not set up', async () => {
    caption.isConfigured.mockReturnValueOnce(false);
    expect((await post({ idea: 'good offer' })).status).toBe(503);
  });
  test('staff cannot use it', async () => {
    const res = await request(app).post('/api/engagement/caption').set(authHeader({ role: 'cashier' })).send({ idea: 'good offer' });
    expect(res.status).toBe(403);
  });
});

describe('offer settings and lookup', () => {
  test.each([
    [{ offer_type: 'bogus' }], [{ birthday_offer: -1 }], [{ offer_valid_days: 0 }],
    [{ offer_type: 'percent', birthday_offer: 150 }],
  ])('rejects %j', async (body) => {
    expect((await request(app).put('/api/engagement/settings').set(owner()).send(body)).status).toBe(400);
  });
  test('saves a percent offer', async () => {
    const res = await request(app).put('/api/engagement/settings').set(owner())
      .send({ offer_type: 'percent', birthday_offer: 10, offer_valid_days: 7, offer_max: 150 });
    expect(res.status).toBe(200);
  });
  test('any staff can look up offers; needs a login', async () => {
    expect((await request(app).get('/api/offers?phone=9876543210')).status).toBe(401);
    const res = await request(app).get('/api/offers?phone=9876543210').set(authHeader({ role: 'cashier' }));
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ offers: [] });
  });
  test("offers are looked up for this shop only, by the customer's phone", async () => {
    mockRequest.reset();
    mockRequest.recordset = [{ id: 'o1', kind: 'voucher', type: 'flat', value: 50 }];
    const res = await request(app).get('/api/offers?phone=9876543210').set(authHeader({ role: 'cashier' }));
    expect(res.body.offers).toEqual([expect.objectContaining({ id: 'o1', value: 50 })]);
    expect(mockRequest.query.mock.calls[0][0]).toMatch(/o\.business_id = @b/);
  });
  test('a lookup failure is a 500, not an empty list', async () => {
    mockRequest.reset();
    mockRequest.query.mockRejectedValueOnce(new Error('db down'));
    const res = await request(app).get('/api/offers?phone=9876543210').set(authHeader({ role: 'cashier' }));
    expect(res.status).toBe(500);
  });
});

describe('audience', () => {
  test('returns the count for a known group', async () => {
    mockRequest.reset();
    mockRequest.recordset = [{ n: 7 }];
    const res = await request(app).get('/api/engagement/audience?group=lapsed').set(owner());
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ count: 7 });
  });
  test('rejects an unknown group', async () => {
    const res = await request(app).get('/api/engagement/audience?group=everyone').set(owner());
    expect(res.status).toBe(400);
  });
  test('owner only', async () => {
    const res = await request(app).get('/api/engagement/audience?group=all').set(authHeader({ role: 'cashier' }));
    expect(res.status).toBe(403);
  });
});

describe('campaigns (drafts)', () => {
  const ok = { name: 'Sunday offer', message: 'Come on Sunday', audience: 'all' };
  test('saves a draft', async () => {
    mockRequest.reset();
    mockRequest.recordset = [{ id: 'x', ...ok, status: 'draft' }];
    const res = await request(app).post('/api/engagement/campaigns').set(owner()).send(ok);
    expect(res.status).toBe(201);
    expect(res.body.status).toBe('draft');
  });
  test.each([
    [{ ...ok, name: '' }],
    [{ ...ok, message: '' }],
    [{ ...ok, message: 'x'.repeat(501) }],
    [{ ...ok, audience: 'everyone' }],
  ])('rejects bad input %#', async (body) => {
    const res = await request(app).post('/api/engagement/campaigns').set(owner()).send(body);
    expect(res.status).toBe(400);
  });
  test('owner only', async () => {
    const res = await request(app).post('/api/engagement/campaigns').set(authHeader({ role: 'cashier' })).send(ok);
    expect(res.status).toBe(403);
  });
  test('delete of a bad id is a 404', async () => {
    const res = await request(app).delete('/api/engagement/campaigns/nope').set(owner());
    expect(res.status).toBe(404);
  });
});

describe('campaign edit', () => {
  const ok = { name: 'Sunday offer', message: 'Come on Sunday', audience: 'regular' };
  const id = '11111111-1111-1111-1111-111111111111';
  test('updates a draft', async () => {
    mockRequest.reset();
    mockRequest.rowsAffected = [1];
    const res = await request(app).put(`/api/engagement/campaigns/${id}`).set(owner()).send(ok);
    expect(res.status).toBe(200);
  });
  test('404 when it is not a draft of this business', async () => {
    mockRequest.reset();
    mockRequest.rowsAffected = [0];
    const res = await request(app).put(`/api/engagement/campaigns/${id}`).set(owner()).send(ok);
    expect(res.status).toBe(404);
  });
  test('rejects bad input', async () => {
    const res = await request(app).put(`/api/engagement/campaigns/${id}`).set(owner()).send({ ...ok, audience: 'x' });
    expect(res.status).toBe(400);
  });
});
