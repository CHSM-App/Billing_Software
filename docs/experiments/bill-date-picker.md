# bill-date-picker (temporary)

One user needs to back-date bills (any past date and time) for a while. It's
shipped as a separate Windows exe. The frontend is meant to be reverted
afterwards; the backend part can stay.

## Status
**Frontend reverted on 2026-12-14** (backend kept).
To turn it back on: from the repo root, run
`git apply docs/experiments/bill-date-picker.patch`
then `flutter analyze` and rebuild.
To re-enable both, apply bill-date-picker.patch first, then b2b_b2c_flag.patch.

Re-applied on 2026-12-12 (`git apply docs/experiments/bill-date-picker.patch`)
for an APK build, alongside the b2b_b2c_flag toggle. Revert both afterwards.

## What changed

**Frontend** (`bill-date-picker.patch`, temporary)
- `frontend/lib/api.dart`: `finalizeBill(..., finalizedAt:)` sends `finalized_at`.
- `frontend/lib/screens/home_screen.dart`:
  - A "Bill date: Now" button at the top of the payment rows. Tap it to pick a
    date and then a time (no minimum date, can't be in the future). Long-press
    it to go back to Now. The label turns red while a back-date is set.
  - Both `finalizeBill` calls in `_generateBillOnline` pass the picked date.
  - Online only: `_billOfflineAndSync` refuses a back-dated bill with
    "Connect to internet to back-date a bill".
  - `_onBillSaved` resets the date to Now after every bill.

**Backend** (`bill-date-picker-backend.patch`, additive, safe to keep)
- `PUT /api/bills/:id/finalize` accepts an optional `finalized_at`, with no age
  limit. A future or invalid value falls back to server time, and leaving it
  out works exactly as before.
- Sale stock-movement rows (`REDATE_SALE_SQL`) are dated on the chosen day too.
- `clientSaleTime()` gets an optional max-age parameter. The offline sync keeps
  its 90-day check.
- Tests are in `backend/tests/routes/bills.test.js`.

## Known limits
- Bill numbers stay sequential. A back-dated bill gets the next number.
- Back-dated bills change reports for past days and months.

## Undo
1. **Frontend:** from the repo root, run
   `git apply -R docs/experiments/bill-date-picker.patch`
2. **Check:** `grep -rn "billDateOverride\|finalizedAt" frontend/lib` should
   return nothing, and `flutter analyze` should be clean.
3. **Rebuild:** `flutter build windows` and give the user the normal exe.
4. **Backend (optional):** leave it. Without `finalized_at` it behaves as
   before. To remove it fully:
   `git apply -R docs/experiments/bill-date-picker-backend.patch`, then
   redeploy the backend.
5. **Data:** bills already saved with a back-date keep their dates.
