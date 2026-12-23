# Tweak: tables snap to an invisible grid

Status: **trial**, unstaged (2026-12-23). Only `tables_screen.dart`; independent of the other two
tweaks made the same day.

```sh
git apply -R --check docs/experiments/table_grid_snap.patch   # preview
git apply -R docs/experiments/table_grid_snap.patch
```

Undoing the code does NOT move tables back. The owner's device has already saved the tidied
positions on the server.

## Why

- Free dragging left the floor plan untidy.
- Every new table was created at (100, 100), on top of the last one.

## Change (`tables_screen.dart`)

- **Grid:** cells are 96 px apart (an 80 px table plus a 16 px gap), starting 16 px from the edge.
  The grid is never drawn.
- **Any cell:** a table can sit in any cell, just never between cells or on top of another table.
- **Showing the floor:** each table is shown in the free cell nearest where it was saved. Tables are
  placed top-to-bottom, then left-to-right, so every device shows the same floor (`snapLayout`).
- **Tidying old floors:** the owner's device saves those cells to the server, once per table. Other
  roles only display them.
- **Dragging:** a table still follows the finger freely. A faint outline shows the cell it will land
  in. When dropped, it slides (160 ms) into the free cell nearest where it was let go, and that cell
  is saved.
- **New tables:** they go into the first free cell, reading row by row, with as many cells to a row
  as fit the screen.
- **`tables_provider.dart` fix:** `_patchTable` now keeps `qrToken`. Before, a moved table had no
  QR token until the next fetch, so Print QR said it had none. The tidy-up moves many tables at
  once, so this would have hit every one of them.
