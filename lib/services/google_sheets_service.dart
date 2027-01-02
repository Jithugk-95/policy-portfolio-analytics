import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis/sheets/v4.dart' as sheets;
import 'package:googleapis_auth/googleapis_auth.dart' as gauth;
import 'package:http/http.dart' as http;

import '../models/policy_record.dart';

class GoogleSheetsService {
  static const String defaultSheetName = 'Policy Portfolio Master';
  static const String worksheetTitle = 'Policies';
  static const List<String> scopes = [
    sheets.SheetsApi.spreadsheetsScope,
    drive.DriveApi.driveFileScope,
  ];

  // Web application OAuth 2.0 Client ID from Google Cloud Console.
  static const String webClientId =
      '455353267035-jpr2m9au3jsk7ffg15vhgj3783j91b65.apps.googleusercontent.com';

  bool _initialized = false;
  GoogleSignInAccount? _currentUser;
  String? _spreadsheetId;
  String? _spreadsheetUrl;
  String? _lastMigrationWarning;
  String? _cachedAccessToken;
  DateTime? _cachedTokenExpiry;

  GoogleSignInAccount? get currentUser => _currentUser;
  String? get spreadsheetId => _spreadsheetId;
  String? get spreadsheetUrl => _spreadsheetUrl;
  String? get lastMigrationWarning => _lastMigrationWarning;
  String? get cachedAccessToken => _cachedAccessToken;
  DateTime? get cachedTokenExpiry => _cachedTokenExpiry;
  bool get isSignedIn => _currentUser != null;

  void setCachedToken(String? token, DateTime? expiry) {
    _cachedAccessToken = token;
    _cachedTokenExpiry = expiry;
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      clientId: webClientId,
      serverClientId: webClientId,
    );
    _initialized = true;
  }

  Future<GoogleSignInAccount?> signIn() async {
    await _ensureInitialized();
    final account = await GoogleSignIn.instance.authenticate();
    _currentUser = account;
    return account;
  }

  Future<GoogleSignInAccount?> trySilentSignIn() async {
    if (_currentUser != null) return _currentUser;
    await _ensureInitialized();
    final future = GoogleSignIn.instance.attemptLightweightAuthentication();
    if (future == null) return null;
    final account = await future;
    _currentUser = account;
    return account;
  }

  Future<void> signOut() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.signOut();
    _currentUser = null;
    _spreadsheetId = null;
    _spreadsheetUrl = null;
    _cachedAccessToken = null;
    _cachedTokenExpiry = null;
  }

  Future<({sheets.SheetsApi sheetsApi, drive.DriveApi driveApi})> _getApis({
    bool forceRefresh = false,
    bool allowInteractive = true,
  }) async {
    if (!forceRefresh &&
        _currentUser == null &&
        _cachedAccessToken != null &&
        _cachedAccessToken!.isNotEmpty &&
        (_cachedTokenExpiry == null ||
            _cachedTokenExpiry!.isAfter(DateTime.now().toUtc()))) {
      final expiry = _cachedTokenExpiry ??
          DateTime.now().toUtc().add(const Duration(minutes: 50));
      final creds = gauth.AccessCredentials(
        gauth.AccessToken('Bearer', _cachedAccessToken!, expiry),
        null,
        scopes,
      );
      final client = gauth.authenticatedClient(http.Client(), creds);
      return (
        sheetsApi: sheets.SheetsApi(client),
        driveApi: drive.DriveApi(client),
      );
    }

    var account = _currentUser;
    if (account == null || forceRefresh) {
      if (forceRefresh) {
        _cachedAccessToken = null;
        _cachedTokenExpiry = null;
      }
      account = await trySilentSignIn();
      if (account == null && allowInteractive) {
        account = await signIn();
      }
      if (account == null) {
        throw StateError('Session inactive. Please sign in again to sync.');
      }
      _currentUser = account;
    }

    final auth =
        (!forceRefresh
            ? await account.authorizationClient.authorizationForScopes(scopes)
            : null) ??
        await account.authorizationClient.authorizeScopes(scopes);
    _cachedAccessToken = auth.accessToken;
    _cachedTokenExpiry = DateTime.now().toUtc().add(const Duration(minutes: 55));
    final client = auth.authClient(scopes: scopes);
    return (
      sheetsApi: sheets.SheetsApi(client),
      driveApi: drive.DriveApi(client),
    );
  }

  Future<T> _withAuthRetry<T>(
    Future<T> Function(({sheets.SheetsApi sheetsApi, drive.DriveApi driveApi}))
    action, {
    bool allowInteractive = true,
  }) async {
    try {
      final apis = await _getApis(allowInteractive: allowInteractive);
      return await action(apis);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('401') ||
          msg.contains('unauthorized') ||
          msg.contains('invalid_token') ||
          msg.contains('expired')) {
        _currentUser = null;
        final apis = await _getApis(
          forceRefresh: true,
          allowInteractive: allowInteractive,
        );
        return await action(apis);
      }
      rethrow;
    }
  }

  /// Finds an existing "Policy Portfolio Master" spreadsheet in the user's Drive.
  /// If the user is new (no matching sheet found), creates a new Google Sheet
  /// with the required header columns.
  Future<String> findOrCreatePortfolioSheet() async {
    final apis = await _getApis();

    final fileList = await apis.driveApi.files.list(
      q: "name = '$defaultSheetName' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name, webViewLink)',
    );

    final existing = fileList.files;
    if (existing != null && existing.isNotEmpty && existing.first.id != null) {
      _spreadsheetId = existing.first.id!;
      _spreadsheetUrl =
          existing.first.webViewLink ??
          'https://docs.google.com/spreadsheets/d/${_spreadsheetId!}';
      return _spreadsheetId!;
    }

    // New user: create a fresh Google Sheet with standard headers
    final created = await apis.sheetsApi.spreadsheets.create(
      sheets.Spreadsheet(
        properties: sheets.SpreadsheetProperties(title: defaultSheetName),
        sheets: [
          sheets.Sheet(
            properties: sheets.SheetProperties(title: worksheetTitle),
          ),
        ],
      ),
    );

    final newId = created.spreadsheetId;
    if (newId == null) {
      throw StateError('Failed to create Google Sheet.');
    }

    _spreadsheetId = newId;
    _spreadsheetUrl =
        created.spreadsheetUrl ??
        'https://docs.google.com/spreadsheets/d/$newId';

    // Write header row
    await apis.sheetsApi.spreadsheets.values.update(
      sheets.ValueRange(values: [PolicyRecord.sheetHeaders]),
      newId,
      '$worksheetTitle!A1:N1',
      valueInputOption: 'USER_ENTERED',
    );

    return newId;
  }

  /// Idempotently migrates legacy 15-column sheets (Plan Code + Policy Term)
  /// to the 14-column schema (Policy Code & Term at E, Payment Months at N).
  Future<void> ensureMasterSchema({bool allowInteractive = true}) async {
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    _lastMigrationWarning = null;
    await _withAuthRetry(allowInteractive: allowInteractive, (apis) async {
      final headerResp = await apis.sheetsApi.spreadsheets.values.get(
        id,
        '$worksheetTitle!A1:O1',
      );
      final headers = (headerResp.values?.isNotEmpty == true)
          ? headerResp.values!.first
                .map((e) => e?.toString().trim() ?? '')
                .toList()
          : <String>[];

      String hdr(int i) => i < headers.length ? headers[i] : '';

      final isLegacy15 =
          hdr(4).toLowerCase() == 'plan code' &&
          hdr(5).toLowerCase() == 'policy term';

      if (isLegacy15) {
        final dataResp = await apis.sheetsApi.spreadsheets.values.get(
          id,
          '$worksheetTitle!A2:O',
        );
        final rows = dataResp.values ?? [];
        final migratedRows = <List<Object?>>[];
        final incompleteRows = <int>[];

        for (var i = 0; i < rows.length; i++) {
          final row = rows[i];
          if (row.every((c) => c == null || c.toString().trim().isEmpty)) {
            continue;
          }
          String c(int idx) =>
              idx < row.length && row[idx] != null ? row[idx].toString().trim() : '';

          final code = c(4);
          final term = c(5);
          if ((code.isEmpty || term.isEmpty) && (code.isNotEmpty || term.isNotEmpty)) {
            incompleteRows.add(i + 2);
          }
          final merged = PolicyRecord.mergeCodeAndTerm(code, term);
          final doc = c(3);
          final mode = c(7);
          final storedMonths = c(14);
          final computed = PolicyRecord.computePaymentMonths(doc: doc, mode: mode);
          final months = computed.isNotEmpty ? computed : storedMonths;

          migratedRows.add([
            c(0),
            c(1),
            c(2),
            doc,
            merged,
            c(6),
            mode,
            c(8),
            c(9),
            c(10),
            c(11),
            c(12),
            c(13),
            months,
          ]);
        }

        await apis.sheetsApi.spreadsheets.values.clear(
          sheets.ClearValuesRequest(),
          id,
          '$worksheetTitle!A1:O',
        );

        final allRows = <List<Object?>>[
          PolicyRecord.sheetHeaders,
          ...migratedRows,
        ];
        await apis.sheetsApi.spreadsheets.values.update(
          sheets.ValueRange(values: allRows),
          id,
          '$worksheetTitle!A1:N${allRows.length}',
          valueInputOption: 'USER_ENTERED',
        );

        if (incompleteRows.isNotEmpty) {
          _lastMigrationWarning =
              'Migrated ${migratedRows.length} rows; rows ${incompleteRows.join(', ')} had a missing Plan Code or Policy Term.';
        }
        return;
      }

      // Already on 14-column layout: ensure N1 is Payment Months and backfill N2:N
      final colNHeader = hdr(13);
      if (colNHeader.isEmpty) {
        await apis.sheetsApi.spreadsheets.values.update(
          sheets.ValueRange(
            values: [
              ['Payment Months'],
            ],
          ),
          id,
          '$worksheetTitle!N1',
          valueInputOption: 'USER_ENTERED',
        );
      } else if (colNHeader != 'Payment Months') {
        _lastMigrationWarning =
            'Column N header is "$colNHeader" instead of "Payment Months"; skipping overwrite.';
        return;
      }

      final dataResp = await apis.sheetsApi.spreadsheets.values.get(
        id,
        '$worksheetTitle!A2:N',
      );
      final rows = dataResp.values ?? [];
      final updates = <sheets.ValueRange>[];
      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        if (row.every((c) => c == null || c.toString().trim().isEmpty)) {
          continue;
        }
        final storedN = row.length > 13 && row[13] != null
            ? row[13].toString().trim()
            : '';
        if (storedN.isNotEmpty) continue;
        final doc = row.length > 3 && row[3] != null
            ? row[3].toString().trim()
            : '';
        final mode = row.length > 6 && row[6] != null
            ? row[6].toString().trim()
            : '';
        final computed = PolicyRecord.computePaymentMonths(
          doc: doc,
          mode: mode,
        );
        if (computed.isNotEmpty) {
          final sheetRow = i + 2;
          updates.add(
            sheets.ValueRange(
              range: '$worksheetTitle!N$sheetRow',
              values: [
                [computed],
              ],
            ),
          );
        }
      }

      if (updates.isNotEmpty) {
        await apis.sheetsApi.spreadsheets.values.batchUpdate(
          sheets.BatchUpdateValuesRequest(
            valueInputOption: 'USER_ENTERED',
            data: updates,
          ),
          id,
        );
      }
    });
  }

  Future<List<PolicyRecord>> fetchPolicies({bool allowInteractive = true}) async {
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await ensureMasterSchema(allowInteractive: allowInteractive);
    return _withAuthRetry(allowInteractive: allowInteractive, (apis) async {
      final response = await apis.sheetsApi.spreadsheets.values.get(
        id,
        '$worksheetTitle!A2:N',
      );

      final rows = response.values ?? [];
      final records = <PolicyRecord>[];
      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        if (row.every((c) => c == null || c.toString().trim().isEmpty)) {
          continue;
        }
        records.add(PolicyRecord.fromSheetRow(row, rowIndex: i + 2));
      }
      return records;
    });
  }

  Future<void> addPolicy(PolicyRecord record) async {
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await _withAuthRetry((apis) async {
      await apis.sheetsApi.spreadsheets.values.append(
        sheets.ValueRange(values: [record.toSheetRow()]),
        id,
        '$worksheetTitle!A:N',
        valueInputOption: 'USER_ENTERED',
      );
    });
  }

  Future<void> appendPolicies(List<PolicyRecord> records) async {
    if (records.isEmpty) return;
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await _withAuthRetry((apis) async {
      await apis.sheetsApi.spreadsheets.values.append(
        sheets.ValueRange(values: records.map((r) => r.toSheetRow()).toList()),
        id,
        '$worksheetTitle!A:N',
        valueInputOption: 'USER_ENTERED',
      );
    });
  }

  Future<void> updatePolicy(PolicyRecord record) async {
    if (record.rowIndex == null) {
      await addPolicy(record);
      return;
    }
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await _withAuthRetry((apis) async {
      await apis.sheetsApi.spreadsheets.values.update(
        sheets.ValueRange(values: [record.toSheetRow()]),
        id,
        '$worksheetTitle!A${record.rowIndex}:N${record.rowIndex}',
        valueInputOption: 'USER_ENTERED',
      );
    });
  }

  Future<void> deletePolicy(int rowIndex) async {
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await _withAuthRetry((apis) async {
      await apis.sheetsApi.spreadsheets.values.clear(
        sheets.ClearValuesRequest(),
        id,
        '$worksheetTitle!A$rowIndex:N$rowIndex',
      );
    });
  }

  void setSpreadsheetId(String? id) {
    _spreadsheetId = id;
    _spreadsheetUrl = id != null
        ? 'https://docs.google.com/spreadsheets/d/$id'
        : null;
  }

  Future<List<({String id, String name})>> listDriveSpreadsheets() async {
    return _withAuthRetry(allowInteractive: false, (apis) async {
      final fileList = await apis.driveApi.files.list(
        q: "mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false",
        spaces: 'drive',
        $fields: 'files(id, name)',
        pageSize: 50,
      );
      return (fileList.files ?? [])
          .where((f) => f.id != null)
          .map((f) => (id: f.id!, name: f.name ?? 'Untitled Sheet'))
          .toList();
    });
  }

  Future<void> clearAllPolicies() async {
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await _withAuthRetry((apis) async {
      await apis.sheetsApi.spreadsheets.values.clear(
        sheets.ClearValuesRequest(),
        id,
        '$worksheetTitle!A2:N',
      );
    });
  }

  Future<void> archiveAndClearPolicies(List<PolicyRecord> records) async {
    final id = _spreadsheetId ?? await findOrCreatePortfolioSheet();
    await _withAuthRetry((apis) async {
      final ts = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final archiveTitle = 'Archive_$ts';

      await apis.sheetsApi.spreadsheets.batchUpdate(
        sheets.BatchUpdateSpreadsheetRequest(
          requests: [
            sheets.Request(
              addSheet: sheets.AddSheetRequest(
                properties: sheets.SheetProperties(title: archiveTitle),
              ),
            ),
          ],
        ),
        id,
      );

      final rows = [
        PolicyRecord.sheetHeaders,
        ...records.map((r) => r.toSheetRow()),
      ];
      await apis.sheetsApi.spreadsheets.values.update(
        sheets.ValueRange(values: rows),
        id,
        '$archiveTitle!A1:N${rows.length}',
        valueInputOption: 'USER_ENTERED',
      );
    });
  }

  /// Sample data for Demo Mode so the dashboard can be explored without OAuth setup.
  static List<PolicyRecord> sampleRecords() {
    const raw = [
      PolicyRecord(
        rowIndex: 2,
        policyNo: '123456789',
        holderName: 'Aarav Sharma',
        dob: '15-04-1988',
        doc: '01-06-2019',
        policyCodeAndTerm: '914-20',
        ppt: '20',
        mode: 'Yearly',
        sumAssured: 1000000,
        premium: 48500,
        fup: '06-2027',
        policyStatus: 'In Force',
        customTag: 'Sharma Family',
      ),
      PolicyRecord(
        rowIndex: 3,
        policyNo: '987654321',
        holderName: 'Priya Nair',
        dob: '22-09-1991',
        doc: '15-03-2021',
        policyCodeAndTerm: '936-21',
        ppt: '15',
        mode: 'Half-Yearly',
        sumAssured: 1500000,
        premium: 36200,
        fup: '03-2027',
        policyStatus: 'In Force',
        customTag: 'Nair Group',
      ),
      PolicyRecord(
        rowIndex: 4,
        policyNo: '456123789',
        holderName: 'Rohan Verma',
        dob: '10-11-1984',
        doc: '20-08-2017',
        policyCodeAndTerm: '815-25',
        ppt: '25',
        mode: 'Quarterly',
        sumAssured: 800000,
        premium: 11200,
        fup: '11-2026',
        policyStatus: 'Lapsed',
        customTag: 'Verma',
      ),
      PolicyRecord(
        rowIndex: 5,
        policyNo: '',
        holderName: 'Sneha Kulkarni',
        dob: '05-01-1995',
        doc: '',
        policyCodeAndTerm: '914-15',
        ppt: '15',
        mode: 'Monthly',
        sumAssured: 500000,
        premium: 2800,
        fup: '',
        policyStatus: 'Follow-up',
        customTag: 'New Lead',
      ),
      PolicyRecord(
        rowIndex: 6,
        policyNo: '741852963',
        holderName: 'Aarav Sharma',
        dob: '15-04-1988',
        doc: '10-01-2022',
        policyCodeAndTerm: '945-18',
        ppt: '18',
        mode: 'Yearly',
        sumAssured: 2000000,
        premium: 92000,
        fup: '01-2027',
        policyStatus: 'In Force',
        customTag: 'Sharma Family',
      ),
    ];

    return raw
        .map(
          (r) => r.copyWith(
            paymentMonths: PolicyRecord.computePaymentMonths(
              doc: r.doc,
              mode: r.mode,
            ),
          ),
        )
        .toList();
  }
}
