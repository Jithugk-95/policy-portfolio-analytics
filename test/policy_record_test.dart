import 'package:flutter_test/flutter_test.dart';
import 'package:policy_portfolio_dashboard/models/policy_record.dart';

void main() {
  group('PolicyRecord.computePaymentMonths', () {
    test('Yearly: 20/07/2020 -> Jul', () {
      expect(
        PolicyRecord.computePaymentMonths(doc: '20/07/2020', mode: 'Yearly'),
        'Jul',
      );
      expect(
        PolicyRecord.computePaymentMonths(doc: '20/07/2020', mode: 'Annual'),
        'Jul',
      );
    });

    test('Half-Yearly: 24/01/2023 -> Jan, Jul and 02/03/2022 -> Mar, Sep', () {
      expect(
        PolicyRecord.computePaymentMonths(
          doc: '24/01/2023',
          mode: 'Half-Yearly',
        ),
        'Jan, Jul',
      );
      expect(
        PolicyRecord.computePaymentMonths(
          doc: '02/03/2022',
          mode: 'semi-annual',
        ),
        'Mar, Sep',
      );
    });

    test('Quarterly: March -> Mar, Jun, Sep, Dec', () {
      expect(
        PolicyRecord.computePaymentMonths(
          doc: '15-03-2021',
          mode: 'Quarterly',
        ),
        'Mar, Jun, Sep, Dec',
      );
    });

    test('Monthly: returns all 12 keys Jan..Dec', () {
      expect(
        PolicyRecord.computePaymentMonths(doc: '10/05/2022', mode: 'Monthly'),
        'Jan, Feb, Mar, Apr, May, Jun, Jul, Aug, Sep, Oct, Nov, Dec',
      );
    });

    test('Single: DOC month only', () {
      expect(
        PolicyRecord.computePaymentMonths(doc: '05-11-2020', mode: 'Single'),
        'Nov',
      );
    });

    test('Invalid DOC, blank mode, or unknown mode -> empty string', () {
      expect(
        PolicyRecord.computePaymentMonths(doc: '', mode: 'Yearly'),
        '',
      );
      expect(
        PolicyRecord.computePaymentMonths(doc: 'invalid', mode: 'Yearly'),
        '',
      );
      expect(
        PolicyRecord.computePaymentMonths(doc: '01-01-2020', mode: ''),
        '',
      );
      expect(
        PolicyRecord.computePaymentMonths(doc: '01-01-2020', mode: 'Weekly'),
        '',
      );
    });
  });

  group('PolicyRecord merged Policy Code & Term & serialization', () {
    test('mergeCodeAndTerm and split getters work', () {
      expect(PolicyRecord.mergeCodeAndTerm('868', '20'), '868-20');
      expect(PolicyRecord.validateCodeAndTerm('868-20'), isNull);
      expect(PolicyRecord.validateCodeAndTerm('868'), isNotNull);

      const rec = PolicyRecord(
        policyNo: '123',
        holderName: 'Aarav',
        policyCodeAndTerm: '868-20',
      );
      expect(rec.planCode, '868');
      expect(rec.policyTerm, '20');
    });

    test('fromSheetRow with 13 cells computes Payment Months', () {
      final record = PolicyRecord.fromSheetRow([
        '123456',
        'Aarav',
        '01-01-1990',
        '24/01/2023',
        '914-20',
        '20',
        'Half-Yearly',
        '1000000',
        '25000',
        '01-Jul-2026',
        'In Force',
        'Family',
        '01-01-2026',
      ]);
      expect(record.policyCodeAndTerm, '914-20');
      expect(record.paymentMonths, 'Jan, Jul');
      expect(record.toSheetRow().length, 14);
    });

    test('fromSheetRow with 14 cells round-trips', () {
      final record = PolicyRecord.fromSheetRow([
        '123456',
        'Aarav',
        '01-01-1990',
        '',
        '914-20',
        '20',
        'Yearly',
        '1000000',
        '25000',
        '',
        'Lapsed',
        '',
        '',
        'Mar, Sep',
      ]);
      expect(record.paymentMonths, 'Mar, Sep');
      expect(record.toSheetRow().length, 14);
      expect(record.toSheetRow()[13], 'Mar, Sep');
    });

    test('isEligibleInMonth ignores status and checks month key', () {
      final lapsed = PolicyRecord.fromSheetRow([
        '999',
        'Rohan',
        '',
        '15/03/2021',
        '815-25',
        '25',
        'Quarterly',
        '500000',
        '10000',
        '',
        'Lapsed',
        '',
        '',
      ]);
      expect(lapsed.isEligibleInMonth('Mar'), isTrue);
      expect(lapsed.isEligibleInMonth('Jun'), isTrue);
      expect(lapsed.isEligibleInMonth('Apr'), isFalse);
    });

    test('toExportRow uses Not Allocated when policyNo is empty', () {
      const followUp = PolicyRecord(
        policyNo: '',
        holderName: 'Sneha',
        policyCodeAndTerm: '914-15',
      );
      expect(followUp.toExportRow().first, 'Not Allocated');
    });
  });
}
