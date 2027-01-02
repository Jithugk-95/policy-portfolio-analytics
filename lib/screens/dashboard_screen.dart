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
import 'policy_details_screen.dart';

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
          notifier.setShowWithoutPolicyNo(false);
          setState(() => _selectedIndex = 1);
        },
      ),
      _PoliciesTab(state: state),
      _MonthlyTab(state: state),
      _SettingsTab(state: state),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icon/app_icon.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Text(switch (_selectedIndex) {
              0 => 'Portfolio Overview',
              1 => 'Policies',
              2 => 'Monthly',
              _ => 'Settings',
            }),
          ],
        ),
        actions: [
          if (state.isDemoMode)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('Demo Mode'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (_selectedIndex == 1)
            PopupMenuButton<String>(
              tooltip: 'Share / Export',
              enabled: state.filteredRecords.isNotEmpty,
              icon: const Icon(Icons.ios_share),
              onSelected: (choice) async {
                final parts = choice.split(':');
                final mode = parts[0];
                final format = parts[1];
                final records = state.filteredRecords;
                if (mode == 'export') {
                  final path = await ExportService.saveToLocalDevice(
                    records,
                    format: format,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Saved to $path')));
                  }
                } else {
                  await ExportService.shareAs(records, format: format);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  enabled: false,
                  child: Text(
                    'SHARE',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                PopupMenuItem(
                  value: 'share:csv',
                  child: Text('Share CSV (.csv)'),
                ),
                PopupMenuItem(
                  value: 'share:xls',
                  child: Text('Share Excel (.xls)'),
                ),
                PopupMenuItem(
                  value: 'share:xlsx',
                  child: Text('Share Excel (.xlsx)'),
                ),
                PopupMenuItem(
                  value: 'share:pdf',
                  child: Text('Share PDF (.pdf)'),
                ),
                PopupMenuItem(
                  value: 'share:png',
                  child: Text('Share Image (.png)'),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  enabled: false,
                  child: Text(
                    'EXPORT TO DEVICE',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                PopupMenuItem(
                  value: 'export:csv',
                  child: Text('Export CSV (.csv)'),
                ),
                PopupMenuItem(
                  value: 'export:xls',
                  child: Text('Export Excel (.xls)'),
                ),
                PopupMenuItem(
                  value: 'export:xlsx',
                  child: Text('Export Excel (.xlsx)'),
                ),
                PopupMenuItem(
                  value: 'export:pdf',
                  child: Text('Export PDF (.pdf)'),
                ),
                PopupMenuItem(
                  value: 'export:png',
                  child: Text('Export Image (.png)'),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: _selectedIndex == 3
          ? null
          : FloatingActionButton(
              tooltip: 'Add Policy',
              onPressed: () => _openAddDialog(context),
              child: const Icon(Icons.add),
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
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: Text('Overview'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.assignment_outlined),
                  selectedIcon: Icon(Icons.assignment),
                  label: Text('Policies'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: Text('Monthly'),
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
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Overview',
                ),
                NavigationDestination(
                  icon: Icon(Icons.assignment_outlined),
                  selectedIcon: Icon(Icons.assignment),
                  label: 'Policies',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: 'Monthly',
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
    final notifier = ref.read(portfolioProvider.notifier);
    final result = await showDialog<PolicyRecord>(
      context: context,
      builder: (_) => PolicyFormDialog(onSubmit: notifier.addPolicy),
    );
    if (result != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Policy saved for ${result.holderName}. You can now search and verify it.',
          ),
        ),
      );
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
    final followUps = state.records
        .where((r) => r.isFollowUpPlaceholder)
        .toList();
    final currency = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    final rawName = (state.userName?.trim().isNotEmpty == true)
        ? state.userName!.trim()
        : (state.userEmail ?? 'User').split('@').first;
    final displayName = rawName.isEmpty
        ? 'User'
        : '${rawName[0].toUpperCase()}${rawName.substring(1)}';

    return RefreshIndicator(
      onRefresh: () => ref.read(portfolioProvider.notifier).refresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .primaryContainer,
                  backgroundImage:
                      state.userPhotoUrl != null &&
                          state.userPhotoUrl!.isNotEmpty
                      ? NetworkImage(state.userPhotoUrl!)
                      : null,
                  child:
                      (state.userPhotoUrl == null ||
                          state.userPhotoUrl!.isEmpty)
                      ? Text(
                          displayName[0].toUpperCase(),
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Hi, $displayName 👋',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Upcoming Follow-ups (${followUps.length})',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      for (final f in followUps)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            child: Icon(
                              Icons.umbrella_outlined,
                              size: 18,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          title: Text(
                            f.holderName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Plan: ${f.planCode.isEmpty ? "N/A" : f.planCode} • SA: ${currency.format(f.sumAssured)} • Premium: ${currency.format(f.premium)}',
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PolicyDetailsScreen(record: f),
                            ),
                          ),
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

class _MonthlyTab extends ConsumerStatefulWidget {
  final PortfolioState state;

  const _MonthlyTab({required this.state});

  @override
  ConsumerState<_MonthlyTab> createState() => _MonthlyTabState();
}

class _MonthlyTabState extends ConsumerState<_MonthlyTab> {
  late String _selectedMonth;
  bool _isCardView = true;
  bool _initializedView = false;

  @override
  void initState() {
    super.initState();
    _selectedMonth = PolicyRecord.monthKeys[DateTime.now().month - 1];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedView) {
      _initializedView = true;
      _isCardView = MediaQuery.sizeOf(context).width < 800;
    }
  }

  void _stepMonth(int delta) {
    final idx = PolicyRecord.monthKeys.indexOf(_selectedMonth);
    final nextIdx = (idx + delta + 12) % 12;
    setState(() => _selectedMonth = PolicyRecord.monthKeys[nextIdx]);
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(portfolioProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final currency = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    final eligible = widget.state.records
        .where(
          (r) =>
              !r.isFollowUpPlaceholder &&
              r.policyNo.trim().isNotEmpty &&
              r.isEligibleInMonth(_selectedMonth),
        )
        .toList();

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous Month',
                    onPressed: () => _stepMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Center(
                      child: DropdownButton<String>(
                        value: _selectedMonth,
                        underline: const SizedBox.shrink(),
                        borderRadius: BorderRadius.circular(14),
                        dropdownColor: scheme.surface,
                        menuMaxHeight: 320,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                        items: PolicyRecord.monthKeys
                            .map(
                              (m) => DropdownMenuItem(value: m, child: Text(m)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedMonth = v);
                        },
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next Month',
                    onPressed: () => _stepMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${eligible.length} ${eligible.length == 1 ? "policy" : "policies"} eligible in $_selectedMonth',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.table_rows_outlined, size: 18),
                    label: Text('Table'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.view_agenda_outlined, size: 18),
                    label: Text('Card'),
                  ),
                ],
                selected: {_isCardView},
                onSelectionChanged: (s) => setState(() => _isCardView = s.first),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (eligible.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No policies eligible for payment in $_selectedMonth.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            )
          else if (_isCardView)
            for (final r in eligible) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PolicyDetailsScreen(record: r),
                    ),
                  ),
                  onLongPress: () => _showSharedCardActions(
                    context,
                    r,
                    notifier,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                r.holderName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              currency.format(r.premium),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Policy #${r.policyNo} • ${r.policyCodeAndTerm.isEmpty ? "N/A" : r.policyCodeAndTerm} • ${r.mode}',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'FUP: ${r.fup.isEmpty ? "—" : r.fup} • Status: ${r.policyStatus}',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ]
          else
            Card(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 18,
                  columns: const [
                    DataColumn(label: Text('Policy No')),
                    DataColumn(label: Text('Name')),
                    DataColumn(label: Text('Policy Code & Term')),
                    DataColumn(label: Text('Mode')),
                    DataColumn(label: Text('Premium'), numeric: true),
                    DataColumn(label: Text('FUP')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Last Paid')),
                  ],
                  rows: [
                    for (final r in eligible)
                      DataRow(
                        cells: [
                          DataCell(Text(r.policyNo)),
                          DataCell(Text(r.holderName)),
                          DataCell(
                            Text(
                              r.policyCodeAndTerm.isEmpty
                                  ? '—'
                                  : r.policyCodeAndTerm,
                            ),
                          ),
                          DataCell(Text(r.mode.isEmpty ? '—' : r.mode)),
                          DataCell(Text(currency.format(r.premium))),
                          DataCell(Text(r.fup.isEmpty ? '—' : r.fup)),
                          DataCell(Text(r.policyStatus)),
                          DataCell(Text(r.lastPaid.isEmpty ? '—' : r.lastPaid)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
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
  bool _isCardView = true;
  bool _initializedView = false;
  late final TextEditingController _searchCtrl;
  final GlobalKey<PaginatedDataTableState> _tableKey =
      GlobalKey<PaginatedDataTableState>();

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.state.searchQuery);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedView) {
      _initializedView = true;
      _isCardView = MediaQuery.sizeOf(context).width < 800;
    }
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
    final scheme = Theme.of(context).colorScheme;
    final currency = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _actionMessage != null
                ? Padding(
                    key: ValueKey(_actionMessage),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: const LinearProgressIndicator(minHeight: 4),
                  )
                : const SizedBox.shrink(),
          ),
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search name, policy no, tag...',
              isDense: true,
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
          Row(
            children: [
              FilterChip(
                showCheckmark: true,
                label: const Text('Follow Up'),
                selected: state.showWithoutPolicyNo,
                onSelected: (v) {
                  notifier.setShowWithoutPolicyNo(v);
                  _resetToFirstPage();
                },
              ),
              const Spacer(),
              // Switch between Table format and Card format
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.table_rows_outlined, size: 18),
                    label: Text('Table'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.view_agenda_outlined, size: 18),
                    label: Text('Card'),
                  ),
                ],
                selected: {_isCardView},
                onSelectionChanged: (s) =>
                    setState(() => _isCardView = s.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: RefreshIndicator(
              onRefresh: notifier.refresh,
              child: _isCardView
                  ? ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 72),
                      itemCount: records.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final r = records[i];
                        final isInForce = r.policyStatus.toLowerCase().contains(
                          'force',
                        );
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PolicyDetailsScreen(record: r),
                              ),
                            ),
                            onLongPress: () =>
                                _showCardActions(context, r, notifier),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor:
                                            scheme.primaryContainer,
                                        child: Icon(
                                          Icons.verified_user_outlined,
                                          size: 18,
                                          color: scheme.onPrimaryContainer,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              r.holderName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                            ),
                                            Text(
                                              r.policyNo.isEmpty
                                                  ? 'Policy No: Not Allocated'
                                                  : 'Policy #${r.policyNo}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: scheme.primary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isInForce
                                              ? scheme.primaryContainer
                                              : scheme.surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: Text(
                                          r.policyStatus,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isInForce
                                                ? scheme.onPrimaryContainer
                                                : scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const Divider(height: 1),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${r.policyCodeAndTerm.isEmpty ? "N/A" : r.policyCodeAndTerm} • ${r.mode}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        'SA: ${currency.format(r.sumAssured)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'FUP: ${r.fup.isEmpty ? "—" : r.fup}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        'Premium: ${currency.format(r.premium)}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : Card(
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
                                title: 'Policy Code & Term',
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
                            const DataColumn(
                              label: Text('Sum Assured'),
                              numeric: true,
                            ),
                            const DataColumn(
                              label: Text('Premium'),
                              numeric: true,
                            ),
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
                                builder: (_) => PolicyFormDialog(
                                  existing: record,
                                  onSubmit: notifier.updatePolicy,
                                ),
                              );
                              if (updated != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Updated policy for ${updated.holderName}.',
                                    ),
                                  ),
                                );
                              }
                            },
                            onPaid: (record) async {
                              String? err;
                              await _runAnimatedAction(
                                'Marking paid...',
                                () async => err =
                                    await notifier.markPolicyPaid(record),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      err ??
                                          'Marked ${record.holderName} as Paid. Next FUP updated.',
                                    ),
                                  ),
                                );
                              }
                            },
                            onDelete: (record) async {
                              String? err;
                              await _runAnimatedAction(
                                'Deleting policy...',
                                () async =>
                                    err = await notifier.deletePolicy(record),
                              );
                              if (err != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(err!)),
                                );
                              }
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

  Future<void> _showCardActions(
    BuildContext context,
    PolicyRecord r,
    PortfolioNotifier notifier,
  ) =>
      _showSharedCardActions(
        context,
        r,
        notifier,
        runAnimated: _runAnimatedAction,
      );
}

Future<void> _showSharedCardActions(
  BuildContext context,
  PolicyRecord r,
  PortfolioNotifier notifier, {
  Future<void> Function(String, Future<void> Function())? runAnimated,
}) async {
  Future<void> exec(String label, Future<void> Function() fn) =>
      runAnimated != null ? runAnimated(label, fn) : fn();

  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (r.policyNo.trim().isNotEmpty)
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('Mark as Paid'),
              onTap: () => Navigator.of(ctx).pop('paid'),
            ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Edit Policy'),
            onTap: () => Navigator.of(ctx).pop('edit'),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline,
              color: Theme.of(ctx).colorScheme.error,
            ),
            title: Text(
              'Delete Policy',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
            onTap: () => Navigator.of(ctx).pop('delete'),
          ),
        ],
      ),
    ),
  );

  if (action == 'paid') {
    String? err;
    await exec('Marking paid...', () async => err = await notifier.markPolicyPaid(r));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? 'Marked ${r.holderName} as Paid.'),
        ),
      );
    }
  } else if (action == 'edit' && context.mounted) {
    final updated = await showDialog<PolicyRecord>(
      context: context,
      builder: (_) => PolicyFormDialog(
        existing: r,
        onSubmit: notifier.updatePolicy,
      ),
    );
    if (updated != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated policy for ${updated.holderName}.')),
      );
    }
  } else if (action == 'delete') {
    String? err;
    await exec('Deleting policy...', () async => err = await notifier.deletePolicy(r));
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err!)));
    }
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
        DataCell(Text(r.policyNo.isEmpty ? 'Not Allocated' : r.policyNo)),
        DataCell(Text(r.holderName)),
        DataCell(Text(r.policyCodeAndTerm)),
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
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              if (r.policyNo.trim().isNotEmpty)
                const PopupMenuItem(value: 'paid', child: Text('Paid')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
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
    final scheme = Theme.of(context).colorScheme;
    final email = state.userEmail ?? 'Not signed in';
    final displayName = (state.userName?.trim().isNotEmpty == true)
        ? state.userName!.trim()
        : email.split('@').first;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                backgroundImage:
                    state.userPhotoUrl != null && state.userPhotoUrl!.isNotEmpty
                    ? NetworkImage(state.userPhotoUrl!)
                    : null,
                child:
                    (state.userPhotoUrl == null || state.userPhotoUrl!.isEmpty)
                    ? Text(
                        initial,
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              title: Text(
                displayName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(email),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.table_chart, color: scheme.primary),
                  title: const Text('Google Sheets'),
                  subtitle: Text(
                    state.spreadsheetId?.isNotEmpty == true
                        ? 'Linked: ${state.spreadsheetId}'
                        : 'Not linked',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _confirmAndLink(context, notifier),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.link_off),
                  title: const Text('Unlink Spreadsheet'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    notifier.unlinkSpreadsheet();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Spreadsheet unlinked')),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: const Text('Theme'),
                  trailing: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto, size: 18),
                        tooltip: 'System',
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode, size: 18),
                        tooltip: 'Light',
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode, size: 18),
                        tooltip: 'Dark',
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) =>
                        themeNotifier.setThemeMode(s.first),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(Icons.logout, color: scheme.error),
              title: Text(
                state.isDemoMode ? 'Exit Demo' : 'Sign Out',
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: notifier.signOut,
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

  Future<void> _confirmAndLink(
    BuildContext context,
    PortfolioNotifier notifier,
  ) async {
    final currentId = state.spreadsheetId?.trim() ?? '';
    if (currentId.isNotEmpty) {
      final shortId = currentId.length > 20
          ? '${currentId.substring(0, 12)}...${currentId.substring(currentId.length - 6)}'
          : currentId;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final scheme = Theme.of(ctx).colorScheme;
          return AlertDialog(
            title: const Text('Replace linked spreadsheet?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "You're about to replace the currently linked Google Sheet. The app will stop syncing with it and use the new one instead.",
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: SelectableText(
                    'Spreadsheet ID: $shortId',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Link New Sheet'),
              ),
            ],
          );
        },
      );
      if (proceed != true || !context.mounted) return;
    }
    await _showLinkOptions(context, notifier);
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
        try {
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
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not access Google Drive: $e')),
            );
          }
        }
      }
    }
  }
}
