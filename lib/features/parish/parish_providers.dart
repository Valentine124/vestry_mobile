import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_state.dart';

class ParishProfile {
  const ParishProfile({
    required this.id,
    required this.name,
    required this.currencyCode,
    this.synodName,
    this.presbyteryName,
    this.congregationName,
    this.logoUrl,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String currencyCode;
  final String? synodName;
  final String? presbyteryName;
  final String? congregationName;
  final String? logoUrl;
  final DateTime? updatedAt;

  factory ParishProfile.fromJson(Object? json) {
    if (json is! Map || json['parish'] is! Map) {
      throw const FormatException('The parish profile response is invalid.');
    }
    final parish = json['parish'] as Map;
    if (parish['id'] is! String ||
        parish['name'] is! String ||
        parish['currencyCode'] is! String) {
      throw const FormatException(
        'The parish profile is missing required fields.',
      );
    }
    return ParishProfile(
      id: parish['id'] as String,
      name: parish['name'] as String,
      currencyCode: parish['currencyCode'] as String,
      synodName: parish['synodName']?.toString(),
      presbyteryName: parish['presbyteryName']?.toString(),
      congregationName: parish['congregationName']?.toString(),
      logoUrl: parish['logoUrl']?.toString(),
      updatedAt: parish['updatedAt'] is String
          ? DateTime.parse(parish['updatedAt'] as String)
          : null,
    );
  }
}

final parishProfileProvider = FutureProvider<ParishProfile>((ref) async {
  final result = await ref.read(vestryApiProvider).parishProfile();
  return ParishProfile.fromJson(result);
});

class ParishRoleHolder {
  const ParishRoleHolder({
    required this.role,
    required this.userId,
    required this.name,
    required this.email,
    required this.assignedAt,
  });

  final String role;
  final String userId;
  final String name;
  final String email;
  final DateTime assignedAt;

  factory ParishRoleHolder.fromJson(Object? value) {
    if (value is! Map ||
        value['role'] is! String ||
        value['userId'] is! String ||
        value['name'] is! String ||
        value['email'] is! String ||
        value['assignedAt'] is! String) {
      throw const FormatException('A parish role holder is invalid.');
    }
    return ParishRoleHolder(
      role: value['role'] as String,
      userId: value['userId'] as String,
      name: value['name'] as String,
      email: value['email'] as String,
      assignedAt: DateTime.parse(value['assignedAt'] as String),
    );
  }
}

final parishRoleHoldersProvider = FutureProvider<List<ParishRoleHolder>>((
  ref,
) async {
  final response = await ref.read(vestryApiProvider).parishRoles();
  if (response is! Map || response['roles'] is! List) {
    throw const FormatException('The parish roles response is invalid.');
  }
  return (response['roles'] as List)
      .map(ParishRoleHolder.fromJson)
      .toList(growable: false);
});

class InvitationSummary {
  const InvitationSummary({
    required this.id,
    required this.email,
    required this.role,
    required this.status,
    required this.expiresAt,
  });
  final String id;
  final String email;
  final String role;
  final String status;
  final DateTime expiresAt;

  factory InvitationSummary.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! String ||
        value['email'] is! String ||
        value['role'] is! String ||
        value['status'] is! String ||
        value['expiresAt'] is! String) {
      throw const FormatException('An invitation record is invalid.');
    }
    return InvitationSummary(
      id: value['id'] as String,
      email: value['email'] as String,
      role: value['role'] as String,
      status: value['status'] as String,
      expiresAt: DateTime.parse(value['expiresAt'] as String),
    );
  }
}

final invitationsProvider = FutureProvider<List<InvitationSummary>>((
  ref,
) async {
  final result = await ref.read(vestryApiProvider).invitations();
  if (result is! Map || result['invitations'] is! List) {
    throw const FormatException('The invitations list response is invalid.');
  }
  return (result['invitations'] as List)
      .map(InvitationSummary.fromJson)
      .toList(growable: false);
});
