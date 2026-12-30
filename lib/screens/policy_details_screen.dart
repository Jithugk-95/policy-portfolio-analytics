import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/policy_record.dart';
import '../providers/portfolio_provider.dart';
import '../widgets/policy_form_dialog.dart';

class PolicyDetailsScreen extends ConsumerWidget {
  final PolicyRecord record;

  const PolicyDetailsScreen({super.key, required this.record});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(portfolioProvider.notifier);
    final currency = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    final isInForce = record.policyStatus.toLowerCase().contains('force');
    final statusBg = isInForce
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest;
    final statusFg = isInForce
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Policy Details'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.verified_user_outlined,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              record.holderName,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Policy No: ${record.policyNo.isEmpty ? "Not Assigned" : record.policyNo}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          record.policyStatus,
                          style: TextStyle(
                            color: statusFg,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  _DetailRow(
                    'Plan (T)',
                    record.planCode.isEmpty ? '—' : record.planCode,
                  ),
                  _DetailRow('Sum Assured', currency.format(record.sumAssured)),
                  _DetailRow('Premium Amount', currency.format(record.premium)),
                  _DetailRow(
                    'Payment Mode',
                    record.mode.isEmpty ? '—' : record.mode,
                  ),
                  _DetailRow(
                    'Next Premium Due (FUP)',
                    record.fup.isEmpty ? '—' : record.fup,
                  ),
                  _DetailRow(
                    'Last Paid',
                    record.lastPaid.isEmpty ? '—' : record.lastPaid,
                  ),
                  _DetailRow(
                    'PPT / Term',
                    '${record.ppt.isEmpty ? "—" : record.ppt} / ${record.policyTerm.isEmpty ? "—" : record.policyTerm}',
                  ),
                  _DetailRow('DOC', record.doc.isEmpty ? '—' : record.doc),
                  _DetailRow('DOB', record.dob.isEmpty ? '—' : record.dob),
                  _DetailRow(
                    'Tag',
                    record.customTag.isEmpty ? '—' : record.customTag,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.check_circle_outline,
                    color: scheme.primary,
                  ),
                  title: const Text('Mark as Paid'),
                  subtitle: const Text('Updates Last Paid & advances FUP'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await notifier.markPolicyPaid(record);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Marked as Paid')),
                      );
                      Navigator.of(context).pop();
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.edit_outlined, color: scheme.primary),
                  title: const Text('Edit Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _edit(context, notifier),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.delete_outline, color: scheme.error),
                  title: Text(
                    'Delete Policy',
                    style: TextStyle(color: scheme.error),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _confirmDelete(context, notifier),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, PortfolioNotifier notifier) async {
    final updated = await showDialog<PolicyRecord>(
      context: context,
      builder: (_) => PolicyFormDialog(existing: record),
    );
    if (updated != null) {
      await notifier.updatePolicy(updated);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    PortfolioNotifier notifier,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Policy?'),
        content: Text('Remove ${record.holderName} from your sheet?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await notifier.deletePolicy(record);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
