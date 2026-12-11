# Fast startup on a slow network

**Problem:** on a slow line the app sat on the splash for 15–40 s. Startup
waited, one after another, on `/health` (5 s cap), `GET /license` (15 s, more
with a token refresh) and — on Windows — the update manifest (10 s, started only
after the 2 s splash).

**Change:**
- `startup_router.dart`: with a session and a cached license that evaluates to
  `allowed`, open `MainShell` straight away. `/health` runs in the background and
  only marks the app offline. Grace / blocked / no cache take the old online path.
- `license_service.dart`: `checkCached()` — the existing offline evaluation.
- `main_shell.dart`: runs `_recheckDeviceAccess()` once after the first frame
  (the online check startup used to wait on). It now also handles
  `sessionInvalid` → login and `blockedSubscription`/`blockedPending` → blocked
  screen (Refresh → back to the shell), and reloads Billing Setup.
  `blockedOffline` is ignored there — an unreachable server never stops a till.
- `vittam_splash_screen.dart`: update check starts with the splash and is
  capped at 3 s after it; a timeout opens the app (prompt shows next launch).

Not changed: `main.dart` still awaits Remote Config (Android/iOS only, up to
10 s) — left alone under the Windows-only rule.

## Undo
`git apply -R docs/experiments/fast_startup.patch`
