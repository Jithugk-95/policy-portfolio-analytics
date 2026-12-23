import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/policy_record.dart';
import '../providers/portfolio_provider.dart';
import '../providers/theme_provider.dart';
import '../services/export_service.dart';
import '../widgets/import_mapping_dialog.dart';
import '../widgets/kpi_cards.dart';
import '../widgets/policy_form_dialog.dart';
import '../widgets/portfolio_charts.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _wasPaused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasPaused = true;
    } else if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      ref.read(portfolioProvider.notifier).resumeAndSync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(portfolioProvider);
    final notifier = ref.read(portfolioProvider.notifier);
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;

    final pages = [
      _OverviewTab(
        state: state,
        onTotalPoliciesTap: () {
          notifier.setExcludeFollowUps(true);
          setState(() => _selectedIndex = 1);
        },
      ),
      _PoliciesTab(state: state),
      _SettingsTab(state: state),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Policy Portfolio Analytics'),
        actions: [
          if (state.isDemoMode)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('Demo Mode'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: state.isLoading ? null : notifier.refresh,
            icon: state.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Add Policy',
            onPressed: () => _openAddDialog(context),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Row(
        children: [
          if (isDesktop)
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: Text('Overview'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.table_chart_outlined),
                  selectedIcon: Icon(Icons.table_chart),
                  label: Text('Policies'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: Text('Settings'),
                ),
              ],
            ),
          if (isDesktop) const VerticalDivider(width: 1),
          Expanded(child: pages[_selectedIndex]),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Overview',
                ),
                NavigationDestination(
                  icon: Icon(Icons.table_chart_outlined),
                  selectedIcon: Icon(Icons.table_chart),
                  label: 'Policies',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings',
                ),
              ],
            ),
    );
  }

  Future<void> _openAddDialog(BuildContext context) async {
    final result = await showDialog<PolicyRecord>(
      context: context,
      builder: (_) => const PolicyFormDialog(),
    );
    if (result != null) {
      await ref.read(portfolioProvider.notifier).addPolicy(result);
    }
  }
}

class _OverviewTab extends ConsumerWidget {
  final PortfolioState state;
  final VoidCallback onTotalPoliciesTap;
  final GlobalKey _followUpKey = GlobalKey();

  _OverviewTab({required this.state, required this.onTotalPoliciesTap});

  void _scrollToFollowUps() {
    final ctx = _followUpKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = state.summary;
    final followUps =
        state.records.where((r) => r.isFollowUpPlaceholder).toList();
    final currency = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return RefreshIndicator(
      onRefresh: () => ref.read(portfolioProvider.notifier).refresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          KpiCards(
            summary: summary,
            onFollowUpTap: _scrollToFollowUps,
            onTotalPoliciesTap: onTotalPoliciesTap,
          ),
          const SizedBox(height: 16),
          PortfolioCharts(summary: summary),
          if (followUps.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              key: _followUpKey,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Follow-up List (${followUps.length})',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    for (final f in followUps)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.person_outline),
                        trailing: const Icon(Icons.edit_outlined, size: 18),
                        title: Text(f.holderName),
                        subtitle: Text(
                          'Plan: ${f.planCode.isEmpty ? "N/A" : f.planCode} • SA: ${currency.format(f.sumAssured)} • Premium: ${currency.format(f.premium)}',
                        ),
                        onTap: () async {
                          final updated = await showDialog<PolicyRecord>(
                            context: context,
                            builder: (_) => PolicyFormDialog(existing: f),
                          );
                          if (updated != null) {
                            await ref
                                .read(portfolioProvider.notifier)
                                .updatePolicy(updated);
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}

class _PoliciesTab extends ConsumerStatefulWidget {
  final PortfolioState state;

  const _PoliciesTab({required this.state});

  @override
  ConsumerState<_PoliciesTab> createState() => _PoliciesTabState();
}

class _PoliciesTabState extends ConsumerState<_PoliciesTab> {
  String? _actionMessage;
  int _rowsPerPage = 10;
  late final TextEditingController _searchCtrl;
  final GlobalKey<PaginatedDataTableState> _tableKey =
      GlobalKey<PaginatedDataTableState>();

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.state.searchQuery);
  }

  void _resetToFirstPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tableKey.currentState?.pageTo(0);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runAnimatedAction(
    String label,
    Future<void> Function() action,
  ) async {
    setState(() => _actionMessage = label);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _actionMessage = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final notifier = ref.read(portfolioProvider.notifier);
    final records = state.filteredRecords;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _actionMessage != null
                ? Padding(
                    key: ValueKey(_actionMessage),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: LinearProgressIndicator(minHeight: 4),
                  )
                : const SizedBox.shrink(),
          ),
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search name, policy no, tag...',
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        notifier.setSearchQuery('');
                        _resetToFirstPage();
                        setState(() {});
                      },
                    )
                  : null,
            ),
            onChanged: (v) {
              notifier.setSearchQuery(v);
              _resetToFirstPage();
              setState(() {});
            },
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Follow Ups'),
                  selected: state.followUpOnly,
                  onSelected: (v) {
                    notifier.setFollowUpOnly(v);
                    _resetToFirstPage();
                  },
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Exclude Follow Ups'),
                  selected: state.excludeFollowUps,
                  onSelected: (v) {
                    notifier.setExcludeFollowUps(v);
                    _resetToFirstPage();
                  },
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  enabled: records.isNotEmpty,
                  onSelected: (ext) async {
                    final path = await ExportService.saveToLocalDevice(
                      records,
                      format: ext,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Saved to $path')),
                      );
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'csv', child: Text('Export CSV (.csv)')),
                    PopupMenuItem(value: 'xls', child: Text('Export Excel (.xls)')),
                    PopupMenuItem(value: 'xlsx', child: Text('Export Excel (.xlsx)')),
                    PopupMenuItem(value: 'pdf', child: Text('Export PDF (.pdf)')),
                    PopupMenuItem(value: 'png', child: Text('Export Image (.png)')),
                  ],
                  child: IgnorePointer(
                    child: OutlinedButton.icon(
                      onPressed: records.isEmpty ? null : () {},
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Export'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                PopupMenuButton<String>(
                  enabled: records.isNotEmpty,
                  onSelected: (ext) async {
                    await ExportService.shareAs(records, format: ext);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'csv', child: Text('Share CSV (.csv)')),
                    PopupMenuItem(value: 'xls', child: Text('Share Excel (.xls)')),
                    PopupMenuItem(value: 'xlsx', child: Text('Share Excel (.xlsx)')),
                    PopupMenuItem(value: 'pdf', child: Text('Share PDF (.pdf)')),
                    PopupMenuItem(value: 'png', child: Text('Share Image (.png)')),
                  ],
                  child: IgnorePointer(
                    child: OutlinedButton.icon(
                      onPressed: records.isEmpty ? null : () {},
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: RefreshIndicator(
              onRefresh: notifier.refresh,
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: PaginatedDataTable(
                  key: _tableKey,
                  columnSpacing: 18,
                  horizontalMargin: 16,
                  rowsPerPage: _rowsPerPage,
                  availableRowsPerPage: const [5, 10, 20, 50, 100],
                  onRowsPerPageChanged: (v) {
                    if (v != null) setState(() => _rowsPerPage = v);
                  },
                  columns: [
                    const DataColumn(label: Text('Policy No')),
                    DataColumn(
                      label: _FilterableHeader(
                        title: 'Name',
                        selectedValues: state.holderFilter,
                        options: state.availableHolders,
                        onSelected: (v) {
                          notifier.setHolderFilter(v);
                          _resetToFirstPage();
                        },
                      ),
                    ),
                    DataColumn(
                      label: _FilterableHeader(
                        title: 'Plan (T)',
                        selectedValues: state.planFilter,
                        options: state.availablePlans,
                        onSelected: (v) {
                          notifier.setPlanFilter(v);
                          _resetToFirstPage();
                        },
                      ),
                    ),
                    DataColumn(
                      label: _FilterableHeader(
                        title: 'Mode',
                        selectedValues: state.modeFilter,
                        options: state.availableModes,
                        onSelected: (v) {
                          notifier.setModeFilter(v);
                          _resetToFirstPage();
                        },
                      ),
                    ),
                    const DataColumn(label: Text('Sum Assured'), numeric: true),
                    const DataColumn(label: Text('Premium'), numeric: true),
                    const DataColumn(label: Text('Due Date(FUP)')),
                    const DataColumn(label: Text('PPT')),
                    DataColumn(
                      label: _FilterableHeader(
                        title: 'Status',
                        selectedValues: state.statusFilter,
                        options: state.availableStatuses,
                        onSelected: (v) {
                          notifier.setStatusFilter(v);
                          _resetToFirstPage();
                        },
                      ),
                    ),
                    DataColumn(
                      label: _FilterableHeader(
                        title: 'Tag',
                        selectedValues: state.tagFilter,
                        options: state.availableTags,
                        onSelected: (v) {
                          notifier.setTagFilter(v);
                          _resetToFirstPage();
                        },
                      ),
                    ),
                    const DataColumn(label: Text('Last Paid')),
                    const DataColumn(label: Text('Actions')),
                  ],
                  source: _PolicyDataSource(
                    records: records,
                    onEdit: (record) async {
                      final updated = await showDialog<PolicyRecord>(
                        context: context,
                        builder: (_) => PolicyFormDialog(existing: record),
                      );
                      if (updated != null) {
                        await _runAnimatedAction(
                          'Updating policy...',
                          () => notifier.updatePolicy(updated),
                        );
                      }
                    },
                    onPaid: (record) async {
                      await _runAnimatedAction(
                        'Marking paid...',
                        () => notifier.markPolicyPaid(record),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Marked ${record.holderName} as Paid. Next FUP updated.',
                            ),
                          ),
                        );
                      }
                    },
                    onDelete: (record) async {
                      await _runAnimatedAction(
                        'Deleting policy...',
                        () => notifier.deletePolicy(record),
                      );
                    },
                  ),
                ),
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterableHeader extends StatelessWidget {
  final String title;
  final Set<String> selectedValues;
  final List<String> options;
  final ValueChanged<Set<String>> onSelected;

  const _FilterableHeader({
    required this.title,
    required this.selectedValues,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isFiltered = selectedValues.isNotEmpty;
    return InkWell(
      onTap: () => _openSearchableFilter(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title),
          const SizedBox(width: 4),
          Icon(
            isFiltered ? Icons.filter_alt : Icons.filter_alt_outlined,
            size: 16,
            color: isFiltered ? Theme.of(context).colorScheme.primary : null,
          ),
        ],
      ),
    );
  }

  Future<void> _openSearchableFilter(BuildContext context) async {
    final filterCtrl = TextEditingController();
    var query = '';
    final tempSelected = Set<String>.from(selectedValues);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final filtered = options
              .where((o) => o.toLowerCase().contains(query.toLowerCase()))
              .toList();
          return AlertDialog(
            title: Text('Filter $title'),
            content: SizedBox(
              width: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: filterCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Search...',
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                filterCtrl.clear();
                                setState(() => query = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final opt = filtered[i];
                        final checked = tempSelected.contains(opt);
                        return CheckboxListTile(
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: checked,
                          title: Text(opt),
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                tempSelected.add(opt);
                              } else {
                                tempSelected.remove(opt);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  tempSelected.clear();
                  Navigator.of(ctx).pop(true);
                },
                child: const Text('Clear'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed == true) {
      onSelected(tempSelected);
    }
  }
}

class _PolicyDataSource extends DataTableSource {
  final List<PolicyRecord> records;
  final Future<void> Function(PolicyRecord) onEdit;
  final Future<void> Function(PolicyRecord) onPaid;
  final Future<void> Function(PolicyRecord) onDelete;
  final _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  _PolicyDataSource({
    required this.records,
    required this.onEdit,
    required this.onPaid,
    required this.onDelete,
  });

  @override
  DataRow? getRow(int index) {
    if (index >= records.length) return null;
    final r = records[index];
    return DataRow(
      cells: [
        DataCell(Text(r.policyNo.isEmpty ? '—' : r.policyNo)),
        DataCell(Text(r.holderName)),
        DataCell(Text(r.planCode)),
        DataCell(Text(r.mode)),
        DataCell(Text(_currency.format(r.sumAssured))),
        DataCell(Text(_currency.format(r.premium))),
        DataCell(Text(r.fup)),
        DataCell(Text(r.ppt)),
        DataCell(Text(r.policyStatus)),
        DataCell(Text(r.customTag)),
        DataCell(Text(r.lastPaid.isEmpty ? '—' : r.lastPaid)),
        DataCell(
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 18),
            onSelected: (action) async {
              if (action == 'edit') {
                await onEdit(r);
              } else if (action == 'paid') {
                await onPaid(r);
              } else if (action == 'delete') {
                await onDelete(r);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'paid', child: Text('Paid')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => records.length;

  @override
  int get selectedRowCount => 0;
}

class _SettingsTab extends ConsumerWidget {
  final PortfolioState state;

  const _SettingsTab({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(portfolioProvider.notifier);
    final themeMode = ref.watch(themeProvider);
    final themeNotifier = ref.read(themeProvider.notifier);

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: const Text('Account'),
                  subtitle: Text(state.userEmail ?? 'Not signed in'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_view_outlined),
                  title: const Text('Connected Google Sheet ID'),
                  subtitle: Text(state.spreadsheetId ?? 'None'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: const Text('Theme'),
                  subtitle: Text(switch (themeMode) {
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                    ThemeMode.system => 'System default',
                  }),
                  trailing: DropdownButton<ThemeMode>(
                    value: themeMode,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System default'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                    onChanged: (mode) {
                      if (mode != null) themeNotifier.setThemeMode(mode);
                    },
                  ),
                ),
                const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.link),
                title: const Text('Link Spreadsheet'),
                subtitle: const Text(
                  'Link an existing sheet (Drive/Device) or upload new',
                ),
                onTap: () => _showLinkOptions(context, notifier),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.link_off),
                title: const Text('Unlink Spreadsheet'),
                subtitle: const Text('Disconnect the current Google Sheet'),
                onTap: () {
                  notifier.unlinkSpreadsheet();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Spreadsheet unlinked')),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(state.isDemoMode ? 'Exit Demo' : 'Sign Out'),
                onTap: notifier.signOut,
              ),
            ],
          ),
        ),
        ],
      ),
    );
  }

  Future<void> _uploadAndAppend(
    BuildContext context,
    PortfolioNotifier notifier,
  ) async {
    final imported = await ImportMappingDialog.pickAndMap(context);
    if (imported != null && imported.isNotEmpty) {
      await notifier.importPolicies(imported);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Appended ${imported.length} policies')),
        );
      }
    }
  }

  Future<void> _showLinkOptions(
    BuildContext context,
    PortfolioNotifier notifier,
  ) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Link Spreadsheet'),
        content: const Text('Choose how you want to link data:'),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(ctx).pop('existing'),
            icon: const Icon(Icons.folder_open),
            label: const Text('Link Existing Sheet'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop('upload'),
            icon: const Icon(Icons.upload_file),
            label: const Text('Upload New'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (choice == 'upload' && context.mounted) {
      await _uploadAndAppend(context, notifier);
    } else if (choice == 'existing' && context.mounted) {
      final source = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Select Sheet Source'),
          actions: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(ctx).pop('device'),
              icon: const Icon(Icons.smartphone),
              label: const Text('Device'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop('drive'),
              icon: const Icon(Icons.add_to_drive),
              label: const Text('Google Drive'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (source == 'device' && context.mounted) {
        await _uploadAndAppend(context, notifier);
      } else if (source == 'drive' && context.mounted) {
        final sheets = await notifier.listDriveSpreadsheets();
        if (!context.mounted) return;
        final selectedId = await showDialog<String>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('Select Google Sheet'),
            children: sheets
                .map(
                  (s) => SimpleDialogOption(
                    onPressed: () => Navigator.of(ctx).pop(s.id),
                    child: Text(s.name),
                  ),
                )
                .toList(),
          ),
        );
        if (selectedId != null) {
          await notifier.linkSpreadsheet(selectedId);
        }
      }
    }
  }
}
