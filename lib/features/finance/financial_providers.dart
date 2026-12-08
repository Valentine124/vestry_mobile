import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_state.dart';
import '../../core/money.dart';

class ReportPeriod {
  const ReportPeriod({required this.from, required this.to});

  factory ReportPeriod.currentMonthInLagos() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 1));
    return ReportPeriod(
      from: DateTime(now.year, now.month, 1),
      to: DateTime(now.year, now.month, now.day),
    );
  }

  final DateTime from;
  final DateTime to;

  String get fromQuery => _dateOnly(from);
  String get toQuery => _dateOnly(to);
  String get label =>
      '${from.day.toString().padLeft(2, '0')}–${to.day.toString().padLeft(2, '0')} ${_month(to.month)} ${to.year}';

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _month(int month) => const [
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
  ][month - 1];

  @override
  bool operator ==(Object other) =>
      other is ReportPeriod && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

class IncomeExpenditureSummary {
  const IncomeExpenditureSummary({
    required this.income,
    required this.expenditure,
    required this.surplusOrDeficit,
    required this.incomeCategories,
    required this.expenditureCategories,
  });

  final Money income;
  final Money expenditure;
  final Money surplusOrDeficit;
  final List<ReportCategory> incomeCategories;
  final List<ReportCategory> expenditureCategories;

  factory IncomeExpenditureSummary.fromJson(Object? json) {
    if (json is! Map || json['income'] is! Map || json['expenditure'] is! Map) {
      throw const FormatException(
        'The server returned an unexpected income/expenditure report.',
      );
    }
    final income = json['income'] as Map;
    final expenditure = json['expenditure'] as Map;
    final incomeTotal = income['total'];
    final expenditureTotal = expenditure['total'];
    final surplus = json['surplusOrDeficit'];
    if (incomeTotal is! String ||
        expenditureTotal is! String ||
        surplus is! String) {
      throw const FormatException(
        'The report is missing decimal-string totals.',
      );
    }
    return IncomeExpenditureSummary(
      income: Money.parse(incomeTotal),
      expenditure: Money.parse(expenditureTotal),
      surplusOrDeficit: Money.parse(surplus),
      incomeCategories: _categories(income['categories']),
      expenditureCategories: _categories(expenditure['categories']),
    );
  }

  static List<ReportCategory> _categories(Object? json) {
    if (json is! List) {
      throw const FormatException('Report categories are invalid.');
    }
    return json
        .map((item) {
          if (item is! Map ||
              item['category'] is! String ||
              item['amount'] is! String) {
            throw const FormatException('A report category is invalid.');
          }
          return ReportCategory(
            item['category'] as String,
            Money.parse(item['amount'] as String),
          );
        })
        .toList(growable: false);
  }
}

class ReportCategory {
  const ReportCategory(this.name, this.amount);
  final String name;
  final Money amount;
}

final incomeExpenditureSummaryProvider =
    FutureProvider.family<IncomeExpenditureSummary, ReportPeriod>((
      ref,
      period,
    ) async {
      final response = await ref
          .read(vestryApiProvider)
          .incomeExpenditureReport(from: period.fromQuery, to: period.toQuery);
      return IncomeExpenditureSummary.fromJson(response);
    });

final journalReportProvider = FutureProvider.family<Object?, ReportPeriod>((
  ref,
  period,
) async {
  return ref
      .read(vestryApiProvider)
      .journalReport(from: period.fromQuery, to: period.toQuery);
});
