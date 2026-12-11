# Ask price when adding an item (optional, per shop)

**Problem:** some hotels have no fixed rates; the price changes every order.

**Flow:** Billing Setup → "Ask price when adding an item" (off by default).
With it on, adding an item (tap in the list, a size row, or a barcode scan)
opens a box with **Price** (prefilled with the catalog / price-list price) and
**Qty** (1). Add puts the line on the bill at that price.

Rules:
- Item already on the bill → the box opens with its current price and qty and
  SETS them (one line per item, like the qty box).
- +/−, swipe and the qty box still change qty only, without the box.
- The price is the line's `priceOverride`, same as the order-card price editor.
  Staff the owner locked out of price edits get the price field disabled
  (user's choice); the server ignores their overrides anyway.
- Unchanged price → no override, so the line stays on its price list.
- No backend pricing change; no migration (flag lives in `bill_settings` JSON).

## Files
- Backend: `billSettings.js` (`ask_price_on_add` flag) + one unit test.
- Frontend: `bill_settings.dart` (field), `billing_setup_screen.dart` (switch),
  `home_screen.dart` (`_addItemAsking`, used by onAdd / onVariantAdd /
  `_addScannedItem`), l10n `billSetupAskPrice*`.

## Undo
`git apply -R docs/experiments/ask_price_on_add.patch`
