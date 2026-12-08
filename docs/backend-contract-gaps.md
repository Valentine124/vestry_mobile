# Backend integration status

The Flutter app uses `https://vestry-api.onrender.com/api/v1` by default. The latest handoff supplied in chat and the earlier pasted backend handoff were used for the endpoint contracts. The referenced `docs/FLUTTER_HANDOFF.md` file is not present in this workspace.

## Implemented

- Startup checks `GET /health` and then `GET /setup/status`. Setup is available only while `setupRequired` is true. The app asks for explicit confirmation and checks status again immediately before `POST /setup`; it handles `409 SETUP_ALREADY_CLAIMED`. No setup request has been sent to production.
- `vestry.sid` is the only persisted session value. It is stored in secure storage, attached as a cookie, replaced from `Set-Cookie`, and cleared after `401`. The app then requires sign-in. No bearer token is used.
- Login, logout, invitation acceptance for new or existing same-parish accounts, password change, parish profile edits, and raw image logo upload/delete use the supplied request shapes.
- Income list/create/corrections use integer-kobo parsing and decimal-string API amounts. Categories load standard `{key,label}` objects and custom string labels; a new custom label can be entered. D1/D2 calculations are left to the backend.
- Expense creation submits a 1–100 item batch. Batch approvals, payment confirmation with count and exact total, untouched-batch deletion, and pending-row deletion are role- and status-gated in the UI; the server remains authoritative.
- Income/expenditure preview, journal JSON preview, and PDF/DOCX downloads are connected. Downloads require `Content-Type` and `Content-Disposition` filename headers and share the original filename with the expected PDF/DOCX MIME type.
- `vestry://app/accept-invitation?token=...` and `vestry://app/auth/callback` match the backend's appended path shape. Google/Facebook buttons remain absent because the browser OAuth session cannot be handed to the app safely.

## Contract or release items still needed

- The file `docs/FLUTTER_HANDOFF.md` is missing. The supplied attachment documents setup fields (`parishName`, `name`, `email`, `password`) but does not show the setup success response, journal row structure, or binary response header examples. Setup success is handled by checking for the refreshed session with `/auth/me`; the journal preview renders the returned JSON without assuming row keys; downloads require the documented headers. Provide the referenced file to confirm those examples.
- Role transfer remains blocked. `GET /parish/roles` displays current holders, but no endpoint discovers all eligible parish accounts. Add a backend member directory/lookup endpoint before enabling a target picker. The app does not ask for an opaque user ID or guess a route.
- Production `APP_ORIGIN` is reported as `https://example.com`, which is not a release domain. Choose a controlled domain, configure Android App Links/iOS Universal Links and association files, set Render `APP_ORIGIN` to the origin only, then verify invitation links on device. The temporary development route is `vestry://app/accept-invitation`.
- Mobile Google/Facebook sign-in needs an agreed one-time-code or equivalent session handoff before provider buttons can ship.
- Staging credentials and parish data were not supplied. Verify Chairman, Minister, Treasurer, session expiry, invitation acceptance, batch decisions/payment/deletion, report files, links, and API error states against staging before release. Do not use production setup for testing.

## Production safety

The reported read-only production check returned `setupRequired: true`. Setup and financial mutation requests have not been sent to production. Use staging to verify all mutation paths.
