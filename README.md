# Vestry

Vestry is a Flutter mobile app for parish finance and administration. It uses Flutter Material 3, Riverpod for app state, GoRouter for navigation, Dio for API requests, secure storage for the server session cookie, and the platform share sheet for generated reports.

## Requirements

- Flutter SDK compatible with Dart `^3.13.7` (see `pubspec.yaml`).
- Android SDK 24+ for the current image picker dependency.
- The Vestry API at `https://vestry-api.onrender.com/api/v1` or a development/staging API.

## Run locally

```sh
flutter pub get
flutter run --dart-define=VESTRY_ENV=development
```

Select another API without changing source code:

```sh
flutter run --dart-define=VESTRY_API_BASE_URL=https://your-staging-host/api/v1
```

Production builds can set `VESTRY_ENV=production` and override the default with `VESTRY_PROD_API_BASE_URL`. The base URL must use HTTPS outside local development.

## Connected flows

- App launch checks `/health` and setup status, then resumes a secure `vestry.sid` session with `/auth/me`.
- Email/password sign-in, sign-out, and 401 session clearing use the server's cookie session. Google/Facebook sign-in is intentionally omitted pending a mobile-safe backend handoff.
- The overview and income/expenditure report query the API using inclusive `Africa/Lagos` date ranges.
- Income entries and expense batches load with pagination. Original income entries support permanent reversal/adjustment records; batch cards show approvals and gate approve, reject, pay, and delete actions by role and state.
- Treasurer income and 1–100 expense batch submissions send monetary amounts as decimal strings.
- Chairman parish profile edits, invitations, password changes, and raw parish-logo upload/removal use the documented payloads. Role transfers show current holders but remain blocked until the backend adds eligible account discovery.
- Invitation links support both new parish accounts and existing same-parish accounts.
- Chairman parish-logo upload/removal uses raw PNG/JPEG/WebP bytes with the 5 MB limit.
- Income/expenditure and journal PDFs, plus D1/D2 PDF/DOCX returns, are requested as binary data and opened through the native share sheet.
- The one-time setup page is only available when the server says setup is required. It shows permanent-action confirmation and rechecks setup status immediately before submitting. **Do not use production setup until the real Chairman details are ready.**
- Development links use `vestry://app/accept-invitation?token=...` and `vestry://app/auth/callback`. Final verified app links require a chosen domain and backend `APP_ORIGIN` update.

## Contract limitations

The referenced `docs/FLUTTER_HANDOFF.md` is not in the workspace. Role-transfer target discovery, production app-link domain, and mobile OAuth handoff remain blocked. The pasted handoff does not contain setup success, journal row, or file-header examples; see [docs/backend-contract-gaps.md](docs/backend-contract-gaps.md).

No setup call or financial mutation has been sent to the production backend during this implementation work. Verify all mutation flows and role permissions against staging before release.
