# Policy Portfolio Dashboard

A cross-platform Flutter application (Android & Web) for tracking insurance policies, premiums, follow-ups, and monthly payment eligibility, backed by Google Sheets.

## Features
- **Overview Dashboard**: Compact KPI summary cards, Policy Code / Mode / Status charts, and Upcoming Follow-ups.
- **Policies Tab**: Responsive Table and Card views (Card view default on mobile), column-header multi-select filters, `Follow Up` toggle, tap for Policy Details, long-press card actions (`Mark as Paid`, `Edit`, `Delete`), and unified Share / Export (`CSV`, `XLS`, `XLSX`, `PDF`, `PNG`).
- **Monthly Tab**: Lists policies eligible for payment in the selected month (`Jan`–`Dec`) based on `Payment Months` (derived from `DOC` + `Mode`), regardless of payment status.
- **Google Sheets Sync**: Automatically creates `Policy Portfolio Master` (`Policies` worksheet) for new users and migrates legacy 15-column sheets (`Plan Code` + `Policy Term`) to the merged 14-column schema (`A2:N`) without data loss.
- **Theme Support**: System default, Light, and Dark modes.

## Google Sheets Schema (`Policies!A1:N1` / `Policies!A2:N`)
14 columns in order:
1. `Policy Number` (A)
2. `Policyholder Name` (B)
3. `Date of Birth` (C)
4. `DOC` (D)
5. `Policy Code & Term` (E) — Merged format `<code>-<term>` (e.g. `868-20`)
6. `PPT` (F)
7. `Mode` (G)
8. `Sum Assured` (H)
9. `Premium` (I)
10. `FUP` (J)
11. `Policy Status` (K)
12. `Custom Tag` (L)
13. `Last Paid` (M)
14. `Payment Months` (N) — Comma-separated canonical month keys (`Jan`..`Dec`) derived from `DOC` + `Mode` (`Yearly`: DOC month, `Half-Yearly`: +6m, `Quarterly`: +3m, `Monthly`: all 12 months, `Single`: DOC month).

## Build & Run
```sh
flutter pub get
flutter analyze
flutter test
flutter build web
flutter build apk --release
```
