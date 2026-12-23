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
  final String? spreadsheetId;
  final String? error;
  final List<PolicyRecord> records;
  final String searchQuery;
  final Set<String> holderFilter;
  final Set<String> planFilter;
  final Set<String> statusFilter;
  final Set<String> modeFilter;
  final Set<String> tagFilter;
  final bool followUpOnly;
  final bool excludeFollowUps;

  const PortfolioState({
    this.isLoading = false,
    this.isDemoMode = false,
    this.isSignedIn = false,
    this.userEmail,
    this.spreadsheetId,
    this.error,
    this.records = const [],
    this.searchQuery = '',
    this.holderFilter = const {},
    this.planFilter = const {},
    this.statusFilter = const {},
    this.modeFilter = const {},
    this.tagFilter = const {},
    this.followUpOnly = false,
    this.excludeFollowUps = false,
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
      if (followUpOnly && !r.isFollowUpPlaceholder) return false;
      if (excludeFollowUps && r.isFollowUpPlaceholder) return false;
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
            (p) => p.toLowerCase() == r.planCode.trim().toLowerCase(),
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
        final match = r.holderName.toLowerCase().contains(q) ||
            r.policyNo.toLowerCase().contains(q) ||
            r.customTag.toLowerCase().contains(q) ||
            r.planCode.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  List<PolicyRecord> get filteredRecords => _filterExcluding();

  List<String> get availableHolders => _filterExcluding(excludeHolder: true)
      .map((r) => r.holderName.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  List<String> get availablePlans => _filterExcluding(excludePlan: true)
      .map((r) => r.planCode.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  List<String> get availableStatuses => _filterExcluding(excludeStatus: true)
      .map((r) => r.policyStatus.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  List<String> get availableModes => _filterExcluding(excludeMode: true)
      .map((r) => r.mode.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  List<String> get availableTags => _filterExcluding(excludeTag: true)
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
    bool? followUpOnly,
    bool? excludeFollowUps,
  }) {
    return PortfolioState(
      isLoading: isLoading ?? this.isLoading,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      isSignedIn: isSignedIn ?? this.isSignedIn,
      userEmail: userEmail ?? this.userEmail,
      spreadsheetId: spreadsheetId ?? this.spreadsheetId,
      error: clearError ? null : (error ?? this.error),
      records: records ?? this.records,
      searchQuery: searchQuery ?? this.searchQuery,
      holderFilter: holderFilter ?? this.holderFilter,
      planFilter: planFilter ?? this.planFilter,
      statusFilter: statusFilter ?? this.statusFilter,
      modeFilter: modeFilter ?? this.modeFilter,
      tagFilter: tagFilter ?? this.tagFilter,
      followUpOnly: followUpOnly ?? this.followUpOnly,
      excludeFollowUps: excludeFollowUps ?? this.excludeFollowUps,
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
    required String spreadsheetId,
    required List<PolicyRecord> records,
  }) async {
    try {
      final f = await _sessionFile();
      if (f == null) return;
      final payload = jsonEncode({
        'email': email,
        'spreadsheetId': spreadsheetId,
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
        final cachedSheetId = data['spreadsheetId'] as String?;
        final cachedRecords = ((data['records'] as List?) ?? [])
            .map((e) => PolicyRecord.fromJson(e as Map<String, dynamic>))
            .toList();
        if (cachedEmail != null && cachedSheetId != null) {
          _sheetsService.setSpreadsheetId(cachedSheetId);
          state = state.copyWith(
            isLoading: false,
            isDemoMode: false,
            isSignedIn: true,
            userEmail: cachedEmail,
            spreadsheetId: cachedSheetId,
            records: cachedRecords,
          );
          // 2. Quietly sync fresh data in the background if silent auth is available.
          await resumeAndSync();
          return;
        }
      }
    } catch (_) {}
  }

  /// Silently renews the Google session/token and refreshes sheet data when
  /// resuming from background/idle, without blanking cached data or forcing login.
  Future<void> resumeAndSync() async {
    if (!state.isSignedIn || state.isDemoMode || _isSyncing) return;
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
        spreadsheetId: sheetId,
        records: records,
      );
      state = state.copyWith(
        isLoading: false,
        userEmail: account.email,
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
        spreadsheetId: sheetId,
        records: records,
      );
      state = state.copyWith(
        isLoading: false,
        isDemoMode: false,
        isSignedIn: true,
        userEmail: account.email,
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
      final records = await _sheetsService.fetchPolicies();
      if (state.userEmail != null && state.spreadsheetId != null) {
        await _saveSessionCache(
          email: state.userEmail!,
          spreadsheetId: state.spreadsheetId!,
          records: records,
        );
      }
      state = state.copyWith(isLoading: false, records: records);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Refresh failed: $e');
    }
  }

  Future<void> addPolicy(PolicyRecord record) async {
    if (state.isDemoMode) {
      final nextRow = state.records.length + 2;
      state = state.copyWith(
        records: [...state.records, record.copyWith(rowIndex: nextRow)],
      );
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.addPolicy(record);
      final records = await _sheetsService.fetchPolicies();
      state = state.copyWith(isLoading: false, records: records);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Add failed: $e');
    }
  }

  Future<void> updatePolicy(PolicyRecord record) async {
    if (state.isDemoMode) {
      final updated = state.records
          .map((r) => r.rowIndex == record.rowIndex ? record : r)
          .toList();
      state = state.copyWith(records: updated);
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.updatePolicy(record);
      final records = await _sheetsService.fetchPolicies();
      state = state.copyWith(isLoading: false, records: records);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Update failed: $e');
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
  void setFollowUpOnly(bool value) => state = state.copyWith(
        followUpOnly: value,
        excludeFollowUps: value ? false : state.excludeFollowUps,
      );
  void setExcludeFollowUps(bool value) => state = state.copyWith(
        excludeFollowUps: value,
        followUpOnly: value ? false : state.followUpOnly,
      );

  Future<void> deletePolicy(PolicyRecord record) async {
    if (state.isDemoMode) {
      state = state.copyWith(
        records: state.records.where((r) => r.rowIndex != record.rowIndex).toList(),
      );
      return;
    }
    if (record.rowIndex == null) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.deletePolicy(record.rowIndex!);
      final records = await _sheetsService.fetchPolicies();
      state = state.copyWith(isLoading: false, records: records);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Delete failed: $e');
    }
  }

  Future<void> markPolicyPaid(PolicyRecord record) async {
    await updatePolicy(record.markPaid());
  }

  Future<void> importPolicies(List<PolicyRecord> newRecords) async {
    if (newRecords.isEmpty) return;
    if (state.isDemoMode) {
      var nextRow = state.records.length + 2;
      final withRows = [
        for (final r in newRecords) r.copyWith(rowIndex: nextRow++),
      ];
      state = state.copyWith(records: [...state.records, ...withRows]);
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _sheetsService.appendPolicies(newRecords);
      final records = await _sheetsService.fetchPolicies();
      state = state.copyWith(isLoading: false, records: records);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Import failed: $e');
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

final portfolioProvider =
    NotifierProvider<PortfolioNotifier, PortfolioState>(PortfolioNotifier.new);
