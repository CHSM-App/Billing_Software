# b2b_b2c_flag (temporary UI)

One user wants to mark each bill as B2B or B2C while billing, so GST reports
can split b2b / b2cs later. The frontend is meant to be reverted afterwards.
The backend part is additive and can stay.

## Status
**Frontend reverted on 2026-12-14** (backend kept, migration 086 stays).
To turn it back on: from the repo root, run
`git apply docs/experiments/b2b_b2c_flag.patch`
then `flutter analyze` and rebuild. GSTIN stays optional for B2B (changed 2026-12-14).
To re-enable both, apply bill-date-picker.patch first, then b2b_b2c_flag.patch.

## What changed

**Frontend** (`b2b_b2c_flag.patch`, temporary)
- `frontend/lib/models/models.dart`: `Bill.supplyType`, read from `supply_type`.
- `frontend/lib/api.dart`: `updateBillItems(..., supplyType:)` sends `supply_type`.
- `frontend/lib/screens/home_screen.dart`:
  - A B2C | B2B toggle in the "Customer details" header. It defaults to B2C.
    Picking B2B opens the customer fields and "More details", so the GSTIN
    field shows.
  - GSTIN is optional for B2B too; only a malformed GSTIN is flagged.
  - Both `createBill` maps and both `updateBillItems` calls send the flag.
  - A reopened draft restores its flag. `_clearCustomerExtras` resets it to B2C
    after each bill.
  - The strings are hardcoded in English, and the l10n files are untouched.

**Backend** (`b2b_b2c_flag-backend.patch`, additive, safe to keep)
- Migration 086 adds `bills.supply_type NVARCHAR(3) NULL`. NULL means not
  flagged, which covers all old bills and every bill from an older app.
- `POST /api/bills` and `PUT /api/bills/:id/update-items` accept an optional
  `supply_type`. 'b2b'/'b2c' are matched in any case and stored upper-cased.
  Any other value is stored as NULL and never returns a 400, so offline sync
  can't fail on it.
  update-items changes it only when the key is sent.
- `supply_type` is returned by GET /api/bills/:id and /api/bills/drafts.
- Finalize, receipts, printing and reports are unchanged.
- Tests are in `backend/tests/routes/bills.test.js` (`supply_type`) and
  `backcompat.test.js`.

## Known limits
- Offline bills and drafts don't carry the flag. Adding it would need a sqflite
  version bump, which a revert can't undo. They sync with `supply_type` NULL,
  but the GSTIN is still saved, so treat "GSTIN present" as B2B for those.
- The GSTR-1 report (`/api/reports/gstr1`) still treats every sale as B2C. It
  doesn't read the flag yet.

## Deploy order
Run the migration first (`node src/migrate.js up`), then deploy the backend
code, because the INSERT names the new column.

## Undo
1. **Frontend:** from the repo root, run
   `git apply -R docs/experiments/b2b_b2c_flag.patch`
2. **Check:** `grep -rn "supplyType\|supply_type" frontend/lib` should return
   nothing, and `flutter analyze` should be clean.
3. **Rebuild:** `flutter build windows` and give the user the normal exe.
4. **Backend (optional):** leave it. Without `supply_type` it behaves as
   before. To remove it fully, run
   `git apply -R docs/experiments/b2b_b2c_flag-backend.patch`, then
   `node src/migrate.js down` (086), and redeploy.
5. **Data:** bills already flagged keep their `supply_type`.
