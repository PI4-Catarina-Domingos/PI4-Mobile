import 'dart:async';

import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'data/demo_data.dart';
import 'features/auth/api_auth_repository.dart';
import 'features/auth/auth_session.dart';
import 'features/auth/login_page.dart';
import 'features/production/work.dart';
import 'features/production/production_repository.dart';
import 'features/workspace/workspace.dart';

class CollaboratorApp extends StatefulWidget {
  const CollaboratorApp({
    super.key,
    this.authRepository,
    this.productionRepository,
    this.apiBaseUrl = const String.fromEnvironment('PI4_API_BASE_URL'),
  });

  final AuthRepository? authRepository;
  final ProductionRepository? productionRepository;
  final String apiBaseUrl;

  @override
  State<CollaboratorApp> createState() => _CollaboratorAppState();
}

class _CollaboratorAppState extends State<CollaboratorApp> {
  late final AuthRepository _authRepository;
  late final bool _ownsRepository;
  AuthSession? _session;
  Timer? _expiryTimer;
  String? _sessionNotice;
  int _sessionGeneration = 0;
  late final ProductionRepository? _productionRepository;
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
          'O endereço do serviço do laboratório não está configurado. Contacte o administrador.',
          code: 'API_NOT_CONFIGURED',
        ),
      );
    } else {
      try {
        _authRepository = ApiAuthRepository(baseUrl: widget.apiBaseUrl);
      } on ArgumentError {
        _authRepository = const UnavailableAuthRepository(
          AuthException(
            'O endereço do serviço do laboratório é inválido. Use HTTPS; HTTP só é aceite para hosts locais em debug.',
            code: 'INVALID_API_URL',
          ),
        );
      }
    }
    final auth = _authRepository;
    _productionRepository =
        widget.productionRepository ??
        (auth is ApiAuthRepository
            ? ApiProductionRepository(auth.apiClient)
            : null);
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
    final remaining = nextSession.expiresAt?.difference(DateTime.now());
    if (remaining != null && remaining <= Duration.zero) {
      throw const AuthException(
        'A sessão expirou. Inicie sessão novamente.',
        code: 'UNAUTHENTICATED',
      );
    }
    setState(() {
      _session = nextSession;
      _sessionNotice = null;
      _sessionGeneration++;
    });
    if (!nextSession.isDemo && remaining != null) {
      final generation = _sessionGeneration;
      _expiryTimer = Timer(remaining, () => _expireSession(generation));
    }
  }

  void _updateSession(AuthSession nextSession, int generation) {
    if (!mounted || _session == null || _sessionGeneration != generation) {
      return;
    }
    setState(() => _session = nextSession);
  }

  void _expireSession(int generation, [String? notice]) {
    if (!mounted || _session == null || generation != _sessionGeneration) {
      return;
    }
    _expiryTimer?.cancel();
    setState(() {
      _session = null;
      _sessionNotice =
          notice ??
          'A sessão expirou ou foi revogada. Inicie sessão novamente.';
    });
  }

  Future<void> _logout() async {
    final current = _session;
    if (current == null) return;
    _expiryTimer?.cancel();
    setState(() {
      _session = null;
      _sessionNotice = null;
    });
    try {
      await _authRepository.logout(current);
    } on Object {
      // A sessão local termina mesmo se a API não estiver acessível.
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    if (_ownsRepository) _authRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = _sessionGeneration;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Catarina Domingos — Colaborador',
      theme: atelierTheme(),
      home: _session != null
          ? Workspace(
              key: ValueKey(generation),
              works: works,
              session: _session!,
              authRepository: _authRepository,
              productionRepository: _productionRepository,
              onSessionUpdated: (session) =>
                  _updateSession(session, generation),
              onSessionRejected: (notice) => _expireSession(generation, notice),
              onLogout: _logout,
            )
          : LoginPage(
              onLogin: _login,
              demoMode: _authRepository.isDemo,
              sessionNotice: _sessionNotice,
            ),
    );
  }
}
