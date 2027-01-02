import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:intl/intl.dart';

import '../models/policy_record.dart';

class ImportMappingDialog extends StatefulWidget {
  final List<String> uploadedHeaders;
  final List<List<String>> uploadedRows;

  const ImportMappingDialog({
    super.key,
    required this.uploadedHeaders,
    required this.uploadedRows,
  });

  static Future<List<PolicyRecord>?> pickAndMap(BuildContext context) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'xls', 'csv'],
    );
    if (files.isEmpty) return null;

    final file = files.first;
    final bytes = kIsWeb
        ? await file.xFile.readAsBytes()
        : (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null) return null;

    final ext = (file.extension ?? '').toLowerCase();
    List<String> headers = [];
    List<List<String>> rows = [];

    if (ext == 'csv') {
      final decoded = csv.decode(utf8.decode(bytes, allowMalformed: true));
      if (decoded.isNotEmpty) {
        headers = decoded.first.map((e) => e.toString().trim()).toList();
        rows = decoded
            .skip(1)
            .map((r) => r.map((e) => e.toString().trim()).toList())
            .toList();
      }
    } else {
      final excel = Excel.decodeBytes(bytes);
      if (excel.tables.isNotEmpty) {
        final sheet = excel.tables.values.first;
        if (sheet.rows.isNotEmpty) {
          headers = sheet.rows.first
              .map((c) => c?.value?.toString().trim() ?? '')
              .toList();
          rows = sheet.rows
              .skip(1)
              .map(
                (r) => r.map((c) => c?.value?.toString().trim() ?? '').toList(),
              )
              .where((r) => r.any((cell) => cell.isNotEmpty))
              .toList();
        }
      }
    }

    if (headers.isEmpty || !context.mounted) return null;

    return showDialog<List<PolicyRecord>>(
      context: context,
      builder: (_) =>
          ImportMappingDialog(uploadedHeaders: headers, uploadedRows: rows),
    );
  }

  @override
  State<ImportMappingDialog> createState() => _ImportMappingDialogState();
}

class _ImportMappingDialogState extends State<ImportMappingDialog> {
  // Maps app field index (0..13) -> uploaded column index (or -1 for unmapped)
  late final List<int> _mapping;

  static const _aliases = <int, List<String>>{
    0: ['policy number', 'policy no', 'policy_no', 'policyno'],
    1: [
      'policyholder name',
      'name of the policy holder',
      'holder name',
      'name',
    ],
    2: ['date of birth', 'dob'],
    3: ['doc', 'date of commencement', 'commencement date'],
    4: ['policy code & term', 'plan code', 'plan', 'plan (t)', 't'],
    5: ['ppt', 'premium paying term'],
    6: ['mode', 'payment mode', 'premium mode'],
    7: ['sum assured', 'sa', 'sum_assured'],
    8: ['premium', 'premium amount', 'amount due'],
    9: ['fup', 'due date', 'due date(fup)', 'next due date'],
    10: ['policy status', 'status'],
    11: ['custom tag', 'tag', 'group tag'],
    12: ['last paid', 'last paid date'],
    13: ['payment months', 'eligible months', 'payment month'],
  };

  int _legacyTermCol = -1;

  @override
  void initState() {
    super.initState();
    _mapping = List.generate(PolicyRecord.sheetHeaders.length, (appIdx) {
      final candidates = _aliases[appIdx] ?? [];
      for (var colIdx = 0; colIdx < widget.uploadedHeaders.length; colIdx++) {
        final norm = widget.uploadedHeaders[colIdx].trim().toLowerCase();
        if (candidates.contains(norm) ||
            norm == PolicyRecord.sheetHeaders[appIdx].toLowerCase()) {
          return colIdx;
        }
      }
      return -1;
    });
    for (var colIdx = 0; colIdx < widget.uploadedHeaders.length; colIdx++) {
      final norm = widget.uploadedHeaders[colIdx].trim().toLowerCase();
      if (norm == 'policy term' || norm == 'term') {
        _legacyTermCol = colIdx;
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Review Column Mapping (${widget.uploadedRows.length} rows)'),
      content: SizedBox(
        width: 520,
        height: 420,
        child: ListView.separated(
          itemCount: PolicyRecord.sheetHeaders.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, appIdx) {
            return Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    PolicyRecord.sheetHeaders[appIdx],
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.arrow_forward, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<int>(
                    initialValue: _mapping[appIdx],
                    isDense: true,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: -1,
                        child: Text('— Skip —'),
                      ),
                      for (var i = 0; i < widget.uploadedHeaders.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            widget.uploadedHeaders[i].isEmpty
                                ? 'Column ${i + 1}'
                                : widget.uploadedHeaders[i],
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (val) =>
                        setState(() => _mapping[appIdx] = val ?? -1),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: () {
            final imported = _parseWithLegacyRules();
            Navigator.of(context).pop(imported);
          },
          icon: const Icon(Icons.upload_file),
          label: const Text('Import'),
        ),
      ],
    );
  }

  static const _dittoFields = {3, 4, 5, 6, 7, 8, 9}; // DOC..FUP
  static const _statusTerms = [
    'DEATH CLAIM APPLIED',
    'DEATH CLAIM',
    'LAPSED',
    'SURRENDERED',
    'SURRENDER',
    'MATURED',
    'PAID-UP',
    'PAID UP',
    'CANCELLED',
    'CANCELED',
    'CLOSED',
    'IN FORCE',
    'INFORCE',
  ];

  List<PolicyRecord> _parseWithLegacyRules() {
    final prev = List<String>.filled(PolicyRecord.sheetHeaders.length, '');
    String? carriedStatus;
    final parsed = <PolicyRecord>[];

    for (final rawRow in widget.uploadedRows) {
      final cells = List<String>.generate(PolicyRecord.sheetHeaders.length, (
        i,
      ) {
        final colIdx = _mapping[i];
        if (colIdx < 0 || colIdx >= rawRow.length) return '';
        return rawRow[colIdx].trim();
      });

      final policyNo = cells[0];
      final holderName = cells[1];

      // 7.8 Status-only heading row (no policyNo and no holderName)
      if (policyNo.isEmpty && holderName.isEmpty) {
        final joined = rawRow.join(' ').toUpperCase();
        for (final term in _statusTerms) {
          if (joined.contains(term)) {
            carriedStatus = term == 'INFORCE' ? 'In Force' : _titleCase(term);
            break;
          }
        }
        continue;
      }

      // 7.2 Ditto marker (,,) forward-fill for DOC..FUP only
      for (var i = 0; i < cells.length; i++) {
        if (cells[i] == ',,' && _dittoFields.contains(i)) {
          cells[i] = prev[i];
        } else if (cells[i].isNotEmpty && _dittoFields.contains(i)) {
          prev[i] = cells[i];
        }
      }

      // Merge legacy Policy Term column if present and not already hyphenated
      if (_legacyTermCol >= 0 && _legacyTermCol < rawRow.length) {
        final termVal = rawRow[_legacyTermCol].trim();
        if (termVal.isNotEmpty && !cells[4].contains('-')) {
          cells[4] = PolicyRecord.mergeCodeAndTerm(cells[4], termVal);
        }
      }

      // 7.3 Date interpretation
      cells[2] = _parseLegacyDate(cells[2], isFup: false); // DOB
      cells[3] = _parseLegacyDate(cells[3], isFup: false); // DOC
      cells[9] = _parseLegacyDate(cells[9], isFup: true); // FUP

      // 7.5 Follow-up placeholder vs 7.8 carried status
      if (cells[10].isEmpty) {
        if (policyNo.isEmpty && holderName.isNotEmpty) {
          cells[10] = 'Follow-up';
        } else if (carriedStatus != null) {
          cells[10] = carriedStatus;
        }
      }

      parsed.add(PolicyRecord.fromSheetRow(cells));
    }

    // 7.7 Group repeated policy numbers
    final grouped = <String, PolicyRecord>{};
    final result = <PolicyRecord>[];
    for (final r in parsed) {
      if (r.policyNo.isEmpty) {
        result.add(r);
        continue;
      }
      final existing = grouped[r.policyNo];
      if (existing == null) {
        grouped[r.policyNo] = r;
      } else {
        grouped[r.policyNo] = existing.copyWith(
          holderName: existing.holderName == r.holderName
              ? existing.holderName
              : '${existing.holderName}, ${r.holderName}',
          premium: r.premium > 0 ? r.premium : existing.premium,
          sumAssured: r.sumAssured > 0 ? r.sumAssured : existing.sumAssured,
          fup: r.fup.isNotEmpty ? r.fup : existing.fup,
          policyStatus: r.policyStatus.isNotEmpty
              ? r.policyStatus
              : existing.policyStatus,
        );
      }
    }
    result.addAll(grouped.values);
    return result;
  }

  static String _parseLegacyDate(String raw, {required bool isFup}) {
    if (raw.isEmpty) return '';
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (isFup) {
      int? month;
      int? year;
      if (digits.length == 5) {
        month = int.tryParse(digits.substring(0, 1));
        year = int.tryParse(digits.substring(1));
      } else if (digits.length == 6) {
        month = int.tryParse(digits.substring(0, 2));
        year = int.tryParse(digits.substring(2));
      }
      if (month != null &&
          year != null &&
          month >= 1 &&
          month <= 12 &&
          year >= 1900 &&
          year <= 2200) {
        return DateFormat('dd-MMM-yyyy').format(DateTime(year, month, 1));
      }
    } else {
      final m = RegExp(r'(\d{1,2}[-/]\d{1,2}[-/]\d{4})').firstMatch(raw);
      if (m != null) return m.group(1)!.replaceAll('/', '-');
      if (digits.length == 8) {
        final d = digits.substring(0, 2);
        final mo = digits.substring(2, 4);
        final y = digits.substring(4, 8);
        return '$d-$mo-$y';
      }
    }
    return raw;
  }

  static String _titleCase(String s) => s
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}
