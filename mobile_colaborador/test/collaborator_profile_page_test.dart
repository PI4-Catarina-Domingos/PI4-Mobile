import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/core/theme.dart';
import 'package:mobile_colaborador/features/auth/auth_session.dart';
import 'package:mobile_colaborador/features/auth/collaborator_profile_page.dart';

const initialUser = AuthIdentity(
  id: 'collaborator-id',
  displayName: 'Marta Costa',
  role: AccountRole.collaborator,
  clinicId: null,
  canCreateOrders: false,
  canCreateWorks: false,
);

const liveSession = AuthSession(
  user: initialUser,
  token: 'm_test-token',
  expiresAt: null,
  isDemo: false,
);

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.isDemo = false,
    this.nextUser = initialUser,
    this.refreshError,
  });

  @override
  final bool isDemo;

  AuthIdentity nextUser;
  AuthException? refreshError;
  Completer<AuthIdentity>? refreshCompleter;
  int refreshCount = 0;
  int logoutCount = 0;

  @override
  Future<AuthSession> login(String email, String password) async => liveSession;

  @override
  Future<AuthIdentity> refreshSession(AuthSession session) {
    refreshCount++;
    final error = refreshError;
    if (error != null) return Future<AuthIdentity>.error(error);
    final completer = refreshCompleter;
    return completer?.future ?? Future.value(nextUser);
  }

  @override
  Future<void> logout(AuthSession session) async {
    logoutCount++;
  }

  @override
  void dispose() {}
}

Widget profileApp(FakeAuthRepository repository, {AuthSession? session}) =>
    MaterialApp(
      theme: atelierTheme(),
      home: Scaffold(
        body: CollaboratorProfilePage(
          session: session ?? liveSession,
          authRepository: repository,
          onSessionUpdated: (_) {},
          onLogout: () => repository.logout(session ?? liveSession),
        ),
      ),
    );

void main() {
  testWidgets('refreshes profile periodically and applies changed identity', (
    tester,
  ) async {
    final repository = FakeAuthRepository(
      nextUser: const AuthIdentity(
        id: 'collaborator-id',
        displayName: 'Marta Costa Silva',
        role: AccountRole.collaborator,
        clinicId: null,
        canCreateOrders: false,
        canCreateWorks: true,
      ),
    );

    await tester.pumpWidget(profileApp(repository));
    await tester.pump();
    await tester.pump();
    expect(repository.refreshCount, 1);
    expect(find.text('Marta Costa Silva'), findsOneWidget);

    await tester.pump(CollaboratorProfilePage.refreshInterval);
    await tester.pump();
    await tester.pump();
    expect(repository.refreshCount, 2);
    expect(find.text('Criar trabalhos'), findsOneWidget);
    expect(find.text('Permitido'), findsOneWidget);
  });

  testWidgets('pauses polling in background and cancels it on dispose', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(profileApp(repository));
    await tester.pump();
    await tester.pump();
    expect(repository.refreshCount, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump(const Duration(minutes: 3));
    expect(repository.refreshCount, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(repository.refreshCount, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 3));
    expect(repository.refreshCount, 2);
  });

  testWidgets('shows refresh errors while retaining the last known identity', (
    tester,
  ) async {
    final repository = FakeAuthRepository(
      refreshError: const AuthException(
        'A API demorou demasiado tempo a responder. Tente novamente.',
        code: 'REQUEST_TIMEOUT',
      ),
    );

    await tester.pumpWidget(profileApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('Marta Costa'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Atualização indisponível'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Atualização indisponível'), findsOneWidget);
    expect(
      find.text('A API demorou demasiado tempo a responder. Tente novamente.'),
      findsOneWidget,
    );
  });

  testWidgets('ends the local session after the API rejects an expired token', (
    tester,
  ) async {
    final repository = FakeAuthRepository(
      refreshError: const AuthException(
        'A sessão expirou ou foi revogada. Inicie sessão novamente.',
        code: 'UNAUTHENTICATED',
      ),
    );

    await tester.pumpWidget(profileApp(repository));
    await tester.pumpAndSettle();

    expect(repository.logoutCount, 1);
  });

  testWidgets('does not start a polling timer for the demo session', (
    tester,
  ) async {
    const demoSession = AuthSession(
      user: DemoAuthRepository.demoIdentity,
      token: null,
      expiresAt: null,
      isDemo: true,
    );
    final repository = FakeAuthRepository(isDemo: true);

    await tester.pumpWidget(profileApp(repository, session: demoSession));
    await tester.pump(const Duration(minutes: 5));

    expect(repository.refreshCount, 0);
    expect(find.text('Demonstração local'), findsOneWidget);
  });
}
