# Tweak: added item flies into the cart

Status: **trial**, unstaged (2026-12-23). Sits on top of `cart_add_items_pill.md` (same file).
Undo this before that one.

```sh
git apply -R --check docs/experiments/add_to_cart_fly.patch   # preview
git apply -R docs/experiments/add_to_cart_fly.patch
```

## Why

After tapping an item, staff could not tell it had gone into the cart.

## Change (`home_screen.dart`, `home_menu_view.dart`)

- When an item is added just after a tap on the item list, a small "+" dot is tossed from the tap
  to the cart in an arc and shrinks as it lands. It takes 380 ms. The cart then pops (scale 1.15,
  220 ms).
- **Phones only:** never on Windows (`defaultTargetPlatform`, even in a narrow window) or on
  screens 720 px and wider, where the bill sits beside the items. That was changed on 2026-12-24.
  The earlier side-panel target and count-chip pop are gone.
- Where it lands:
  - Standard layout: the Cart button.
  - Menu View: the "View Bill / Checkout" button.
- One hook covers every way of adding. It listens to the cart, not to each add path (row tap,
  swipe, stepper, size picker).
- Adds with no tap on the list (barcode scan, quick-add box) only get the pop.
- Loading a held order into the cart does nothing.
- With the system's reduced-motion setting on, it only pops.
