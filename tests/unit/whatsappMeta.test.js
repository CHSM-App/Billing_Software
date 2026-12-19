/**
 * whatsapp.js with sending ON — the Meta Cloud API payloads. fetch is mocked;
 * nothing leaves the machine.
 */
const { makeDbMock } = require('../helpers/db');
const { mockPool, mockRequest } = makeDbMock();
jest.mock('../../src/db', () => mockPool);

process.env.WHATSAPP_ENABLED = 'true';
process.env.WHATSAPP_ADMIN_PHONE = '9000000001';
process.env.WA_API_VERSION = 'v25.0';
process.env.WA_PHONE_NUMBER_ID = '111222';
process.env.WA_TOKEN = 'test-token';

const wa = require('../../src/whatsapp');

const ok = (id = 'wamid.X') =>
  ({ ok: true, status: 200, json: async () => ({ messages: [{ id }] }) });
let originalEnv;

beforeEach(() => {
  mockRequest.reset();
  mockRequest.query.mockResolvedValue({ recordset: [], rowsAffected: [1] });
  global.fetch = jest.fn().mockResolvedValue(ok());
  originalEnv = process.env.NODE_ENV;
});
afterEach(() => { process.env.NODE_ENV = originalEnv; });

const sent = () => {
  const [url, opts] = global.fetch.mock.calls[0];
  return { url, auth: opts.headers.Authorization, body: JSON.parse(opts.body) };
};

test('bill link: vittam_bill_link with named params', async () => {
  const r = await wa.sendBillLink({
    phone: '9876543210', shopName: 'Sharma, Tyres', billNumber: 'INV-1', receiptUrl: 'https://x/r/1',
  });
  expect(r).toEqual({ sent: true, campaignId: 'wamid.X' });
  const s = sent();
  expect(s.url).toBe('https://graph.facebook.com/v25.0/111222/messages');
  expect(s.auth).toBe('Bearer test-token');
  expect(s.body).toEqual({
    messaging_product: 'whatsapp',
    to: '919876543210',
    type: 'template',
    template: {
      name: 'vittam_bill_link',
      language: { code: 'en' },
      components: [{ type: 'body', parameters: [
        { type: 'text', parameter_name: 'store_name', text: 'Sharma, Tyres' },
        { type: 'text', parameter_name: 'bill_number', text: 'INV-1' },
        { type: 'text', parameter_name: 'bill_link', text: 'https://x/r/1' },
      ] }],
    },
  });
});

test('onboarding + demo alerts go to the admin, only in production', async () => {
  process.env.NODE_ENV = 'test';
  expect((await wa.sendOnboardingAlert({ businessName: 'B' })).skipped).toBe(true);
  expect(global.fetch).not.toHaveBeenCalled();

  process.env.NODE_ENV = 'production';
  await wa.sendOnboardingAlert({
    businessName: 'ABC', ownerName: 'Ravi', phone: '9876543210', businessType: 'retail',
  });
  let s = sent();
  expect(s.body.to).toBe('919000000001');
  expect(s.body.template.name).toBe('vittam_onboarding');
  expect(s.body.template.components[0].parameters.map((p) => p.parameter_name))
    .toEqual(['business_name', 'owner_name', 'owner_phone', 'business_type']);

  global.fetch.mockClear();
  await wa.sendDemoRequest({
    name: 'Rahul', mobile: '9876543210', businessType: 'Retail',
    date: '05 Dec', time: '', currentSoftware: 'Line 1\nLine 2',
  });
  s = sent();
  expect(s.body.template.name).toBe('vittam_demo');
  const p = Object.fromEntries(
    s.body.template.components[0].parameters.map((x) => [x.parameter_name, x.text]));
  expect(p.preferred_time).toBe('-'); // Meta rejects an empty param
  expect(p.current_billing_software).toBe('Line 1 · Line 2'); // and newlines
});

test('OTP: qless_otp with the code in the body and the copy-code button', async () => {
  await expect(wa.sendOtp('9876543210', 'forgot_pin')).resolves.toEqual({ sent: true });
  const t = sent().body.template;
  expect(t.name).toBe('qless_otp');
  expect(t.language.code).toBe('en_US');
  const code = t.components[0].parameters[0].text;
  expect(code).toMatch(/^\d{6}$/);
  expect(t.components[0].parameters[1].text).toBe('PIN reset');
  expect(t.components[1]).toEqual({
    type: 'button', sub_type: 'url', index: '0', parameters: [{ type: 'text', text: code }],
  });
});

test('a Meta error is returned, never thrown; OTP failure throws the friendly error', async () => {
  global.fetch.mockResolvedValue({
    ok: false, status: 400, json: async () => ({ error: { message: 'Template not found' } }),
  });
  expect(await wa.sendBillLink({ phone: '9876543210', shopName: 'S', billNumber: '1', receiptUrl: 'u' }))
    .toEqual({ sent: false, error: 'Template not found' });
  await expect(wa.sendOtp('9876543210', 'register')).rejects.toThrow('Failed to send OTP');

  global.fetch.mockRejectedValue(new Error('timeout'));
  expect((await wa.sendBillLink({ phone: '9876543210', shopName: 'S', billNumber: '1', receiptUrl: 'u' })).error)
    .toBe('timeout');
});

test('missing WA credentials: not sent, no HTTP call', async () => {
  const token = process.env.WA_TOKEN;
  delete process.env.WA_TOKEN;
  try {
    expect(await wa.sendBillLink({ phone: '9876543210', shopName: 'S', billNumber: '1', receiptUrl: 'u' }))
      .toEqual({ sent: false, error: 'WhatsApp (Meta) not configured' });
    expect(global.fetch).not.toHaveBeenCalled();
  } finally {
    process.env.WA_TOKEN = token;
  }
});
