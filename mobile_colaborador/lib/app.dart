import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'data/demo_data.dart';
import 'features/auth/api_auth_repository.dart';
import 'features/auth/auth_session.dart';
import 'features/auth/login_page.dart';
import 'features/production/work.dart';
import 'features/workspace/workspace.dart';

class CollaboratorApp extends StatefulWidget {
  const CollaboratorApp({
    super.key,
    this.authRepository,
    this.apiBaseUrl = const String.fromEnvironment('PI4_API_BASE_URL'),
  });

  final AuthRepository? authRepository;
  final String apiBaseUrl;

  @override
  State<CollaboratorApp> createState() => _CollaboratorAppState();
}

class _CollaboratorAppState extends State<CollaboratorApp> {
  late final AuthRepository _authRepository;
  late final bool _ownsRepository;
  AuthSession? _session;
  List<Work> works = const [];

  @override
  void initState() {
    super.initState();
    final injected = widget.authRepository;
    _ownsRepository = injected == null;
    if (injected != null) {
      _authRepository = injected;
      if (injected.isDemo) works = createDemoWorks();
    } else if (widget.apiBaseUrl.trim().isEmpty) {
      _authRepository = const UnavailableAuthRepository(
        AuthException(
          'A API PI4 não está configurada. Defina PI4_API_BASE_URL para iniciar sessão.',
          code: 'API_NOT_CONFIGURED',
        ),
      );
    } else {
      try {
        _authRepository = ApiAuthRepository(baseUrl: widget.apiBaseUrl);
      } on ArgumentError {
        _authRepository = const UnavailableAuthRepository(
          AuthException(
            'O endereço configurado para a API PI4 é inválido. Use HTTPS; HTTP só é aceite para hosts locais em debug.',
            code: 'INVALID_API_URL',
          ),
        );
      }
    }
  }

  Future<void> _login(String email, String password) async {
    final nextSession = await _authRepository.login(email, password);
    if (nextSession.user.role != AccountRole.collaborator) {
      try {
        await _authRepository.logout(nextSession);
      } on Object {
        // A rejeição local do perfil tem prioridade sobre erros ao revogar.
      }
      throw const AuthException(
        'Esta aplicação móvel está disponível para contas de Colaborador.',
        code: 'ROLE_NOT_ALLOWED',
      );
    }
    if (!mounted) return;
    setState(() => _session = nextSession);
  }

  void _updateSession(AuthSession nextSession) {
    if (!mounted || _session == null) return;
    setState(() => _session = nextSession);
  }

  Future<void> _logout() async {
    final current = _session;
    if (current == null) return;
    setState(() => _session = null);
    try {
      await _authRepository.logout(current);
    } on Object {
      // A sessão local termina mesmo se a API não estiver acessível.
    }
  }

  @override
  void dispose() {
    if (_ownsRepository) _authRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Atelier · Colaborador',
    theme: atelierTheme(),
    home: _session != null
        ? Workspace(
            works: works,
            session: _session!,
            authRepository: _authRepository,
            onSessionUpdated: _updateSession,
            onLogout: _logout,
          )
        : LoginPage(onLogin: _login, demoMode: _authRepository.isDemo),
  );
}
