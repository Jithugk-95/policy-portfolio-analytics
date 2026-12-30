import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/policy_record.dart';
import '../theme/app_theme.dart';

class KpiCards extends StatelessWidget {
  final PortfolioSummary summary;
  final VoidCallback? onFollowUpTap;
  final VoidCallback? onTotalPoliciesTap;

  const KpiCards({
    super.key,
    required this.summary,
    this.onFollowUpTap,
    this.onTotalPoliciesTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currency = NumberFormat.compactCurrency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 1,
    );

    final items = [
      _KpiItem(
        title: 'Total Policies (Unique)',
        value: '${summary.uniquePolicies}',
        icon: Icons.layers_outlined,
        color: isDark ? AppTheme.successDark : AppTheme.success,
        tint: isDark
            ? const Color(0xFF064E3B).withValues(alpha: 0.45)
            : const Color(0xFFECFDF5),
      ),
      _KpiItem(
        title: 'Total Premium (Unique)',
        value: currency.format(summary.uniqueTotalPremium),
        icon: Icons.monetization_on_outlined,
        color: isDark ? AppTheme.infoDark : AppTheme.info,
        tint: isDark
            ? const Color(0xFF3B0764).withValues(alpha: 0.35)
            : const Color(0xFFF5F3FF),
      ),
      _KpiItem(
        title: 'Due This/Next Month',
        value: '${summary.dueThisOrNextMonth}',
        icon: Icons.calendar_today_outlined,
        color: isDark ? AppTheme.warningDark : AppTheme.warning,
        tint: isDark
            ? const Color(0xFF78350F).withValues(alpha: 0.35)
            : const Color(0xFFFFFBEB),
      ),
      _KpiItem(
        title: 'Past Due Month',
        value: '${summary.pastDueMonth}',
        icon: Icons.warning_amber_outlined,
        color: isDark ? AppTheme.dangerDark : AppTheme.danger,
        tint: isDark
            ? const Color(0xFF7F1D1D).withValues(alpha: 0.35)
            : const Color(0xFFFEF2F2),
      ),
      _KpiItem(
        title: 'Total Policy Records',
        value: '${summary.totalRecords}',
        icon: Icons.folder_copy_outlined,
        color: Theme.of(context).colorScheme.primary,
        tint: Theme.of(context).colorScheme.surface,
      ),
      _KpiItem(
        title: 'Follow-up Required',
        value: '${summary.followUpRequired}',
        icon: Icons.person_search_outlined,
        color: Theme.of(context).colorScheme.tertiary,
        tint: Theme.of(context).colorScheme.surface,
      ),
      _KpiItem(
        title: 'Missing FUP',
        value: '${summary.missingFup}',
        icon: Icons.event_busy_outlined,
        color: isDark ? AppTheme.dangerDark : AppTheme.danger,
        tint: Theme.of(context).colorScheme.surface,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 1100
            ? 4
            : width >= 700
            ? 3
            : 2;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: width >= 700 ? 2.5 : 2.15,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final VoidCallback? onTap = switch (item.title) {
              'Follow-up Required' => onFollowUpTap,
              'Total Policies (Unique)' => onTotalPoliciesTap,
              _ => null,
            };
            return Card(
              color: item.tint,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(item.icon, size: 18, color: item.color),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.value,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _KpiItem {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Color tint;

  const _KpiItem({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.tint,
  });
}
