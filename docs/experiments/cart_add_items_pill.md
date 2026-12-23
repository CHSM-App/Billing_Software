# Tweak: phone cart sheet "order bar" header

Status: **trial**, unstaged (2026-12-23).

- History: it started as an "Add items" pill, and was reworked the same day into this order bar
  after the pill layout looked poor on a phone.
- Undo order: three tweaks were made together. Undo them newest first: `table_grid_snap`, then
  `add_to_cart_fly`, then this one. This patch only reverses once `add_to_cart_fly` is undone,
  because both change `home_screen.dart`.

```sh
git apply -R --check docs/experiments/cart_add_items_pill.patch   # preview
git apply -R docs/experiments/cart_add_items_pill.patch
```

## Why

Staff opening the cart sheet did not see how to close it and add one more item. The first fix, a
pill beside the header controls, made the top of the sheet look cluttered.

## Change (`home_screen.dart`, phone sheet only; the wide side panel header is unchanged)

The top of the sheet now has three parts, top to bottom:

```
               ────                      drag handle
 (⌄)  Take away ▾             👁  🗑     order bar
      Order #12 · 9 items
╭──────────────────────────────────╮
│        ＋  Add more items         │     full-width soft button
╰──────────────────────────────────╯
```

- **⌄ button:** a 40 px round button that closes the sheet.
- **Title:** what the order is.
  - Restaurants with tables: the table picker, shown as plain text with ▾. Pick a table for a new
    order, or move a saved one.
  - Otherwise: just the text "Take away" or "Table 5".
- **Subtitle:** "Order #12 · 9 items" (only the item count until the order has a number), plus the
  green tick for a retail order whose items are all ticked off.
- **Actions on the right:** price list, preview, KOTs and clear. These are the same widgets as the
  side panel's header, now shared through one `actions` list.
- **"＋ Add more items" button:** full width, 44 px tall, primary-tinted. It closes the sheet.
- **Removed from the sheet:** the item-count chip (the subtitle says it) and the old back arrow.
- **`_tablePicker(plain:)`:** draws the title form. It is only as wide as its text, so the ▾ sits
  right after "Take away". The side panel keeps the chip form.
- **Both table dropdowns:** they are `isExpanded` with ellipsized items, so a crowded header never
  overflows.
- **String:** `billingAddItems` is "Add more items" / "आणखी आयटम जोडा" (both .arb files and the
  generated l10n files).
