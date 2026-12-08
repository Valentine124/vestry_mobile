import 'package:flutter/foundation.dart';

/// Stores money in the smallest NGN unit so calculations never use doubles.
@immutable
class Money {
  const Money(this.kobo);

  final int kobo;

  factory Money.parse(String value) {
    final normalized = value.trim().replaceAll(',', '');
    final match = RegExp(r'^(-?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(normalized);
    if (match == null) {
      throw FormatException('Invalid NGN amount: $value');
    }
    final whole = int.parse(match.group(2)!);
    final fraction = int.parse((match.group(3) ?? '').padRight(2, '0'));
    final amount = whole * 100 + fraction;
    return Money(match.group(1) == '-' ? -amount : amount);
  }

  String get decimalString {
    final absolute = kobo.abs();
    final sign = kobo < 0 ? '-' : '';
    return '$sign${absolute ~/ 100}.${(absolute % 100).toString().padLeft(2, '0')}';
  }

  String get formatted {
    final absolute = kobo.abs();
    final naira = (absolute ~/ 100).toString();
    final grouped = naira.replaceAllMapped(
      RegExp(r'(?<=\d)(?=(\d{3})+$)'),
      (_) => ',',
    );
    final sign = kobo < 0 ? '\u2212' : '';
    return '$sign\u20A6$grouped.${(absolute % 100).toString().padLeft(2, '0')}';
  }
}
