import 'dart:typed_data';

import 'api_client.dart';
import '../models/parish_role.dart';

/// Endpoint-level client. Payload fields that are missing from the backend
/// brief are passed through without guessing their names or response shapes.
class VestryApi {
  const VestryApi(this._client);

  final ApiClient _client;

  Future<Object?> health() =>
      _client.getJson('/health', allowUnauthenticated: true);

  Future<Object?> getSetupStatus() =>
      _client.getJson('/setup/status', allowUnauthenticated: true);

  Future<Object?> createParish({
    required String parishName,
    required String name,
    required String email,
    required String password,
  }) => _client.postJson(
    '/setup',
    allowUnauthenticated: true,
    data: {
      'parishName': parishName,
      'name': name,
      'email': email,
      'password': password,
    },
  );

  Future<Object?> signIn({required String email, required String password}) =>
      _client.postJson(
        '/auth/login',
        allowUnauthenticated: true,
        data: {'email': email, 'password': password},
      );

  Future<Object?> currentUser() => _client.getJson('/auth/me');

  Future<void> signOut() => _client.logout();

  Future<Object?> changePassword(Map<String, Object?> payload) =>
      _client.postJson('/auth/password', data: payload);

  Future<Object?> parishProfile() => _client.getJson('/parish/profile');

  Future<Object?> updateParishProfile(Map<String, Object?> payload) =>
      _client.patchJson('/parish/profile', data: payload);

  Future<Object?> uploadParishLogo({
    required Uint8List bytes,
    required String contentType,
  }) => _client.putBytes(
    '/parish/profile/logo',
    bytes: bytes,
    contentType: contentType,
  );

  Future<Object?> deleteParishLogo() => _client.delete('/parish/profile/logo');

  Future<Object?> income({
    required String from,
    required String to,
    int limit = 50,
    int offset = 0,
  }) => _client.getJson(
    '/financial/income',
    queryParameters: {'from': from, 'to': to, 'limit': limit, 'offset': offset},
  );

  Future<Object?> incomeCategories() =>
      _client.getJson('/financial/income/categories');

  Future<Object?> createIncome(Map<String, Object?> payload) =>
      _client.postJson('/financial/income', data: payload);

  Future<Object?> correctIncome(
    String incomeId,
    Map<String, Object?> payload,
  ) => _client.postJson(
    '/financial/income/${Uri.encodeComponent(incomeId)}/corrections',
    data: payload,
  );

  Future<Object?> expenses({
    required String from,
    required String to,
    int limit = 50,
    int offset = 0,
  }) => _client.getJson(
    '/financial/expenses',
    queryParameters: {'from': from, 'to': to, 'limit': limit, 'offset': offset},
  );

  Future<Object?> expenseBatches({
    required String from,
    required String to,
    int limit = 50,
    int offset = 0,
  }) => _client.getJson(
    '/financial/expense-batches',
    queryParameters: {'from': from, 'to': to, 'limit': limit, 'offset': offset},
  );

  Future<Object?> expenseBatch(String id) =>
      _client.getJson('/financial/expense-batches/${Uri.encodeComponent(id)}');

  Future<Object?> createExpenseBatch(List<Map<String, Object?>> expenses) {
    if (expenses.isEmpty || expenses.length > 100) {
      throw ArgumentError('An expense batch must contain 1–100 expenses.');
    }
    return _client.postJson(
      '/financial/expense-batches',
      data: {'expenses': expenses},
    );
  }

  Future<Object?> createSingleExpense(Map<String, Object?> payload) =>
      _client.postJson('/financial/expenses', data: payload);

  Future<Object?> deleteExpenseBatch(String id) =>
      _client.delete('/financial/expense-batches/${Uri.encodeComponent(id)}');

  Future<Object?> deleteExpense(String id) =>
      _client.delete('/financial/expenses/${Uri.encodeComponent(id)}');

  Future<Object?> decideExpenseBatch({
    required String batchId,
    required String decision,
    required ParishRole actingRole,
    required List<ParishRole> availableRoles,
  }) {
    if (decision != 'APPROVED' && decision != 'REJECTED') {
      throw ArgumentError.value(decision, 'decision');
    }
    if (actingRole != ParishRole.chairman &&
        actingRole != ParishRole.minister) {
      throw ArgumentError('Only Chairman or Minister can decide a batch.');
    }
    if (!availableRoles.contains(actingRole)) {
      throw ArgumentError(
        'The signed-in account does not hold the acting role.',
      );
    }
    final hasBothApprovalRoles =
        availableRoles.contains(ParishRole.chairman) &&
        availableRoles.contains(ParishRole.minister);
    return _client.postJson(
      '/financial/expense-batches/${Uri.encodeComponent(batchId)}/approvals',
      data: {
        'decision': decision,
        if (hasBothApprovalRoles) 'role': actingRole.name.toUpperCase(),
      },
    );
  }

  Future<Object?> markExpenseBatchPaid(String batchId) => _client.postJson(
    '/financial/expense-batches/${Uri.encodeComponent(batchId)}/paid',
  );

  Future<Object?> invitations() => _client.getJson('/invitations');

  Future<Object?> createInvitation(Map<String, Object?> payload) =>
      _client.postJson('/invitations', data: payload);

  Future<Object?> acceptInvitation(Map<String, Object?> payload) =>
      _client.postJson(
        '/invitations/accept',
        data: payload,
        allowUnauthenticated: true,
      );

  Future<Object?> parishRoles() => _client.getJson('/parish/roles');

  Future<Object?> transferRole({
    required String role,
    required Map<String, Object?> payload,
  }) => _client.postJson(
    '/parish/roles/${Uri.encodeComponent(role)}/transfer',
    data: payload,
  );

  Future<Object?> incomeExpenditureReport({
    required String from,
    required String to,
  }) => _client.getJson(
    '/reports/income-expenditure',
    queryParameters: {'from': from, 'to': to},
  );

  Future<Object?> journalReport({
    required String from,
    required String to,
    int limit = 500,
    int offset = 0,
  }) => _client.getJson(
    '/reports/journal',
    queryParameters: {'from': from, 'to': to, 'limit': limit, 'offset': offset},
  );

  Future<ApiDownload> incomeExpenditurePdf({
    required String from,
    required String to,
  }) => _client.getDownload(
    '/reports/income-expenditure.pdf',
    queryParameters: {'from': from, 'to': to},
  );

  Future<ApiDownload> journalPdf({required String from, required String to}) =>
      _client.getDownload(
        '/reports/journal.pdf',
        queryParameters: {'from': from, 'to': to},
      );

  Future<ApiDownload> courtReturn({
    required bool d1,
    required String format,
    required String sunday,
    String? financialSecretaryName,
  }) {
    final extension = format.toLowerCase().contains('docx') ? 'docx' : 'pdf';
    final path = d1
        ? '/court-returns/d1.$extension'
        : '/court-returns/d2.$extension';
    final query = <String, Object?>{'sunday': sunday};
    if (d1 && financialSecretaryName?.trim().isNotEmpty == true) {
      query['financialSecretaryName'] = financialSecretaryName!.trim();
    }
    return _client.getDownload(path, queryParameters: query);
  }
}
