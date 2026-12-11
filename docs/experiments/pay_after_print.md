# Pay after print (optional, per shop)

**Problem:** a restaurant prints the bill, puts it in a folder and hands it to
the table; the customer pays later by any mode. A printed bill had to be
finalized, so the payment mode had to be picked before it was known.

**Flow:** Billing Setup → "Print bill first, take payment later" (off by
default). The billing screen then has a **Bill** button next to Hold:

1. Saves the cart as a draft (same as Hold), then `PUT /api/bills/:id/mark-printed`.
2. Prints the draft. The receipt has **no payment line**, but the bill number,
   total and UPI QR (if on) still print.
3. Table → `billed` colour. Open Orders shows "Bill printed · awaiting payment".
4. Settle later the normal way (open table / order → Settle with Cash/UPI/Card/split).
   Finalize frees the table, as before.

Rules:
- Editing a printed draft un-prints it (table back to `occupied`) **only if the
  payable changed**. The app re-sends the cart on every Hold and before every
  settle, so an unchanged re-save keeps it printed. add-items always un-prints.
- QR self-ordering on a printed draft → 409 `table_billed`.
- Needs internet (the printed bill needs its real number) and a ready printer
  (thermal or A4/A5 PDF). Otherwise it shows a snack and does nothing.
- Captains (servers) get the button too. It takes no money.
- No "DUPLICATE" marking on reprints (user's choice).
- No audit row for mark-printed (audit event types are CHECK-constrained; not
  a financial event).

## Files
- Backend: `billSettings.js` (`pay_after_print` flag), migration
  `085_bill_printed_at.sql` (+ rollback), `schema.sql`, `routes/bills.js`
  (`mark-printed`, `clearPrinted`, `printed_at` in reads), `routes/public_order.js`.
- Frontend: `bill_settings.dart`, `billing_setup_screen.dart`, `models.dart`
  (`Bill.printedAt`), `api.dart` (`markBillPrinted`), `home_screen.dart`
  (`_printPayLater`, `_sendDraft` / `_clearParkedCart` pulled out of
  `_saveDraft`), `open_drafts_screen.dart`, `printer_service_native.dart` +
  `invoice_pdf.dart` (no payment line for a draft), l10n en/mr.
- Tests: `backend/tests/routes/pay_after_print.test.js`, `billSettings.test.js`,
  `frontend/test/pay_after_print_test.dart`.

## Fix: bill didn't print
`ReceiptOutput.emit` drops every `draft` (a held order must never print as
a receipt), so the Bill button printed nothing yet still showed "printed".
Now a draft is let through only when it has `printedAt` (set by
mark-printed). Separate patch: `pay_after_print_fix_draft_print.patch`.

## Fix: duplicate draft / stuck billed table
- Bill created the draft, then called mark-printed; if that failed the cart
  stayed, and a second tap created a second draft. Now once the draft is
  saved the screen always exits; a failed mark-printed leaves it a plain held
  order with a "not printed — open it again and tap Bill" snack
  (`billingPayLaterNotPrinted`).
- mark-printed set the table 'billed' in a second statement; a finalize in
  between left the table billed with no bill (QR orders refused). The table
  update now requires the bill to still be a draft.
Separate patch: `pay_after_print_fix_retry_race.patch`.

## Undo
Reverse the fixes first, newest first:
`git apply -R docs/experiments/pay_after_print_fix_retry_race.patch`, then
`git apply -R docs/experiments/pay_after_print_fix_draft_print.patch`, then
`git apply -R docs/experiments/pay_after_print.patch`, then roll back the DB
with `085_bill_printed_at_rollback.sql` if 085 was already run. The patch was
made against the working tree with the bill-date-picker removal staged
separately, and it does not touch that staged work.
