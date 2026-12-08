import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/network/vestry_api.dart';
import '../core/models/parish_role.dart';

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

final sessionEpochProvider = NotifierProvider<SessionEpochController, int>(
  SessionEpochController.new,
);

class SessionEpochController extends Notifier<int> {
  @override
  int build() => 0;

  void invalidate() => state++;
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(
    secureStorage: storage,
    onSessionExpired: () =>
        ref.read(sessionEpochProvider.notifier).invalidate(),
  );
});

final vestryApiProvider = Provider<VestryApi>(
  (ref) => VestryApi(ref.watch(apiClientProvider)),
);

final appSessionBootstrapProvider = Provider<AppSessionBootstrap>(
  (ref) => AppSessionBootstrap(),
);

class AppSessionBootstrap {
  AppSession? _nextSession;

  void seed(AppSession session) => _nextSession = session;

  AppSession? take() {
    final session = _nextSession;
    _nextSession = null;
    return session;
  }
}

/// Revalidates the newly-established cookie once, then avoids repeating the
/// public startup checks during the immediate route transition.
Future<AppSession> bootstrapAppSession(WidgetRef ref) async {
  AppSession session;
  try {
    final currentUser = await ref.read(vestryApiProvider).currentUser();
    session = AppSession.fromCurrentUser(currentUser);
  } on ApiException catch (error) {
    if (!error.isUnauthorized) rethrow;
    session = const AppSession(setupRequired: false);
  }
  ref.read(appSessionBootstrapProvider).seed(session);
  ref.invalidate(appSessionProvider);
  return ref.read(appSessionProvider.future);
}

final appSessionProvider = FutureProvider<AppSession>((ref) async {
  ref.watch(sessionEpochProvider);
  final bootstrapped = ref.read(appSessionBootstrapProvider).take();
  if (bootstrapped != null) return bootstrapped;
  final api = ref.watch(apiClientProvider);

  final startupResponses = await Future.wait([
    api.getJson('/health', allowUnauthenticated: true),
    api.getJson('/setup/status', allowUnauthenticated: true),
  ]);
  final health = startupResponses[0];
  if (health is! Map || health['status'] != 'ok') {
    throw const FormatException('The Vestry API health response is invalid.');
  }

  final setupResponse = startupResponses[1];
  final setupRequired =
      setupResponse is Map && setupResponse['setupRequired'] == true;
  if (setupRequired) {
    await api.clearSession();
    return const AppSession(setupRequired: true);
  }

  if (!await api.hasSession) return const AppSession(setupRequired: false);

  try {
    final currentUser = await api.getJson('/auth/me');
    return AppSession.fromCurrentUser(currentUser);
  } on ApiException catch (error) {
    if (error.isUnauthorized) return const AppSession(setupRequired: false);
    rethrow;
  }
});

final activeRoleProvider = NotifierProvider<ActiveRoleController, ParishRole?>(
  ActiveRoleController.new,
);

class ActiveRoleController extends Notifier<ParishRole?> {
  @override
  ParishRole? build() {
    final session = ref.watch(appSessionProvider).asData?.value;
    final roles = session?.roles ?? const <ParishRole>[];
    return roles.isEmpty ? null : roles.first;
  }

  void select(ParishRole role) {
    final available = ref.read(appSessionProvider).asData?.value.roles ?? [];
    if (available.contains(role)) state = role;
  }
}

class AppSession {
  const AppSession({required this.setupRequired, this.user, this.parish});

  const AppSession.setupRequired()
    : setupRequired = true,
      user = null,
      parish = null;

  final bool setupRequired;
  final ParishUser? user;
  final ParishInfo? parish;

  List<ParishRole> get roles => user?.roles ?? const <ParishRole>[];

  ParishRole? get primaryRole => roles.isEmpty ? null : roles.first;

  bool get isSignedIn => user != null;

  factory AppSession.fromCurrentUser(Object? json) {
    if (json is! Map || json['user'] is! Map || json['parish'] is! Map) {
      throw const FormatException(
        'The server returned an unexpected /auth/me response.',
      );
    }
    final user = Map<String, Object?>.from(json['user'] as Map);
    final parish = Map<String, Object?>.from(json['parish'] as Map);
    final rawRoles = user['roles'];
    if (rawRoles is! List) {
      throw const FormatException('The /auth/me response has no user roles.');
    }
    return AppSession(
      setupRequired: false,
      user: ParishUser(
        id: user['id']?.toString() ?? '',
        name: user['name']?.toString() ?? '',
        email: user['email']?.toString() ?? '',
        roles: rawRoles.map(ParishRoleParser.parse).toList(growable: false),
      ),
      parish: ParishInfo(
        id: parish['id']?.toString() ?? '',
        name: parish['name']?.toString() ?? '',
        logoUrl: parish['logoUrl']?.toString(),
        currencyCode: parish['currencyCode']?.toString() ?? 'NGN',
      ),
    );
  }
}

class ParishUser {
  const ParishUser({
    required this.id,
    required this.name,
    required this.email,
    required this.roles,
  });

  final String id;
  final String name;
  final String email;
  final List<ParishRole> roles;
}

class ParishInfo {
  const ParishInfo({
    required this.id,
    required this.name,
    required this.currencyCode,
    this.logoUrl,
  });

  final String id;
  final String name;
  final String currencyCode;
  final String? logoUrl;
}
