import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../models/policy_record.dart';
import '../services/google_sheets_service.dart';

class PortfolioState {
  final bool isLoading;
  final bool isDemoMode;
  final bool isSignedIn;
  final String? userEmail;
  final String? userName;
  final String? userPhotoUrl;
  final String? spreadsheetId;
  final String? error;
  final List<PolicyRecord> records;
  final String searchQuery;
  final Set<String> holderFilter;
  final Set<String> planFilter;
  final Set<String> statusFilter;
  final Set<String> modeFilter;
  final Set<String> tagFilter;
  final bool showWithoutPolicyNo;

  const PortfolioState({
    this.isLoading = false,
    this.isDemoMode = false,
    this.isSignedIn = false,
    this.userEmail,
    this.userName,
    this.userPhotoUrl,
    this.spreadsheetId,
    this.error,
    this.records = const [],
    this.searchQuery = '',
    this.holderFilter = const {},
    this.planFilter = const {},
    this.statusFilter = const {},
    this.modeFilter = const {},
    this.tagFilter = const {},
    this.showWithoutPolicyNo = false,
  });

  List<PolicyRecord> _filterExcluding({
    bool excludeHolder = false,
    bool excludePlan = false,
    bool excludeStatus = false,
    bool excludeMode = false,
    bool excludeTag = false,
  }) {
    final q = searchQuery.trim().toLowerCase();
    return records.where((r) {
      final hasPolicyNo = r.policyNo.trim().isNotEmpty;
      if (showWithoutPolicyNo) {
        if (hasPolicyNo) return false;
      } else {
        if (!hasPolicyNo) return false;
      }
      if (!excludeHolder &&
          holderFilter.isNotEmpty &&
          !holderFilter.any(
            (h) => h.toLowerCase() == r.holderName.trim().toLowerCase(),
          )) {
        return false;
      }
      if (!excludePlan &&
          planFilter.isNotEmpty &&
          !planFilter.any(
            (p) => p.toLowerCase() == r.policyCodeAndTerm.trim().toLowerCase(),
          )) {
        return false;
      }
      if (!excludeStatus &&
          statusFilter.isNotEmpty &&
          !statusFilter.any(
            (s) => s.toLowerCase() == r.policyStatus.trim().toLowerCase(),
          )) {
        return false;
      }
      if (!excludeMode &&
          modeFilter.isNotEmpty &&
          !modeFilter.any(
            (m) => m.toLowerCase() == r.mode.trim().toLowerCase(),
          )) {
        return false;
      }
      if (!excludeTag &&
          tagFilter.isNotEmpty &&
          !tagFilter.any(
            (t) => t.toLowerCase() == r.customTag.trim().toLowerCase(),
          )) {
        return false;
      }
      if (q.isNotEmpty) {
        final match =
            r.holderName.toLowerCase().contains(q) ||
            r.policyNo.toLowerCase().contains(q) ||
            r.customTag.toLowerCase().contains(q) ||
            r.policyCodeAndTerm.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  List<PolicyRecord> get filteredRecords => _filterExcluding();

  List<String> get availableHolders =>
      _filterExcluding(excludeHolder: true)
          .map((r) => r.holderName.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  List<String> get availablePlans =>
      _filterExcluding(excludePlan: true)
          .map((r) => r.policyCodeAndTerm.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  List<String> get availableStatuses =>
      _filterExcluding(excludeStatus: true)
          .map((r) => r.policyStatus.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  List<String> get availableModes =>
      _filterExcluding(excludeMode: true)
          .map((r) => r.mode.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  List<String> get availableTags =>
      _filterExcluding(excludeTag: true)
          .map((r) => r.customTag.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  PortfolioSummary get summary => PortfolioSummary.fromRecords(records);

  PortfolioState copyWith({
    bool? isLoading,
    bool? isDemoMode,
    bool? isSignedIn,
    String? userEmail,
    String? userName,
    String? userPhotoUrl,
    String? spreadsheetId,
    String? error,
    bool clearError = false,
    List<PolicyRecord>? records,
    String? searchQuery,
    Set<String>? holderFilter,
    Set<String>? planFilter,
    Set<String>? statusFilter,
    Set<String>? modeFilter,
    Set<String>? tagFilter,
    bool? showWithoutPolicyNo,
  }) {
    return PortfolioState(
      isLoading: isLoading ?? this.isLoading,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      isSignedIn: isSignedIn ?? this.isSignedIn,
      userEmail: userEmail ?? this.userEmail,
      userName: userName ?? this.userName,
      userPhotoUrl: userPhotoUrl ?? this.userPhotoUrl,
      spreadsheetId: spreadsheetId ?? this.spreadsheetId,
      error: clearError ? null : (error ?? this.error),
      records: records ?? this.records,
      searchQuery: searchQuery ?? this.searchQuery,
      holderFilter: holderFilter ?? this.holderFilter,
      planFilter: planFilter ?? this.planFilter,
      statusFilter: statusFilter ?? this.statusFilter,
      modeFilter: modeFilter ?? this.modeFilter,
      tagFilter: tagFilter ?? this.tagFilter,
      showWithoutPolicyNo: showWithoutPolicyNo ?? this.showWithoutPolicyNo,
    );
  }
}

class PortfolioNotifier extends Notifier<PortfolioState> {
  final GoogleSheetsService _sheetsService = GoogleSheetsService();
  bool _isSyncing = false;
  DateTime? _lastSyncAttempt;

  @override
  PortfolioState build() {
    Future.microtask(_trySilentSignIn);
    return const PortfolioState();
  }

  Future<File?> _sessionFile() async {
    if (kIsWeb) return null;
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/.google_session.json');
  }

  Future<void> _saveSessionCache({
    required String email,
    String? name,
    String? photoUrl,
    required String spreadsheetId,
    required List<PolicyRecord> records,
  }) async {
    try {
      final f = await _sessionFile();
      if (f == null) return;
      final payload = jsonEncode({
        'email': email,
        'name': name,
        'photoUrl': photoUrl,
        'spreadsheetId': spreadsheetId,
        'accessToken': _sheetsService.cachedAccessToken,
        'tokenExpiry': _sheetsService.cachedTokenExpiry?.toIso8601String(),
        'records': records.map((r) => r.toJson()).toList(),
      });
      await f.writeAsString(payload, flush: true);
    } catch (_) {}
  }

  Future<void> _clearSessionCache() async {
    try {
      final f = await _sessionFile();
      if (f != null && await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _trySilentSignIn() async {
    // 1. Restore cached session immediately so user opens straight into Dashboard
    // without triggering Android Credential Manager's account picker popup.
    try {
      final f = await _sessionFile();
      if (f != null && await f.exists()) {
        final data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final cachedEmail = data['email'] as String?;
        final cachedName = data['name'] as String?;
        final cachedPhoto = data['photoUrl'] as String?;
        final cachedSheetId = data['spreadsheetId'] as String?;
        final cachedToken = data['accessToken'] as String?;
        final cachedExpiryStr = data['tokenExpiry'] as String?;
        final cachedExpiry = cachedExpiryStr != null
            ? DateTime.tryParse(cachedExpiryStr)
            : null;
        final cachedRecords = ((data['records'] as List?) ?? [])
            .map((e) => PolicyRecord.fromJson(e as Map<String, dynamic>))
            .toList();
        if (cachedEmail != null && cachedSheetId != null) {
          _sheetsService.setSpreadsheetId(cachedSheetId);
          _sheetsService.setCachedToken(cachedToken, cachedExpiry);
          state = state.copyWith(
            isLoading: false,
            isDemoMode: false,
            isSignedIn: true,
            userEmail: cachedEmail,
            userName: cachedName,
            userPhotoUrl: cachedPhoto,
            spreadsheetId: cachedSheetId,
            records: cachedRecords,
          );
          return;
        }
      }
    } catch (_) {}
  }

  /// Silently syncs sheet data when resuming from background/idle ONLY if an
  /// active in-memory Google session already exists (never pops up account picker).
  Future<void> resumeAndSync() async {
    if (!state.isSignedIn ||
        state.isDemoMode ||
        _isSyncing ||
        !_sheetsService.isSignedIn) {
      return;
    }
    final now = DateTime.now();
    if (_lastSyncAttempt != null &&
        now.difference(_lastSyncAttempt!).inSeconds < 30) {
      return;
    }
    _isSyncing = true;
    _lastSyncAttempt = now;
    try {
      final account = await _sheetsService.trySilentSignIn();
      if (account == null) return;
      final sheetId =
          state.spreadsheetId != null && state.spreadsheetId!.isNotEmpty
          ? state.spreadsheetId!
          : await _sheetsService.findOrCreatePortfolioSheet();
      _sheetsService.setSpreadsheetId(sheetId);
      final records = await _sheetsService.fetchPolicies();
      await _saveSessionCache(
        email: account.email,
        name: account.displayName,
        photoUrl: account.photoUrl,
        spreadsheetId: sheetId,
        records: records,
      );
      state = state.copyWith(
        isLoading: false,
        userEmail: account.email,
        userName: account.displayName,
        userPhotoUrl: account.photoUrl,
        spreadsheetId: sheetId,
        records: records,
        clearError: true,
      );
    } catch (_) {
      // Keep existing cached data intact on transient/offline errors.
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final account = await _sheetsService.signIn();
      if (account == null) {
        state = state.copyWith(isLoading: false);
        return;
      }
      final sheetId = await _sheetsService.findOrCreatePortfolioSheet();
      final records = await _sheetsService.fetchPolicies();
      await _saveSessionCache(
        email: account.email,
        name: account.displayName,
        photoUrl: account.photoUrl,
        spreadsheetId: sheetId,
        records: records,
      );
      state = state.copyWith(
        isLoading: false,
        isDemoMode: false,
        isSignedIn: true,
        userEmail: account.email,
        userName: account.displayName,
        userPhotoUrl: account.photoUrl,
        spreadsheetId: sheetId,
        records: records,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Google Sign-In failed: $e',
      );
    }
  }

  void enterDemoMode() {
    state = state.copyWith(
      isLoading: false,
      isDemoMode: true,
      isSignedIn: false,
      userEmail: 'demo@portfolio.local',
      userName: 'Demo User',
      spreadsheetId: 'DEMO_SHEET',
      records: GoogleSheetsService.sampleRecords(),
      clearError: true,
    );
  }

  Future<void> signOut() async {
    await _clearSessionCache();
    if (state.isSignedIn) {
      await _sheetsService.signOut();
    }
    state = const PortfolioState();
  }

  Future<void> refresh() async {
    if (state.isDemoMode) {
      state = state.copyWith(
        records: GoogleSheetsService.sampleRecords(),
        clearError: true,
      );
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final records = await _sheetsService.fetchPolicies(
        allowInteractive: false,
      );
      if (state.userEmail != null && state.spreadsheetId != null) {
        await _saveSessionCache(
          email: state.userEmail!,
          name: state.userName,
          photoUrl: state.userPhotoUrl,
          spreadsheetId: state.spreadsheetId!,
          records: records,
        );
      }
      state = state.copyWith(isLoading: false, records: records);
    } catch (_) {
      // Keep cached data intact without forcing account picker on refresh.
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> _updateCache(List<PolicyRecord> records) async {
    if (state.userEmail != null && state.spreadsheetId != null) {
      await _saveSessionCache(
        email: state.userEmail!,
        name: state.userName,
        photoUrl: state.userPhotoUrl,
        spreadsheetId: state.spreadsheetId!,
        records: records,
      );
    }
  }

  Future<String?> addPolicy(PolicyRecord record) async {
    if (state.isDemoMode) {
      final nextRow = state.records.length + 2;
      state = state.copyWith(
        records: [
          ...state.records,
          record.copyWith(rowIndex: nextRow),
        ],
      );
      return null;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.addPolicy(record);
      final records = await _sheetsService.fetchPolicies();
      await _updateCache(records);
      state = state.copyWith(isLoading: false, records: records);
      return null;
    } catch (e) {
      final msg = 'Failed to add policy: $e';
      state = state.copyWith(isLoading: false, error: msg);
      return msg;
    }
  }

  Future<String?> updatePolicy(PolicyRecord record) async {
    if (state.isDemoMode) {
      final updated = state.records
          .map((r) => r.rowIndex == record.rowIndex ? record : r)
          .toList();
      state = state.copyWith(records: updated);
      return null;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.updatePolicy(record);
      final records = await _sheetsService.fetchPolicies();
      await _updateCache(records);
      state = state.copyWith(isLoading: false, records: records);
      return null;
    } catch (e) {
      final msg = 'Failed to update policy: $e';
      state = state.copyWith(isLoading: false, error: msg);
      return msg;
    }
  }

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);
  void setHolderFilter(Set<String> holder) =>
      state = state.copyWith(holderFilter: holder);
  void setPlanFilter(Set<String> plan) =>
      state = state.copyWith(planFilter: plan);
  void setStatusFilter(Set<String> status) =>
      state = state.copyWith(statusFilter: status);
  void setModeFilter(Set<String> mode) =>
      state = state.copyWith(modeFilter: mode);
  void setTagFilter(Set<String> tag) => state = state.copyWith(tagFilter: tag);
  void setShowWithoutPolicyNo(bool value) =>
      state = state.copyWith(showWithoutPolicyNo: value);

  Future<String?> deletePolicy(PolicyRecord record) async {
    if (state.isDemoMode) {
      state = state.copyWith(
        records: state.records
            .where((r) => r.rowIndex != record.rowIndex)
            .toList(),
      );
      return null;
    }
    if (record.rowIndex == null) return 'Missing sheet row reference.';
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.deletePolicy(record.rowIndex!);
      final records = await _sheetsService.fetchPolicies();
      await _updateCache(records);
      state = state.copyWith(isLoading: false, records: records);
      return null;
    } catch (e) {
      final msg = 'Failed to delete policy: $e';
      state = state.copyWith(isLoading: false, error: msg);
      return msg;
    }
  }

  Future<String?> markPolicyPaid(PolicyRecord record) async {
    if (record.policyNo.trim().isEmpty) {
      return 'Cannot mark as paid without a policy number.';
    }
    return updatePolicy(record.markPaid());
  }

  Future<String?> importPolicies(List<PolicyRecord> newRecords) async {
    if (newRecords.isEmpty) return null;
    if (state.isDemoMode) {
      var nextRow = state.records.length + 2;
      final withRows = [
        for (final r in newRecords) r.copyWith(rowIndex: nextRow++),
      ];
      state = state.copyWith(records: [...state.records, ...withRows]);
      return null;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.appendPolicies(newRecords);
      final records = await _sheetsService.fetchPolicies();
      await _updateCache(records);
      state = state.copyWith(isLoading: false, records: records);
      return null;
    } catch (e) {
      final msg = 'Import failed: $e';
      state = state.copyWith(isLoading: false, error: msg);
      return msg;
    }
  }

  Future<List<({String id, String name})>> listDriveSpreadsheets() =>
      _sheetsService.listDriveSpreadsheets();

  Future<void> linkSpreadsheet(String spreadsheetId) async {
    _sheetsService.setSpreadsheetId(spreadsheetId);
    state = state.copyWith(
      isLoading: true,
      spreadsheetId: spreadsheetId,
      clearError: true,
    );
    try {
      final records = await _sheetsService.fetchPolicies();
      state = state.copyWith(isLoading: false, records: records);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Link failed: $e');
    }
  }

  void unlinkSpreadsheet() {
    _sheetsService.setSpreadsheetId(null);
    state = state.copyWith(spreadsheetId: '', records: []);
  }

  Future<void> deleteAllMasterData() async {
    if (state.isDemoMode) {
      state = state.copyWith(records: []);
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.clearAllPolicies();
      state = state.copyWith(isLoading: false, records: []);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Delete failed: $e');
    }
  }

  Future<void> archiveMasterData() async {
    if (state.isDemoMode) {
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.archiveAndClearPolicies(state.records);
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Archive failed: $e');
    }
  }
}

final portfolioProvider = NotifierProvider<PortfolioNotifier, PortfolioState>(
  PortfolioNotifier.new,
);
