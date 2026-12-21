# Policy Portfolio Analytics

A Flutter application for recording and reviewing life-insurance policy portfolios. It provides a dashboard, policy follow-up tracking, spreadsheet import/export, and Google Sheets storage. The repository currently includes an Android app and a Flutter web shell.

## What this version does

- Shows portfolio KPIs for records, unique policies, premium totals, follow-ups, upcoming and past-due premiums, and missing follow-up dates.
- Visualizes unique policies by plan and payment mode, and policy records by status.
- Adds, edits, deletes, and searches policy records; filters by holder, plan, payment mode, status, tag, and follow-up status.
- Marks a policy paid, records the current date as last paid, and advances its next due date (FUP) according to its payment mode when the date can be parsed.
- Imports CSV, XLS, and XLSX files with column mapping and supports exports/sharing as CSV, XLS/XLSX, PDF, and PNG.
- Signs in with Google and reads/writes a Google Sheet, or launches a sample-data demo without Google setup.
- Uses a responsive layout: a navigation rail on wider screens and bottom navigation on narrow screens.

There is no separate application username/password or in-app account registration. A user signs in with a Google account; the app then finds or creates that account's portfolio sheet. Demo mode is available without signing in.

## Requirements and technology

| Area | Used by this repository |
| --- | --- |
| Language and app framework | Dart and Flutter (stable; the release workflow currently pins Flutter 3.47.7) |
| State and navigation | Riverpod (`flutter_riverpod`) and `go_router` |
| Charts and tables | `fl_chart`, Flutter Material widgets, and `data_table_2` |
| Spreadsheet and Google integration | `google_sign_in`, `googleapis`, and `extension_google_sign_in_as_googleapis_auth` |
| Import, export, and formatting | `csv`, `excel`, `pdf`, `share_plus`, `file_picker`, `path_provider`, and `intl` |
| Android build | Android Gradle Plugin, Kotlin, Gradle wrapper, and JDK 21 (the CI release workflow uses Java 21) |
| Web | Flutter web scaffolding in `web/` |

Install Git, Flutter, and the platform tools for the target you want to run. For Android development, install Android Studio with the Android SDK, platform tools, command-line tools, and an emulator (or connect an Android device); install JDK 21. VS Code with the Flutter and Dart extensions or Android Studio with the Flutter and Dart plugins are optional IDEs.

The Android release workflow is the only configured native release workflow in this repository. Although the web shell is present, importing a local file currently depends on native file access; use Android for the complete import workflow. Other native platforms are not configured here.

## Install and run

### 1. Install and verify Flutter

Install the Flutter stable SDK. For closest parity with CI, use Flutter 3.47.7. Flutter includes the Dart SDK; do not install a separate Dart SDK for this project.

```sh
flutter --version
flutter doctor -v
```

For Android, install Android Studio and an Android SDK, then accept the SDK licenses:

```sh
flutter doctor --android-licenses
```

Resolve any required Android toolchain issues reported by `flutter doctor -v`. Configure an Android emulator in Android Studio's Device Manager, or connect a device with USB debugging enabled.

### 2. Get the source and packages

```sh
git clone https://github.com/Jithugk-95/policy-portfolio-analytics.git
cd policy-portfolio-analytics
flutter pub get
```

`pubspec.yaml` declares the app's Dart/Flutter dependencies and `pubspec.lock` records the resolved versions. `flutter pub get` installs them; there is no separate Node.js or Python setup for this Flutter version.

### 3. Choose demo mode or configure Google sign-in

To try the dashboard without credentials, run the app and choose **Explore Demo Mode** on the login screen. Demo changes are in memory and do not write to Google Sheets; exiting demo resets the sample session.

To use a real Google account and sheet:

1. In Google Cloud Console, select or create a project and enable the **Google Sheets API** and **Google Drive API**.
2. Configure the OAuth consent screen, including the app name and support email. If the consent screen is in testing mode, add each developer/test Google account as a test user.
3. Create a Google OAuth **Web application** client ID. The app supplies this ID as both `clientId` and `serverClientId` in `lib/services/google_sheets_service.dart`; replace `webClientId` with the client ID for your own Cloud project when using your own OAuth configuration. For browser runs, add the development origin (for example `http://localhost:port`) to the OAuth client's authorized JavaScript origins.
4. For Android, create an OAuth **Android** client in the same Cloud project using the package name `com.policyportfolio.policy_portfolio_dashboard` and the SHA-1 fingerprint for the signing key you use. For the local debug key, run `cd android && ./gradlew signingReport` and register its debug SHA-1. Register the release signing key's SHA-1 separately before distributing a release.
5. Run the application and choose **Sign in with Google**. Approve the requested Google Sheets and Drive access when prompted.

OAuth client IDs are application configuration, not client secrets. Never put a client secret, service-account key, or private signing key in the app or commit one to this repository. Google OAuth configuration belongs to the project owner; contributors can use demo mode if they do not have access.

### 4. Start the app

Check available targets and start the app on a running emulator/device:

```sh
flutter devices
flutter run
```

To run on a specific target, use `flutter run -d <device-id>`. To try the web shell where Chrome is installed, use `flutter run -d chrome`; note the platform limitation for local-file imports above.

### 5. Run checks and build an Android APK

```sh
flutter analyze
flutter test
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. The current Android release configuration uses the debug signing key; configure a production signing key before distributing a store release. The GitHub Actions workflow `.github/workflows/release.yml` builds an APK on manual dispatch or when a `v*` tag is pushed.

## Google account and spreadsheet flow

There is no app-side registration form. A first-time user authorizes an existing Google account through Google Sign-In. The app searches that account's Drive for a spreadsheet named **Policy Portfolio Master**. If it does not find one, it creates the spreadsheet with a **Policies** worksheet and the standard header row. The app loads data from `Policies!A2:N`, and subsequent adds, edits, imports, and deletes update that sheet.

To use another existing sheet, sign in with an account that can access it, open **Settings → Link Spreadsheet → Link Existing Sheet → Google Drive**, and select it. A linked sheet is expected to contain a **Policies** worksheet with these 14 columns in this order:

1. Policy Number
2. Policyholder Name
3. Date of Birth
4. DOC
5. Plan Code
6. Policy Term
7. PPT
8. Mode
9. Sum Assured
10. Premium
11. FUP
12. Policy Status
13. Custom Tag
14. Last Paid

The **Device** and **Upload New** paths import a CSV/XLS/XLSX file and append mapped rows to the currently connected Google Sheet; they do not create a new Google Sheet file. Imported rows are parsed using the chosen column mapping. Review that mapping before confirming an import.

## Application flow and architecture

```text
main.dart
  └─ ProviderScope + MaterialApp.router
       └─ portfolioProvider (session, records, filters, actions)
            ├─ LoginScreen ── Google sign-in or sample-data demo
            └─ DashboardScreen
                 ├─ Overview ── KPIs, charts, follow-up list
                 ├─ Policies ── search, filters, CRUD, import/export/share
                 └─ Settings ── sheet linking and sign-out

PortfolioNotifier ── GoogleSheetsService ── Google Drive / Sheets APIs
                 └─ ExportService ── local files / OS share sheet
```

- `lib/main.dart` creates the Riverpod scope, router, and Material themes. The root route displays login until a Google or demo session is active.
- `lib/models/policy_record.dart` defines the policy fields, sheet/export row formats, parsing, payment updates, and portfolio summary calculations. Summary policy counts and premium totals are deduplicated by policy number; follow-up placeholders (a name without a policy number) are counted separately.
- `lib/providers/portfolio_provider.dart` owns sign-in/demo state, the record list, search and filter state, and user actions. It delegates Google operations to the Sheets service and refreshes records after persisted changes. On native platforms it also caches the signed-in email, sheet ID, and records in the app documents directory to restore the dashboard on the next launch.
- `lib/services/google_sheets_service.dart` performs Google authorization and Drive/Sheets requests, locates/creates the portfolio sheet, and reads or writes policy rows.
- `lib/screens/` contains the login and dashboard UI. The dashboard is split into overview, policies, and settings views.
- `lib/widgets/` contains reusable KPI/chart widgets, the policy form, and the import column-mapping dialog.
- `lib/services/export_service.dart` generates CSV, Excel, PDF, and PNG exports and handles saving/sharing.
- `android/` contains the Android Gradle project and app manifest. `web/` contains the Flutter web entry point and manifest. `.github/workflows/release.yml` defines Android APK CI/release publishing.
- `test/widget_test.dart` contains the current Flutter widget test.

## Contributor workflow

When implementing a feature, keep related changes together across the model, provider/service, and UI layers as needed:

1. Update `PolicyRecord` and its sheet/import/export conversions if a policy field or format changes.
2. Put portfolio state and actions in `PortfolioNotifier`; keep Google API calls in `GoogleSheetsService` and file generation in `ExportService`.
3. Build or update UI in `screens/` and reusable UI in `widgets/`.
4. Add or update focused tests in `test/`, then run `flutter analyze` and `flutter test`.
5. Update this README when setup steps, supported behavior, or the data flow changes.

Avoid committing OAuth secrets, signing credentials, or real policyholder data. Use demo data or synthetic test data in development and tests.
