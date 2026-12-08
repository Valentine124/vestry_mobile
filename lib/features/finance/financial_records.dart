import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_state.dart';
import '../../core/money.dart';

const standardIncomeCategories = <String>[
  'Plate offering',
  'Freewill offering',
  'Tithe',
  'Special thanksgiving',
  'Mid-week service',
  'Sunday School',
  'Others',
];

class IncomeCategoryOption {
  const IncomeCategoryOption({
    required this.label,
    this.key,
    this.isStandard = false,
  });

  final String label;
  final String? key;
  final bool isStandard;
}

class IncomeCategoryOptions {
  const IncomeCategoryOptions(this.items);

  final List<IncomeCategoryOption> items;

  factory IncomeCategoryOptions.fromJson(Object? json) {
    if (json is! Map || json['categories'] is! List) {
      throw const FormatException('The income categories response is invalid.');
    }
    final items = <IncomeCategoryOption>[];
    for (final value in json['categories'] as List) {
      if (value is Map) {
        if (value['key'] is! String || value['label'] is! String) {
          throw const FormatException('A standard income category is invalid.');
        }
        final label = value['label'] as String;
        items.add(
          IncomeCategoryOption(
            key: value['key'] as String,
            label: label,
            isStandard: standardIncomeCategories.contains(label),
          ),
        );
      } else if (value is String && value.trim().isNotEmpty) {
        items.add(
          IncomeCategoryOption(
            label: value.trim(),
            isStandard: standardIncomeCategories.contains(value.trim()),
          ),
        );
      } else {
        throw const FormatException('A custom income category is invalid.');
      }
    }
    final uniqueByLabel = <String, IncomeCategoryOption>{};
    for (final item in items) {
      uniqueByLabel.putIfAbsent(item.label.toLowerCase(), () => item);
    }
    for (final standard in standardIncomeCategories) {
      uniqueByLabel.putIfAbsent(
        standard.toLowerCase(),
        () => IncomeCategoryOption(label: standard, isStandard: true),
      );
    }
    return IncomeCategoryOptions(uniqueByLabel.values.toList(growable: false));
  }
}

final incomeCategoryOptionsProvider = FutureProvider<IncomeCategoryOptions>((
  ref,
) async {
  final response = await ref.read(vestryApiProvider).incomeCategories();
  return IncomeCategoryOptions.fromJson(response);
});

class IncomeRecord {
  const IncomeRecord({
    required this.id,
    required this.entryType,
    required this.occurredAt,
    required this.category,
    required this.description,
    required this.amount,
    this.correctionOfId,
  });

  final String id;
  final String entryType;
  final DateTime occurredAt;
  final String category;
  final String description;
  final Money amount;
  final String? correctionOfId;

  factory IncomeRecord.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['entryType'] is! String ||
        value['occurredAt'] is! String ||
        value['category'] is! String ||
        value['description'] is! String ||
        value['amount'] is! String) {
      throw const FormatException('The income list contains an invalid entry.');
    }
    return IncomeRecord(
      id: value['id'] as String,
      entryType: value['entryType'] as String,
      occurredAt: DateTime.parse(value['occurredAt'] as String),
      category: value['category'] as String,
      description: value['description'] as String,
      amount: Money.parse(value['amount'] as String),
      correctionOfId: value['correctionOfId']?.toString(),
    );
  }
}

class ExpenseApproval {
  const ExpenseApproval({
    required this.role,
    required this.decision,
    required this.actedAt,
    this.approverName,
  });

  final String role;
  final String decision;
  final DateTime actedAt;
  final String? approverName;

  factory ExpenseApproval.fromJson(Object? value) {
    if (value is! Map ||
        value['role'] is! String ||
        value['decision'] is! String ||
        value['actedAt'] is! String) {
      throw const FormatException(
        'The batch contains an invalid approval record.',
      );
    }
    final approver = value['approver'];
    return ExpenseApproval(
      role: value['role'] as String,
      decision: value['decision'] as String,
      actedAt: DateTime.parse(value['actedAt'] as String),
      approverName: approver is Map ? approver['name']?.toString() : null,
    );
  }
}

class ExpenseRecord {
  const ExpenseRecord({
    required this.id,
    required this.category,
    required this.description,
    required this.payee,
    required this.amount,
    required this.status,
    this.paidAt,
    this.approvals = const [],
  });

  final String id;
  final String category;
  final String description;
  final String payee;
  final Money amount;
  final String status;
  final DateTime? paidAt;
  final List<ExpenseApproval> approvals;

  factory ExpenseRecord.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['category'] is! String ||
        value['description'] is! String ||
        value['payee'] is! String ||
        value['amount'] is! String ||
        value['status'] is! String) {
      throw const FormatException('The batch contains an invalid expense.');
    }
    final approvals = value['approvals'];
    return ExpenseRecord(
      id: value['id'] as String,
      category: value['category'] as String,
      description: value['description'] as String,
      payee: value['payee'] as String,
      amount: Money.parse(value['amount'] as String),
      status: value['status'] as String,
      paidAt: value['paidAt'] is String
          ? DateTime.parse(value['paidAt'] as String)
          : null,
      approvals: approvals is List
          ? approvals.map(ExpenseApproval.fromJson).toList(growable: false)
          : const [],
    );
  }
}

class ExpenseBatch {
  const ExpenseBatch({
    required this.id,
    required this.status,
    required this.expenses,
    required this.approvals,
    this.createdAt,
  });

  final String id;
  final String status;
  final List<ExpenseRecord> expenses;
  final List<ExpenseApproval> approvals;
  final DateTime? createdAt;

  Money get total =>
      Money(expenses.fold<int>(0, (sum, item) => sum + item.amount.kobo));

  factory ExpenseBatch.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['status'] is! String ||
        value['expenses'] is! List) {
      throw const FormatException(
        'The expense batch list contains an invalid batch.',
      );
    }
    final approvals = value['approvals'];
    return ExpenseBatch(
      id: value['id'] as String,
      status: value['status'] as String,
      expenses: (value['expenses'] as List)
          .map(ExpenseRecord.fromJson)
          .toList(growable: false),
      approvals: approvals is List
          ? approvals.map(ExpenseApproval.fromJson).toList(growable: false)
          : const [],
      createdAt: value['createdAt'] is String
          ? DateTime.parse(value['createdAt'] as String)
          : null,
    );
  }
}

class PagedIncome {
  const PagedIncome({required this.entries, required this.total});
  final List<IncomeRecord> entries;
  final int total;

  factory PagedIncome.fromJson(Object? value) {
    if (value is! Map ||
        value['entries'] is! List ||
        value['page'] is! Map ||
        value['page']['total'] is! int) {
      throw const FormatException('The income list response is invalid.');
    }
    return PagedIncome(
      entries: (value['entries'] as List)
          .map(IncomeRecord.fromJson)
          .toList(growable: false),
      total: value['page']['total'] as int,
    );
  }
}

class PagedBatches {
  const PagedBatches({required this.batches, required this.total});
  final List<ExpenseBatch> batches;
  final int total;

  factory PagedBatches.fromJson(Object? value) {
    if (value is! Map ||
        value['batches'] is! List ||
        value['page'] is! Map ||
        value['page']['total'] is! int) {
      throw const FormatException(
        'The expense batch list response is invalid.',
      );
    }
    return PagedBatches(
      batches: (value['batches'] as List)
          .map(ExpenseBatch.fromJson)
          .toList(growable: false),
      total: value['page']['total'] as int,
    );
  }
}

final incomeRecordsProvider = FutureProvider.family<PagedIncome, RecordsQuery>((
  ref,
  query,
) async {
  final response = await ref
      .read(vestryApiProvider)
      .income(
        from: query.from,
        to: query.to,
        limit: query.limit,
        offset: query.offset,
      );
  return PagedIncome.fromJson(response);
});

final expenseBatchesProvider =
    FutureProvider.family<PagedBatches, RecordsQuery>((ref, query) async {
      final response = await ref
          .read(vestryApiProvider)
          .expenseBatches(
            from: query.from,
            to: query.to,
            limit: query.limit,
            offset: query.offset,
          );
      return PagedBatches.fromJson(response);
    });

class RecordsQuery {
  const RecordsQuery({
    required this.from,
    required this.to,
    this.limit = 50,
    this.offset = 0,
  });
  final String from;
  final String to;
  final int limit;
  final int offset;

  @override
  bool operator ==(Object other) =>
      other is RecordsQuery &&
      other.from == from &&
      other.to == to &&
      other.limit == limit &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(from, to, limit, offset);
}
