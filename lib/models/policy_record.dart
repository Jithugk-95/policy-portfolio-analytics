import 'package:intl/intl.dart';

class PolicyRecord {
  final int? rowIndex; // 1-based row index in Google Sheet (2+ for data rows)
  final String policyNo;
  final String holderName;
  final String dob;
  final String doc;
  final String planCode;
  final String policyTerm;
  final String ppt;
  final String mode;
  final double sumAssured;
  final double premium;
  final String fup;
  final String policyStatus;
  final String customTag;
  final String lastPaid;
  final String paymentMonths;

  const PolicyRecord({
    this.rowIndex,
    required this.policyNo,
    required this.holderName,
    this.dob = '',
    this.doc = '',
    this.planCode = '',
    this.policyTerm = '',
    this.ppt = '',
    this.mode = '',
    this.sumAssured = 0,
    this.premium = 0,
    this.fup = '',
    this.policyStatus = 'Follow-up',
    this.customTag = '',
    this.lastPaid = '',
    this.paymentMonths = '',
  });

  static const List<String> monthKeys = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  bool get isFollowUpPlaceholder =>
      holderName.trim().isNotEmpty && policyNo.trim().isEmpty;

  static const List<String> sheetHeaders = [
    'Policy Number',
    'Policyholder Name',
    'Date of Birth',
    'DOC',
    'Plan Code',
    'Policy Term',
    'PPT',
    'Mode',
    'Sum Assured',
    'Premium',
    'FUP',
    'Policy Status',
    'Custom Tag',
    'Last Paid',
    'Payment Months',
  ];

  static const List<String> exportHeaders = [
    'Policy No',
    'Name',
    'Plan (T)',
    'Mode',
    'Sum Assured',
    'Premium',
    'Due Date(FUP)',
    'PPT',
    'Status',
    'Last Paid',
  ];

  List<Object?> toExportRow() => [
    policyNo.isEmpty ? '-' : policyNo,
    holderName,
    planCode,
    mode,
    sumAssured.toStringAsFixed(0),
    premium.toStringAsFixed(0),
    fup,
    ppt,
    policyStatus,
    lastPaid,
  ];

  factory PolicyRecord.fromSheetRow(List<Object?> row, {int? rowIndex}) {
    String cell(int i) =>
        i < row.length && row[i] != null ? row[i].toString().trim() : '';

    final doc = cell(3);
    final mode = cell(7);
    final storedMonths = cell(14);
    final computed = PolicyRecord.computePaymentMonths(doc: doc, mode: mode);

    return PolicyRecord(
      rowIndex: rowIndex,
      policyNo: cell(0),
      holderName: cell(1),
      dob: cell(2),
      doc: doc,
      planCode: cell(4),
      policyTerm: cell(5),
      ppt: cell(6),
      mode: mode,
      sumAssured: _parseNum(cell(8)),
      premium: _parseNum(cell(9)),
      fup: cell(10),
      policyStatus: cell(11).isEmpty ? 'In Force' : cell(11),
      customTag: cell(12),
      lastPaid: cell(13),
      paymentMonths: computed.isNotEmpty ? computed : storedMonths,
    );
  }

  List<Object?> toSheetRow() => [
    policyNo,
    holderName,
    dob,
    doc,
    planCode,
    policyTerm,
    ppt,
    mode,
    sumAssured,
    premium,
    fup,
    policyStatus,
    customTag,
    lastPaid,
    paymentMonths,
  ];

  PolicyRecord copyWith({
    int? rowIndex,
    String? policyNo,
    String? holderName,
    String? dob,
    String? doc,
    String? planCode,
    String? policyTerm,
    String? ppt,
    String? mode,
    double? sumAssured,
    double? premium,
    String? fup,
    String? policyStatus,
    String? customTag,
    String? lastPaid,
    String? paymentMonths,
  }) {
    return PolicyRecord(
      rowIndex: rowIndex ?? this.rowIndex,
      policyNo: policyNo ?? this.policyNo,
      holderName: holderName ?? this.holderName,
      dob: dob ?? this.dob,
      doc: doc ?? this.doc,
      planCode: planCode ?? this.planCode,
      policyTerm: policyTerm ?? this.policyTerm,
      ppt: ppt ?? this.ppt,
      mode: mode ?? this.mode,
      sumAssured: sumAssured ?? this.sumAssured,
      premium: premium ?? this.premium,
      fup: fup ?? this.fup,
      policyStatus: policyStatus ?? this.policyStatus,
      customTag: customTag ?? this.customTag,
      lastPaid: lastPaid ?? this.lastPaid,
      paymentMonths: paymentMonths ?? this.paymentMonths,
    );
  }

  List<String> get paymentMonthList => paymentMonths
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  bool isEligibleInMonth(String monthKey) =>
      paymentMonthList.contains(monthKey);

  static String _normalizeMode(String mode) {
    final withoutParens = mode.replaceAll(RegExp(r'\([^)]*\)'), '');
    return withoutParens
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s_-]+'), ' ')
        .trim();
  }

  static int? _modeIntervalMonths(String mode) {
    switch (_normalizeMode(mode)) {
      case 'yearly':
      case 'annual':
      case 'annually':
        return 12;
      case 'half yearly':
      case 'halfyearly':
      case 'semi annual':
      case 'semiannual':
        return 6;
      case 'quarterly':
        return 3;
      case 'monthly':
        return 1;
      case 'single':
        return 0;
      default:
        return null;
    }
  }

  static String computePaymentMonths({
    required String doc,
    required String mode,
  }) {
    final parsedDoc = _tryParseDate(doc);
    if (parsedDoc == null) return '';

    final interval = _modeIntervalMonths(mode);
    if (interval == null) return '';

    if (interval == 1) {
      return monthKeys.join(', ');
    }
    if (interval == 12 || interval == 0) {
      return monthKeys[parsedDoc.month - 1];
    }

    final startIdx = parsedDoc.month - 1;
    final months = <String>[];
    for (var offset = 0; offset < 12; offset += interval) {
      final key = monthKeys[(startIdx + offset) % 12];
      if (!months.contains(key)) {
        months.add(key);
      }
    }
    return months.join(', ');
  }

  /// Marks this policy as paid today and advances FUP to the next due date
  /// based on payment mode (Yearly +12m, Half-Yearly +6m, Quarterly +3m, Monthly +1m).
  PolicyRecord markPaid() {
    final now = DateTime.now();
    final todayStr =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
    final monthsToAdd = _modeIntervalMonths(mode) ?? 0;

    var nextFup = fup;
    if (monthsToAdd > 0) {
      final parsed = _tryParseDate(fup);
      if (parsed != null) {
        final targetMonth = parsed.month + monthsToAdd;
        final nextDate = DateTime(parsed.year, targetMonth, parsed.day);
        nextFup = DateFormat('dd-MMM-yyyy').format(nextDate);
      }
    }

    return copyWith(
      fup: nextFup,
      lastPaid: todayStr,
      policyStatus: policyStatus == 'Follow-up' ? 'In Force' : policyStatus,
    );
  }

  static DateTime? _tryParseDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    try {
      return DateFormat('dd-MMM-yyyy').parseStrict(s);
    } catch (_) {}
    final parts = s.split(RegExp(r'[-/]'));
    if (parts.length == 3) {
      final a = int.tryParse(parts[0]);
      final b = int.tryParse(parts[1]);
      final c = int.tryParse(parts[2]);
      if (a != null && b != null && c != null) {
        if (parts[0].length == 4) return DateTime(a, b, c);
        return DateTime(c, b, a);
      }
    } else if (parts.length == 2) {
      final m = int.tryParse(parts[0]);
      final y = int.tryParse(parts[1]);
      if (m != null && y != null) return DateTime(y, m, 1);
    }
    return DateTime.tryParse(s);
  }

  Map<String, dynamic> toJson() => {
    'rowIndex': rowIndex,
    'policyNo': policyNo,
    'holderName': holderName,
    'dob': dob,
    'doc': doc,
    'planCode': planCode,
    'policyTerm': policyTerm,
    'ppt': ppt,
    'mode': mode,
    'sumAssured': sumAssured,
    'premium': premium,
    'fup': fup,
    'policyStatus': policyStatus,
    'customTag': customTag,
    'lastPaid': lastPaid,
    'paymentMonths': paymentMonths,
  };

  factory PolicyRecord.fromJson(Map<String, dynamic> json) => PolicyRecord(
    rowIndex: json['rowIndex'] as int?,
    policyNo: (json['policyNo'] ?? '') as String,
    holderName: (json['holderName'] ?? '') as String,
    dob: (json['dob'] ?? '') as String,
    doc: (json['doc'] ?? '') as String,
    planCode: (json['planCode'] ?? '') as String,
    policyTerm: (json['policyTerm'] ?? '') as String,
    ppt: (json['ppt'] ?? '') as String,
    mode: (json['mode'] ?? '') as String,
    sumAssured: (json['sumAssured'] as num?)?.toDouble() ?? 0,
    premium: (json['premium'] as num?)?.toDouble() ?? 0,
    fup: (json['fup'] ?? '') as String,
    policyStatus: (json['policyStatus'] ?? 'Follow-up') as String,
    customTag: (json['customTag'] ?? '') as String,
    lastPaid: (json['lastPaid'] ?? '') as String,
    paymentMonths: (json['paymentMonths'] ?? '') as String,
  );

  static double _parseNum(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[₹,\s]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }
}

class PortfolioSummary {
  final int totalRecords;
  final int uniquePolicies;
  final double uniqueTotalPremium;
  final int followUpRequired;
  final int dueThisOrNextMonth;
  final int pastDueMonth;
  final int missingFup;
  final Map<String, int> statusCounts;
  final Map<String, int> uniqueCountByMode;
  final Map<String, int> uniqueCountByPlan;

  const PortfolioSummary({
    required this.totalRecords,
    required this.uniquePolicies,
    required this.uniqueTotalPremium,
    required this.followUpRequired,
    required this.dueThisOrNextMonth,
    required this.pastDueMonth,
    required this.missingFup,
    required this.statusCounts,
    required this.uniqueCountByMode,
    required this.uniqueCountByPlan,
  });

  factory PortfolioSummary.fromRecords(List<PolicyRecord> records) {
    final now = DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month, 1);
    final nextMonthEnd = DateTime(now.year, now.month + 2, 0);

    final uniqueByPolicyNo = <String, PolicyRecord>{};
    int followUp = 0;

    for (final r in records) {
      if (r.isFollowUpPlaceholder) {
        followUp++;
      } else if (r.policyNo.trim().isNotEmpty) {
        uniqueByPolicyNo[r.policyNo.trim()] = r;
      }
    }

    double prem = 0;
    int dueSoon = 0;
    int pastDue = 0;
    int missingFup = 0;
    final statusMap = <String, int>{};
    final modeMap = <String, int>{};
    final planMap = <String, int>{};

    for (final r in uniqueByPolicyNo.values) {
      prem += r.premium;
      final parsedFup = PolicyRecord._tryParseDate(r.fup);
      if (parsedFup == null) {
        missingFup++;
      } else {
        final fupMonth = DateTime(parsedFup.year, parsedFup.month, 1);
        if (fupMonth.isBefore(currentMonthStart)) {
          pastDue++;
        } else if (!fupMonth.isAfter(nextMonthEnd)) {
          dueSoon++;
        }
      }

      final mode = r.mode.trim().isEmpty ? 'Other' : r.mode.trim();
      modeMap[mode] = (modeMap[mode] ?? 0) + 1;

      final plan = r.planCode.trim().isEmpty ? 'N/A' : r.planCode.trim();
      planMap[plan] = (planMap[plan] ?? 0) + 1;
    }

    for (final r in records) {
      final status = r.policyStatus.trim().isEmpty
          ? 'Unknown'
          : r.policyStatus.trim();
      statusMap[status] = (statusMap[status] ?? 0) + 1;
    }

    return PortfolioSummary(
      totalRecords: records.length,
      uniquePolicies: uniqueByPolicyNo.length,
      uniqueTotalPremium: prem,
      followUpRequired: followUp,
      dueThisOrNextMonth: dueSoon,
      pastDueMonth: pastDue,
      missingFup: missingFup,
      statusCounts: statusMap,
      uniqueCountByMode: modeMap,
      uniqueCountByPlan: planMap,
    );
  }
}
