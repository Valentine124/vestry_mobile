import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app_state.dart';
import '../features/auth/auth_pages.dart';
import '../features/flows/flow_page.dart';
import '../features/shell/vestry_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(appSessionProvider);
  final router = GoRouter(
    initialLocation: '/launch',
    redirect: (context, state) {
      if (state.uri.scheme == 'vestry' && state.uri.host == 'app') {
        if (state.uri.path == '/accept-invitation') {
          final token = state.uri.queryParameters['token'] ?? '';
          return '/accept-invitation?token=${Uri.encodeQueryComponent(token)}';
        }
        if (state.uri.path == '/auth/callback') {
          return Uri(
            path: '/auth/callback',
            queryParameters: state.uri.queryParameters,
          ).toString();
        }
      }
      final location = state.uri.path;
      final isInvitation =
          location.startsWith('/invite/') || location == '/accept-invitation';
      final isAuthScreen = location == '/sign-in' || location == '/setup';
      final isPublic =
          location == '/launch' ||
          location == '/sign-in' ||
          location == '/setup' ||
          location == '/session-expired' ||
          location == '/auth/callback' ||
          isInvitation;

      if (!session.hasValue) {
        return location == '/launch' || isInvitation ? null : '/launch';
      }

      final appSession = session.requireValue;
      if (location == '/launch') {
        if (appSession.setupRequired) return '/setup';
        return appSession.isSignedIn ? '/app' : '/sign-in';
      }
      if (appSession.setupRequired &&
          location != '/setup' &&
          !location.startsWith('/invite/') &&
          location != '/accept-invitation') {
        return '/setup';
      }
      if (location == '/setup' && !appSession.setupRequired) {
        return appSession.isSignedIn ? '/app' : '/sign-in';
      }
      if (!appSession.isSignedIn && !isPublic) return '/sign-in';
      if (appSession.isSignedIn && isAuthScreen) return '/app';
      return null;
    },
    routes: [
      GoRoute(
        path: '/launch',
        builder: (context, state) => const AppLaunchPage(),
      ),
      GoRoute(path: '/app', builder: (context, state) => const VestryShell()),
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const SignInPage(),
      ),
      GoRoute(
        path: '/session-expired',
        builder: (context, state) => const SessionExpiredPage(),
      ),
      GoRoute(
        path: '/auth/callback',
        builder: (context, state) => const OAuthCallbackPage(),
      ),
      GoRoute(
        path: '/setup',
        builder: (context, state) => const ParishSetupPage(),
      ),
      GoRoute(
        path: '/invite/:token',
        builder: (context, state) =>
            InvitationPage(token: state.pathParameters['token']!),
      ),
      GoRoute(
        path: '/accept-invitation',
        builder: (context, state) =>
            InvitationPage(token: state.uri.queryParameters['token'] ?? ''),
      ),
      GoRoute(
        path: '/flow',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is Map<String, Object?>) {
            return FlowPage(
              title: extra['title'] as String? ?? 'Parish details',
              resultDate: extra['date'] as DateTime?,
              resultFormat: extra['format'] as String?,
              resultType: extra['type'] as String?,
            );
          }
          return FlowPage(title: extra as String? ?? 'Parish details');
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
