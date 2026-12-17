# Menu View billing layout (optional, per device)

**Ask:** a second billing layout, with major categories down the left and the
picked major's items on the right.

**Flow:** Settings → "Billing screen layout" (Standard / Menu View), or the
toggle icon in the billing header. Saved in SharedPreferences (`billing_layout`)
and wiped on logout, like the start page. Switching never touches the cart.

Rules:
- The right pane IS the Standard item table (`_itemTable`, extracted from
  `_buildItemList`): minor-category bars with their items under them, the same
  rows, swipe right/left for +/−, steppers, qty box, ask-price box and stock
  warning.
- One difference: + / − on a sized item opens the size picker
  (`_pickScannedSize`) instead of unfolding its size rows. − skips the picker
  when only one of its sizes is on the bill.
- One major picked: its minor categories show with no major bar above them
  (the left pane names the major). Every category starts open and can be
  folded on its own. "All" and search show the full Standard tree, with major
  bars.
- The left pane shows All, the majors in their saved order, and Uncategorized
  (only if some item has no major).
- Search uses the existing `_searchController` and `_filteredItems`
  (name / item no / category, across all majors). CLEAR empties it. Tapping a
  left-pane row also clears it.
- Each left-pane row keeps its own scroll offset (saved and restored on the
  shared `_itemsScrollCtrl`).
- On phones the park/cart buttons are replaced by a bottom bar (lines ·
  total, and View Bill / Checkout). Parking still works from the cart sheet.

## Files
- `providers/billing_layout_provider.dart` (new), exported from `providers.dart`.
- `screens/home_menu_view.dart` (new, `part of home_screen.dart`).
- `home_screen.dart`: the `part` line, `_menuLayout`, `_buildItemsPanel` swap,
  `_itemTable` extracted from `_buildItemList` (same callbacks; variant-parent
  handling passed in), the FAB row hidden, the header toggle, and the app-bar
  search hidden in Menu View.
- `settings_screen.dart`: the layout picker. l10n: `settingsBillingLayout`,
  `billingLayout*`, `menuView*`.
- `test/providers/billing_layout_provider_test.dart`.

## Undo
`git apply -R docs/experiments/menu_view.patch`
