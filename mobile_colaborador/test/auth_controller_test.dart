import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_colaborador/features/auth/application/auth_controller.dart';
import 'package:mobile_colaborador/features/auth/data/auth_api.dart';
import 'package:mobile_colaborador/features/auth/data/secure_session_store.dart';

import 'support/fake_auth.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 11, 18, 12);

  test(
    'login persists the opaque token and expiry, never the password',
    () async {
      final gateway = FakeAuthGateway(
        expiresAt: fixedNow.add(const Duration(minutes: 30)),
      );
      final store = MemorySessionStore();
      final controller = AuthController(
        gateway: gateway,
        store: store,
        clock: () => fixedNow,
      );

      await controller.login('student@example.test', 'not-stored');

      expect(controller.status, AuthStatus.authenticated);
      expect(store.value?.token, startsWith('m_'));
      expect(store.value?.expiresAt, fixedNow.add(const Duration(minutes: 30)));
      expect(gateway.lastToken, store.value?.token);
      controller.dispose();
    },
  );

  test('restore validates a stored session with the API', () async {
    final gateway = FakeAuthGateway();
    final store = MemorySessionStore()
      ..value = StoredSession(
        token: 'm_${'b' * 43}',
        expiresAt: fixedNow.add(const Duration(minutes: 10)),
      );
    final controller = AuthController(
      gateway: gateway,
      store: store,
      clock: () => fixedNow,
    );

    await controller.restore();

    expect(controller.status, AuthStatus.authenticated);
    expect(gateway.sessionCalls, 1);
    expect(gateway.lastToken, store.value?.token);
    controller.dispose();
  });

  test(
    'expired stored session is cleared without trusting local identity',
    () async {
      final gateway = FakeAuthGateway();
      final store = MemorySessionStore()
        ..value = StoredSession(
          token: 'm_${'c' * 43}',
          expiresAt: fixedNow.subtract(const Duration(seconds: 1)),
        );
      final controller = AuthController(
        gateway: gateway,
        store: store,
        clock: () => fixedNow,
      );

      await controller.restore();

      expect(controller.status, AuthStatus.unauthenticated);
      expect(controller.errorMessage, contains('expirou'));
      expect(store.value, isNull);
      expect(gateway.sessionCalls, 0);
      controller.dispose();
    },
  );

  test('invalid credentials and API outage have distinct messages', () async {
    final invalid = AuthController(
      gateway: FakeAuthGateway(
        failure: const AuthFailure(
          AuthFailureKind.invalidCredentials,
          'Email ou palavra-passe inválidos.',
        ),
      ),
      store: MemorySessionStore(),
      clock: () => fixedNow,
    );
    await invalid.login('student@example.test', 'wrong');
    expect(invalid.status, AuthStatus.unauthenticated);
    expect(invalid.errorMessage, contains('inválidos'));
    invalid.dispose();

    final unavailable = AuthController(
      gateway: FakeAuthGateway(
        failure: const AuthFailure(
          AuthFailureKind.unavailable,
          'Não foi possível contactar a API.',
        ),
      ),
      store: MemorySessionStore(),
      clock: () => fixedNow,
    );
    await unavailable.login('student@example.test', 'password');
    expect(unavailable.status, AuthStatus.unauthenticated);
    expect(unavailable.errorMessage, contains('contactar'));
    unavailable.dispose();
  });

  test('logout revokes the server session and clears secure storage', () async {
    final gateway = FakeAuthGateway(
      expiresAt: fixedNow.add(const Duration(minutes: 30)),
    );
    final store = MemorySessionStore();
    final controller = AuthController(
      gateway: gateway,
      store: store,
      clock: () => fixedNow,
    );
    await controller.login('student@example.test', 'password');

    await controller.logout();

    expect(gateway.logoutCalls, 1);
    expect(store.value, isNull);
    expect(controller.status, AuthStatus.unauthenticated);
    controller.dispose();
  });

  test(
    'profile identity is supplied by the API, not selected in the UI',
    () async {
      final gateway = FakeAuthGateway(role: 'CLINIC');
      final controller = AuthController(
        gateway: gateway,
        store: MemorySessionStore(),
        clock: () => fixedNow,
      );

      await controller.login('clinic@example.test', 'password');

      expect(controller.user?.role, 'CLINIC');
      expect(controller.user?.clinicId, isNotNull);
      controller.dispose();
    },
  );
}
