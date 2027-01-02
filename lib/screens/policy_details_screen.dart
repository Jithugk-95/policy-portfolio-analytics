import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/policy_record.dart';
import '../providers/portfolio_provider.dart';
import '../widgets/policy_form_dialog.dart';

class PolicyDetailsScreen extends ConsumerStatefulWidget {
  final PolicyRecord record;

  const PolicyDetailsScreen({super.key, required this.record});

  @override
  ConsumerState<PolicyDetailsScreen> createState() =>
      _PolicyDetailsScreenState();
}

class _PolicyDetailsScreenState extends ConsumerState<PolicyDetailsScreen> {
  late PolicyRecord _record;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(portfolioProvider.notifier);
    final currency = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    final hasPolicyNo = _record.policyNo.trim().isNotEmpty;
    final isInForce = _record.policyStatus.toLowerCase().contains('force');
    final statusBg =
        isInForce ? scheme.primaryContainer : scheme.surfaceContainerHighest;
    final statusFg =
        isInForce ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text('Policy Details')),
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
                              _record.holderName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Policy No: ${hasPolicyNo ? _record.policyNo : "Not Allocated"}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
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
                          _record.policyStatus,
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
                    'Policy Code & Term',
                    _record.policyCodeAndTerm.isEmpty
                        ? '—'
                        : _record.policyCodeAndTerm,
                  ),
                  _DetailRow('Sum Assured', currency.format(_record.sumAssured)),
                  _DetailRow('Premium Amount', currency.format(_record.premium)),
                  _DetailRow(
                    'Payment Mode',
                    _record.mode.isEmpty ? '—' : _record.mode,
                  ),
                  _DetailRow(
                    'Next Premium Due (FUP)',
                    _record.fup.isEmpty ? '—' : _record.fup,
                  ),
                  _DetailRow(
                    'Last Paid',
                    _record.lastPaid.isEmpty ? '—' : _record.lastPaid,
                  ),
                  _DetailRow('PPT', _record.ppt.isEmpty ? '—' : _record.ppt),
                  _DetailRow('DOC', _record.doc.isEmpty ? '—' : _record.doc),
                  _DetailRow('DOB', _record.dob.isEmpty ? '—' : _record.dob),
                  _DetailRow(
                    'Tag',
                    _record.customTag.isEmpty ? '—' : _record.customTag,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                if (hasPolicyNo) ...[
                  ListTile(
                    leading: Icon(
                      Icons.check_circle_outline,
                      color: scheme.primary,
                    ),
                    title: const Text('Mark as Paid'),
                    subtitle: const Text('Updates Last Paid & advances FUP'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final err = await notifier.markPolicyPaid(_record);
                      if (!context.mounted) return;
                      if (err != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(err)),
                        );
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Marked as Paid')),
                      );
                      Navigator.of(context).pop();
                    },
                  ),
                  const Divider(height: 1),
                ],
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
      builder: (_) => PolicyFormDialog(
        existing: _record,
        onSubmit: notifier.updatePolicy,
      ),
    );
    if (updated != null && mounted) {
      setState(() => _record = updated);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Policy updated for ${updated.holderName}.')),
      );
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
        content: Text('Remove ${_record.holderName} from your sheet?'),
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
      final err = await notifier.deletePolicy(_record);
      if (!context.mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
        return;
      }
      Navigator.of(context).pop();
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
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
