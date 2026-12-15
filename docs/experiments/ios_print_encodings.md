# iOS print: image encodings on the bench

**Problem:** after compact raster, a 20-item bill is still 34 KB over iPhone BLE.
72% of it is item rows: GS v 0 sends every byte up to a row's last dot, so the
right-aligned price drags the white middle of each row along.

**Change (bench only, real bills untouched — they still use `compact`):**
- `raster_lab.dart`: `RasterEncoding` enum on `rowsToReceiptRaster`
  - `columns` — 24-dot ESC * strips, only inked column runs, ESC $ skips white.
    Sends GS P 203 203 so units are dots; "Strip feed" field is the knob if a
    printer feeds strips short (lines overlap) or long (gaps).
  - `halfHeight` — row pairs OR-ed, GS v 0 m=2 (double height).
- Bench screen: encoding dropdown + "Text item rows" switch (items in printer
  font between two images). The log line now shows payload KB.

**Sizes (20-item test bill with logo, 80 mm):**

| Encoding | Image items | + text items |
|---|---|---|
| Full (old) | 74.7 KB | 27.0 KB |
| Compact (bills now) | 34.0 KB | 10.0 KB |
| Skip white (ESC *) | 30.6 KB | 8.6 KB |
| Half height | 18.1 KB | 5.8 KB |

**Undo:** `git apply -R docs/experiments/ios_print_encodings.patch`

**Transport fix (bench only):** C/D/E timed out on connect because A/B leave
the printer held by print_bluetooth_thermal, and a second central's connect
to it hangs. C/D/E now disconnect that plugin first (and B frees universal_ble
after C/D/E). A connect/discover failure is now labelled in the log line.
