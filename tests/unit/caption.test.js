// caption.js — the marketing caption generator. The SDK is mocked: these check
// what we send the model and how its answer is cleaned up, never a real call.
const mockCreate = jest.fn();
jest.mock('@anthropic-ai/sdk', () => jest.fn(() => ({ messages: { create: mockCreate } })));

const Anthropic = require('@anthropic-ai/sdk');
const { isConfigured, generateCaptions, LANGUAGES } = require('../../src/caption');

const ENV = ['ANTHROPIC_API_KEY', 'CAPTION_MODEL', 'PURCHASE_SCAN_MODEL'];
const saved = {};
beforeAll(() => ENV.forEach((k) => { saved[k] = process.env[k]; }));
afterAll(() => ENV.forEach((k) => {
  if (saved[k] === undefined) delete process.env[k]; else process.env[k] = saved[k];
}));
beforeEach(() => {
  ENV.forEach((k) => delete process.env[k]);
  mockCreate.mockReset();
});

const answer = (captions, extra = {}) => mockCreate.mockResolvedValue({
  stop_reason: 'end_turn',
  content: [{ type: 'text', text: JSON.stringify({ captions }) }],
  ...extra,
});
const ask = (over = {}) => generateCaptions({
  idea: '20% off thali this Sunday', language: 'mr', shopName: 'Sai Bhojnalay',
  businessType: 'restaurant_with_tables', ...over,
});

describe('isConfigured', () => {
  test('needs both a key and a model', () => {
    expect(isConfigured()).toBe(false);
    process.env.ANTHROPIC_API_KEY = 'k';
    expect(isConfigured()).toBe(false);
    process.env.CAPTION_MODEL = 'm';
    expect(isConfigured()).toBe(true);
  });

  test('falls back to the purchase-scan model, so one setting is enough', () => {
    process.env.ANTHROPIC_API_KEY = 'k';
    process.env.PURCHASE_SCAN_MODEL = 'scan-model';
    expect(isConfigured()).toBe(true);
  });
});

describe('generateCaptions', () => {
  beforeEach(() => {
    process.env.ANTHROPIC_API_KEY = 'k';
    process.env.CAPTION_MODEL = 'caption-model';
  });

  test('sends the shop, the language by name and the idea inside <idea> tags', async () => {
    answer(['a']);
    await ask();
    const req = mockCreate.mock.calls[0][0];
    expect(req.model).toBe('caption-model');
    const prompt = req.messages[0].content;
    expect(prompt).toContain('Shop: Sai Bhojnalay (restaurant_with_tables)');
    expect(prompt).toContain(`Language: ${LANGUAGES.mr}`);
    expect(prompt).toContain('<idea>20% off thali this Sunday</idea>');
    // Structured output, so the answer always parses.
    expect(req.output_config.format.type).toBe('json_schema');
  });

  test('CAPTION_MODEL wins over the purchase-scan model', async () => {
    process.env.PURCHASE_SCAN_MODEL = 'scan-model';
    answer(['a']);
    await ask();
    expect(mockCreate.mock.calls[0][0].model).toBe('caption-model');
  });

  test('trims, drops blanks and keeps at most three', async () => {
    answer(['  one ', '', '   ', 'two', 'three', 'four']);
    expect(await ask()).toEqual(['one', 'two', 'three']);
  });

  test('a refusal is an error, not an empty list', async () => {
    answer(['x'], { stop_reason: 'refusal' });
    await expect(ask()).rejects.toThrow('model refused');
  });

  test('nothing usable back is an error', async () => {
    answer(['', '  ']);
    await expect(ask()).rejects.toThrow('no captions returned');
  });

  test('unparseable text throws', async () => {
    mockCreate.mockResolvedValue({ stop_reason: 'end_turn', content: [{ type: 'text', text: 'not json' }] });
    await expect(ask()).rejects.toThrow();
  });

  test('the client is reused until the key changes', async () => {
    answer(['a']);
    await ask();
    await ask();
    const made = Anthropic.mock.calls.length;
    process.env.ANTHROPIC_API_KEY = 'k2';
    await ask();
    expect(Anthropic.mock.calls.length).toBe(made + 1);
    expect(Anthropic.mock.calls.at(-1)[0]).toEqual(expect.objectContaining({ apiKey: 'k2' }));
  });
});
