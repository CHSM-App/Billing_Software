// GET /api/offers?phone= — vouchers this customer can use now. Any logged-in
// staff (the cashier asks at billing); the owner creates them via /api/engagement.
const express = require('express');
const { requireAuth } = require('../auth');
const logger = require('../logger');
const offers = require('../offers');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res) => {
  try {
    return res.json({ offers: await offers.findFor(req.user.business_id, req.query.phone) });
  } catch (err) {
    logger.error({ err }, 'offers lookup error');
    return res.status(500).json({ error: 'Failed to load offers' });
  }
});

module.exports = router;
