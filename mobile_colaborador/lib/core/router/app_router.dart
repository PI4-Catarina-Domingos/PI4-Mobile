import 'dart:async';

import 'package:go_router/go_router.dart';

import '../../data/demo_data.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/session_pages.dart';
import '../../features/workspace/workspace.dart';

GoRouter createAppRouter(AuthController auth) {
  final demoWorks = createDemoWorks();
  return GoRouter(
    initialLocation: '/restore',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.matchedLocation;
      if (auth.status == AuthStatus.restoring) {
        return path == '/restore' ? null : '/restore';
      }
      if (auth.status == AuthStatus.unavailable) {
        return path == '/unavailable' ? null : '/unavailable';
      }
      final user = auth.user;
      if (auth.status == AuthStatus.authenticated && user != null) {
        final destination = switch (user.role) {
          'ADMIN' => '/admin',
          'CLINIC' => '/clinic',
          _ => '/collaborator',
        };
        return path == destination ? null : destination;
      }
      return path == '/login' ? null : '/login';
    },
    routes: [
      GoRoute(
        path: '/restore',
        builder: (context, state) => const SessionRestoringPage(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginPage(controller: auth),
      ),
      GoRoute(
        path: '/unavailable',
        builder: (context, state) => SessionUnavailablePage(
          message: auth.errorMessage,
          onRetry: () => unawaited(auth.restore()),
          onLogout: () => unawaited(auth.logout()),
        ),
      ),
      GoRoute(
        path: '/collaborator',
        builder: (context, state) => Workspace(
          works: demoWorks,
          displayName: auth.user!.displayName,
          onLogout: () => unawaited(auth.logout()),
        ),
      ),
      GoRoute(
        path: '/clinic',
        builder: (context, state) => ProfileHomePage(
          title: 'Portal da clínica',
          subtitle: 'Acesso autenticado',
          identity: auth.user!,
          onLogout: () => unawaited(auth.logout()),
        ),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => ProfileHomePage(
          title: 'Administração',
          subtitle: 'Perfil administrador autenticado',
          identity: auth.user!,
          onLogout: () => unawaited(auth.logout()),
        ),
      ),
    ],
  );
}
