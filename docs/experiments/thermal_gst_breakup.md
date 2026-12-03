# Experiment: GST-style thermal receipt (2026-12-03) — ADOPTED

Thermal receipt (raster path, 58mm + 80mm) laid out like a supermarket GST bill:

- Items grouped by tax slab under headings: `1) GST @ 0%`, `2) CGST @ 2.5%, SGST @ 2.5%`, ...
  Items keep their billed order inside a slab. A light rule under each heading separates it from its
  items.
- A **GST Breakup** table after the totals: `# | GST% | Taxable | CGST | SGST`, one row per rate, plus a
  Total row. `#` is the matching slab heading's number (a 0% slab has a heading but no breakup row).
  Its columns auto-fit: new `ReceiptRow.cols(spread: true)` in `raster_lab.dart` sizes EVERY column to
  its content and shares the leftover width in proportion, instead of giving it all to the first column
  as the item table does (which made `#` huge). Uses `gstSplitByRate`, so its paise match the CGST/SGST totals, the PDF and the card receipt.
- The GST% item column is removed (80mm; 58mm never had it), because the slab headings already state
  each item's rate. Its width goes to the Item name column.

Only shows when GST is on, the shop has a GSTIN, tax > 0, and Billing Setup's **Tax summary** is on.
With Tax summary off, the receipt prints as it did before.

Files: `frontend/lib/services/raster_lab.dart` (`spread`, `fitKey`), `frontend/lib/services/printer_service_native.dart` (`_buildReceiptRows`, `_pct`,
`receiptRowsForTest`), `frontend/lib/services/receipt_labels.dart` (`gstBreakup`, `colTaxable`, English
defaults only, not in the ARB files yet), and `frontend/test/receipt_gst_breakup_test.dart`.

Undo: `git apply -R docs/experiments/thermal_gst_breakup.patch`

After adoption: `receiptGstBreakup` / `receiptColTaxable` added to the ARB files (mr: "GST तपशील" /
"करपात्र") and wired in `ReceiptLabels.from`. That's not in the patch above (it's no longer an experiment).
