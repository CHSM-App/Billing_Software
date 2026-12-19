// Marketing caption generator. TEXT ONLY: nothing here sends a message or touches
// customers — the owner copies a caption and posts it wherever they like.
//
// Config (backend/.env): ANTHROPIC_API_KEY, and CAPTION_MODEL (falls back to
// PURCHASE_SCAN_MODEL so no second setting is needed). Unset = 503 "not set up".

const Anthropic = require('@anthropic-ai/sdk');

const LANGUAGES = { en: 'English', mr: 'Marathi', hi: 'Hindi' };

const SYSTEM = `You write short promotional captions for a small Indian shop or restaurant, to be copied into a WhatsApp status, WhatsApp message or Instagram post.
Rules:
- Write exactly 3 different captions, each under 300 characters, in the requested language (Marathi/Hindi in Devanagari script).
- Use only the offer, dates and prices the owner gives. Never invent a discount, price, date, phone number or claim.
- Friendly, warm, simple words. At most 2-3 emojis per caption. No hashtags.
- Mention the shop name once at most.`;

const SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['captions'],
  properties: { captions: { type: 'array', items: { type: 'string' } } },
};

let _client; let _key;
function client(apiKey) {
  if (!_client || _key !== apiKey) { _client = new Anthropic({ apiKey, timeout: 30 * 1000, maxRetries: 1 }); _key = apiKey; }
  return _client;
}

const config = () => ({
  apiKey: process.env.ANTHROPIC_API_KEY || '',
  model: process.env.CAPTION_MODEL || process.env.PURCHASE_SCAN_MODEL || '',
});
const isConfigured = () => { const c = config(); return !!(c.apiKey && c.model); };

/** Returns up to 3 captions. Throws on an unusable model answer. */
async function generateCaptions({ idea, language, shopName, businessType }) {
  const { apiKey, model } = config();
  const response = await client(apiKey).messages.create({
    model,
    max_tokens: 1200,
    system: SYSTEM,
    messages: [{
      role: 'user',
      content: `Shop: ${shopName} (${businessType})\nLanguage: ${LANGUAGES[language]}\nWhat to promote:\n<idea>${idea}</idea>`,
    }],
    output_config: { format: { type: 'json_schema', schema: SCHEMA } },
  });
  if (response.stop_reason === 'refusal') throw new Error('model refused');
  const text = (response.content || []).find((b) => b.type === 'text')?.text;
  const captions = JSON.parse(text).captions
    .map((c) => String(c).trim()).filter(Boolean).slice(0, 3);
  if (!captions.length) throw new Error('no captions returned');
  return captions;
}

module.exports = { LANGUAGES, isConfigured, generateCaptions };
