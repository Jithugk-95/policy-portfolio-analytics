import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/policy_record.dart';

class _IndianNumberFormatter extends TextInputFormatter {
  final _fmt = NumberFormat('#,##,###', 'en_IN');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '');
    final formatted = _fmt.format(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class PolicyFormDialog extends StatefulWidget {
  final PolicyRecord? existing;
  final Future<String?> Function(PolicyRecord)? onSubmit;

  const PolicyFormDialog({super.key, this.existing, this.onSubmit});

  @override
  State<PolicyFormDialog> createState() => _PolicyFormDialogState();
}

class _PolicyFormDialogState extends State<PolicyFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _policyNo;
  late final TextEditingController _holderName;
  late final TextEditingController _dob;
  late final TextEditingController _doc;
  late final TextEditingController _policyCodeAndTerm;
  late final TextEditingController _ppt;
  late final TextEditingController _sumAssured;
  late final TextEditingController _premium;
  late final TextEditingController _fup;
  late final TextEditingController _customTag;
  late final TextEditingController _lastPaid;
  late String _mode;
  late String _status;
  bool _isSaving = false;
  String? _submitError;

  static const _modes = [
    'Yearly',
    'Half-Yearly',
    'Quarterly',
    'Monthly',
    'Single',
  ];
  static const _statuses = [
    'Follow-up',
    'In Force',
    'Death Claim Applied',
    'Lapsed',
    'Surrendered',
    'Matured',
    'Paid Up',
    'Cancelled',
    'Closed',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _policyNo = TextEditingController(text: e?.policyNo ?? '');
    _holderName = TextEditingController(text: e?.holderName ?? '');
    _dob = TextEditingController(text: e?.dob ?? '');
    _doc = TextEditingController(text: e?.doc ?? '');
    _policyCodeAndTerm = TextEditingController(
      text: e?.policyCodeAndTerm ?? '',
    );
    _ppt = TextEditingController(text: e?.ppt ?? '');
    final inFmt = NumberFormat('#,##,###', 'en_IN');
    _sumAssured = TextEditingController(
      text: e != null && e.sumAssured > 0
          ? inFmt.format(e.sumAssured.round())
          : '',
    );
    _premium = TextEditingController(
      text: e != null && e.premium > 0 ? inFmt.format(e.premium.round()) : '',
    );
    _fup = TextEditingController(text: e?.fup ?? '');
    _customTag = TextEditingController(text: e?.customTag ?? '');
    _lastPaid = TextEditingController(text: e?.lastPaid ?? '');
    _mode = _modes.contains(e?.mode) ? e!.mode : 'Yearly';
    _status = _statuses.contains(e?.policyStatus)
        ? e!.policyStatus
        : 'Follow-up';
  }

  @override
  void dispose() {
    _policyNo.dispose();
    _holderName.dispose();
    _dob.dispose();
    _doc.dispose();
    _policyCodeAndTerm.dispose();
    _ppt.dispose();
    _sumAssured.dispose();
    _premium.dispose();
    _fup.dispose();
    _customTag.dispose();
    _lastPaid.dispose();
    super.dispose();
  }

  Future<void> _pickDate(
    TextEditingController controller, {
    String pattern = 'dd-MM-yyyy',
  }) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      controller.text = DateFormat(pattern).format(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Policy' : 'Add Policy'),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_submitError != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _submitError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _policyNo,
                        maxLength: 20,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {
                          if (!isEdit && _policyNo.text.trim().isEmpty) {
                            _status = 'Follow-up';
                          }
                        }),
                        decoration: const InputDecoration(
                          labelText: 'Policy Number',
                          hintText: 'Leave blank for follow-up',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _holderName,
                        decoration: const InputDecoration(
                          labelText: 'Policyholder Name *',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _policyCodeAndTerm,
                        validator: PolicyRecord.validateCodeAndTerm,
                        decoration: const InputDecoration(
                          labelText: 'Policy Code & Term',
                          hintText: 'e.g. 868-20',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _mode,
                        decoration: const InputDecoration(labelText: 'Mode'),
                        items: _modes
                            .map(
                              (m) => DropdownMenuItem(value: m, child: Text(m)),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _mode = v ?? 'Yearly'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _sumAssured,
                        keyboardType: TextInputType.number,
                        inputFormatters: [_IndianNumberFormatter()],
                        decoration: const InputDecoration(
                          labelText: 'Sum Assured (₹)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _premium,
                        keyboardType: TextInputType.number,
                        inputFormatters: [_IndianNumberFormatter()],
                        decoration: const InputDecoration(
                          labelText: 'Premium (₹)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _fup,
                        readOnly: true,
                        onTap: () => _pickDate(_fup, pattern: 'dd-MMM-yyyy'),
                        decoration: const InputDecoration(
                          labelText: 'FUP (DD-MMM-YYYY)',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: (!isEdit && _policyNo.text.trim().isEmpty)
                            ? 'Follow-up'
                            : _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: _statuses
                            .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)),
                            )
                            .toList(),
                        onChanged: (!isEdit && _policyNo.text.trim().isEmpty)
                            ? null
                            : (v) => setState(() => _status = v ?? 'Follow-up'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _doc,
                        readOnly: true,
                        onTap: () => _pickDate(_doc),
                        decoration: const InputDecoration(
                          labelText: 'DOC (DD-MM-YYYY)',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _dob,
                        readOnly: true,
                        onTap: () => _pickDate(_dob),
                        decoration: const InputDecoration(
                          labelText: 'DOB (DD-MM-YYYY)',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _ppt,
                  decoration: const InputDecoration(labelText: 'PPT'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _customTag,
                        decoration: const InputDecoration(
                          labelText: 'Custom Tag (Family / Group)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lastPaid,
                        readOnly: true,
                        onTap: () => _pickDate(_lastPaid),
                        decoration: const InputDecoration(
                          labelText: 'Last Paid (DD-MM-YYYY)',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  final isEdit = widget.existing != null;
                  final effectiveStatus =
                      (!isEdit && _policyNo.text.trim().isEmpty)
                          ? 'Follow-up'
                          : _status;
                  final record = PolicyRecord(
                    rowIndex: widget.existing?.rowIndex,
                    policyNo: _policyNo.text.trim(),
                    holderName: _holderName.text.trim(),
                    dob: _dob.text.trim(),
                    doc: _doc.text.trim(),
                    policyCodeAndTerm: PolicyRecord.mergeCodeAndTerm(
                      _policyCodeAndTerm.text,
                      '',
                    ),
                    ppt: _ppt.text.trim(),
                    mode: _mode,
                    sumAssured:
                        double.tryParse(
                          _sumAssured.text.replaceAll(',', '').trim(),
                        ) ??
                        0,
                    premium:
                        double.tryParse(
                          _premium.text.replaceAll(',', '').trim(),
                        ) ??
                        0,
                    fup: _fup.text.trim(),
                    policyStatus: effectiveStatus,
                    customTag: _customTag.text.trim(),
                    lastPaid: _lastPaid.text.trim(),
                    paymentMonths: PolicyRecord.computePaymentMonths(
                      doc: _doc.text.trim(),
                      mode: _mode,
                    ),
                  );
                  if (widget.onSubmit != null) {
                    setState(() {
                      _isSaving = true;
                      _submitError = null;
                    });
                    final err = await widget.onSubmit!(record);
                    if (!context.mounted) return;
                    if (err != null) {
                      setState(() {
                        _isSaving = false;
                        _submitError = err;
                      });
                      return;
                    }
                  }
                  if (context.mounted) Navigator.of(context).pop(record);
                },
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEdit ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
