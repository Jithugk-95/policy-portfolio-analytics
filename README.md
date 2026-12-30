# Policy Portfolio Analytics

A cross-platform Flutter application (Android & Web) for tracking insurance policies, premiums, follow-ups, and monthly payment eligibility, backed by Google Sheets.

## Features
- **Overview Dashboard**: Compact KPI summary cards, Plan Code / Mode / Status charts, and Upcoming Follow-ups.
- **Monthly Tab**: Lists policies eligible for payment in the selected month (`Jan`–`Dec`) based on `Payment Months` (derived from `DOC` + `Mode`), regardless of payment status.
- **Policies Tab**: Responsive Table and Card views (Card view default on mobile), column-header multi-select filters, `Follow Up` toggle, tap for Policy Details, long-press card actions (`Mark as Paid`, `Edit`, `Delete`), and unified Share / Export (`CSV`, `XLS`, `XLSX`, `PDF`, `PNG`).
- **Google Sheets Sync**: Automatically creates `Policy Portfolio Master` (`Policies` worksheet) for new users and migrates existing 14-column sheets (`A2:N`) to 15 columns (`A2:O`) without data loss.
- **Theme Support**: System default, Light, and Dark modes.

## Google Sheets Schema (`Policies!A1:O1` / `Policies!A2:O`)
15 columns in order:
1. `Policy Number` (A)
2. `Policyholder Name` (B)
3. `Date of Birth` (C)
4. `DOC` (D)
5. `Plan Code` (E)
6. `Policy Term` (F)
7. `PPT` (G)
8. `Mode` (H)
9. `Sum Assured` (I)
10. `Premium` (J)
11. `FUP` (K)
12. `Policy Status` (L)
13. `Custom Tag` (M)
14. `Last Paid` (N)
15. `Payment Months` (O) — Comma-separated canonical month keys (`Jan`..`Dec`) derived from `DOC` + `Mode` (`Yearly`: DOC month, `Half-Yearly`: +6m, `Quarterly`: +3m, `Monthly`: all 12 months, `Single`: DOC month).

## Build & Run
```sh
flutter pub get
flutter analyze
flutter test
flutter build web
flutter build apk --release
```
