import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'core/mobile_store.dart';
import 'core/mobile_sync.dart';
import 'data/demo_data.dart';
import 'features/auth/api_auth_repository.dart';
import 'features/auth/auth_session.dart';
import 'features/auth/login_page.dart';
import 'features/production/work.dart';
import 'features/production/production_repository.dart';
import 'features/workspace/workspace.dart';

class CollaboratorApp extends SessionApp {
  const CollaboratorApp({
    super.key,
    super.authRepository,
    super.productionRepository,
    super.apiBaseUrl,
  });
}

typedef ClinicBuilder = Widget Function(
  ApiAuthRepository,
  AuthSession,
  Future<void> Function(),
  ValueChanged<String>,
);

class SessionApp extends StatefulWidget {
  const SessionApp({
    this.clinicBuilder,
    super.key,
    this.authRepository,
    this.productionRepository,
    this.apiBaseUrl = const String.fromEnvironment('PI4_API_BASE_URL'),
  });

  final ClinicBuilder? clinicBuilder;
  final AuthRepository? authRepository;
  final ProductionRepository? productionRepository;
  final String apiBaseUrl;

  @override
  State<SessionApp> createState() => _SessionAppState();
}

class _SessionAppState extends State<SessionApp> {
  late final AuthRepository _authRepository;
  late final bool _ownsRepository;
  AuthSession? _session;
  MobileVault? _vault;
  MobileSync? _sync;
  bool _checking = false, _retry = false;
  String? _pendingScope;
  AccountRole get _role => widget.clinicBuilder == null
      ? AccountRole.collaborator
      : AccountRole.clinic;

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
            'Configuração inválida. Verifique o ambiente e o endereço HTTPS da API com o administrador.',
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
    if (_ownsRepository && auth is ApiAuthRepository) {
      _vault = MobileVault(auth.apiClient.origin, _role);
      _checking = true;
      unawaited(_restore());
    }
  }

  Future<void> _restore() async {
    if (!_checking) {
      setState(() {
        _checking = true;
        _retry = false;
      });
    }
    Json? saved;
    try {
      saved = await _vault!.read();
      _pendingScope = saved?['scope'];
      if (saved == null || !mounted) return;
      final user = await (_authRepository as ApiAuthRepository).validateToken(
        saved['token'],
      );
      if (user.id != saved['user'] ||
          user.role != _role ||
          user.clinicId != saved['clinic']) {
        await _vault!.erase(discardScope: saved['scope']);
        _sessionNotice = 'Conta alterada. Inicie sessão novamente.';
        return;
      }
      await _open(
        AuthSession(
          user: user,
          token: saved['token'],
          expiresAt: DateTime.parse(saved['expires']),
          isDemo: false,
        ),
        saved,
      );
    } on AuthException catch (e) {
      if (const {'UNAUTHENTICATED', 'FORBIDDEN'}.contains(e.code)) {
        await _vault!.erase(discardScope: saved?['scope']);
        _sessionNotice = e.message;
      } else {
        _retry = true;
      }
    } on Object {
      _retry = true;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _login(String email, String password) async {
    final session = await _authRepository.login(email, password);
    Json? saved;
    try {
      if (session.user.role != _role ||
          (_role == AccountRole.clinic && session.user.clinicId == null)) {
        throw AuthException(
          'Esta aplicação móvel está disponível para contas de ${_role.label}.',
          code: 'ROLE_NOT_ALLOWED',
        );
      }
      if (!mounted) return;
      saved = await _vault?.save(session);
      await _open(session, saved);
    } on Object {
      try {
        await _vault?.erase(discardScope: saved?['scope']);
      } on Object {
        // Still attempt revocation if the device store failed.
      }
      try {
        await _authRepository.logout(session);
      } on Object {
        /* Always reject locally. */
      }
      rethrow;
    }
  }

  Future<void> _open(AuthSession session, Json? saved) async {
    final generation = ++_sessionGeneration;
    if (saved != null) {
      final local = await MobileStore.open(saved);
      final engine = MobileSync(
        _authRepository as ApiAuthRepository,
        session,
        local,
        () => _expireSession(generation),
        (user) {
          if (user != _session?.user) {
            _updateSession(session.copyWithUser(user), generation);
          }
        },
      );
      try {
        await engine.start();
      } on Object {
        engine.dispose();
        await local.db.close();
        rethrow;
      }
      if (!mounted) {
        engine.dispose();
        await local.db.close();
        return;
      }
      _sync = engine;
    }
    if (!mounted) return;
    final remaining = session.expiresAt?.difference(DateTime.now());
    if (remaining != null && remaining <= Duration.zero) {
      _sync?.dispose();
      await _sync?.store.db.close();
      _sync = null;
      throw const AuthException(
        'A sessão expirou. Inicie sessão novamente.',
        code: 'UNAUTHENTICATED',
      );
    }
    setState(() {
      _pendingScope = null;
      _session = session;
      _sessionNotice = null;
    });
    if (!session.isDemo && remaining != null) {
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
    if (!mounted || generation != _sessionGeneration || _session == null) {
      return;
    }
    unawaited(
      _end(
        notice ?? 'A sessão expirou ou foi revogada. Inicie sessão novamente.',
      ),
    );
  }

  Future<void> _logout() => _end(null, revoke: true);

  Future<void> _end(String? notice, {bool revoke = false}) async {
    final session = _session;
    final sync = _sync;
    final generation = ++_sessionGeneration;
    _expiryTimer?.cancel();
    setState(() {
      _session = null;
      _sync = null;
      _retry = false;
      _checking = _vault != null;
      _sessionNotice = notice;
    });
    sync?.dispose();
    try {
      // Recovery can be cancelled before the database has ever been opened.
      await Future.wait([
        if (_vault != null) _vault!.erase(discardScope: _pendingScope),
        if (sync != null) sync.store.destroy(),
        if (_vault != null && _role == AccountRole.collaborator)
          FilePicker.clearTemporaryFiles(),
      ]);
      _pendingScope = null;
    } on Object {
      _sessionNotice =
          'Não foi possível limpar o armazenamento local. Verifique a sessão.';
    } finally {
      if (mounted && generation == _sessionGeneration) {
        setState(() => _checking = false);
      }
    }
    if (revoke && session != null) {
      try {
        await _authRepository.logout(session);
      } on Object {
        if (mounted && generation == _sessionGeneration) {
          setState(
            () => _sessionNotice =
                'Sessão encerrada. Revogação no servidor por confirmar.',
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _sync?.dispose();
    if (_sync != null) unawaited(_sync!.store.db.close());
    if (_ownsRepository) _authRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = _sessionGeneration;
    final Widget page;
    if (_checking) {
      page = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (_retry) {
      page = Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Não foi possível validar a sessão. Verifique a ligação.',
                  ),
                  FilledButton(
                    onPressed: _restore,
                    child: const Text('Tentar novamente'),
                  ),
                  TextButton(
                    onPressed: () => _end(null),
                    child: const Text('Esquecer sessão'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (_session == null) {
      page = LoginPage(
        key: ValueKey(_sessionNotice),
        onLogin: _login,
        demoMode: _authRepository.isDemo,
        clinic: _role == AccountRole.clinic,
        sessionNotice: _sessionNotice,
      );
    } else {
      final child =
          widget.clinicBuilder?.call(
            _authRepository as ApiAuthRepository,
            _session!,
            _logout,
            (notice) => _expireSession(generation, notice),
          ) ??
          Workspace(
            key: ValueKey(generation),
            works: works,
            session: _session!,
            authRepository: _authRepository,
            productionRepository: _productionRepository,
            onSessionUpdated: (s) => _updateSession(s, generation),
            onSessionRejected: (notice) => _expireSession(generation, notice),
            onLogout: _logout,
          );
      page = _sync == null ? child : SyncScope(sync: _sync!, child: child);
    }
    return MaterialApp(
      key: ValueKey(_session == null ? 0 : generation),
      debugShowCheckedModeBanner: false,
      title: 'Catarina Domingos — ${_role.label}',
      theme: atelierTheme(),
      home: page,
    );
  }
}
