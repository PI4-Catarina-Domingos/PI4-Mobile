import 'dart:async';

import '../../core/sync_view.dart';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'auth_session.dart';

class CollaboratorProfilePage extends StatefulWidget {
  const CollaboratorProfilePage({
    super.key,
    required this.session,
    required this.authRepository,
    required this.onSessionUpdated,
    required this.onLogout,
    this.onReview,
    this.onSessionRejected,
  });

  static const refreshInterval = Duration(minutes: 2);

  final AuthSession session;
  final AuthRepository authRepository;
  final ValueChanged<AuthSession> onSessionUpdated;
  final Future<void> Function() onLogout;
  final ValueChanged<String>? onReview;
  final ValueChanged<String>? onSessionRejected;

  @override
  State<CollaboratorProfilePage> createState() =>
      _CollaboratorProfilePageState();
}

class _CollaboratorProfilePageState extends State<CollaboratorProfilePage>
    with WidgetsBindingObserver {
  late AuthIdentity _identity;
  Timer? _timer;
  AuthException? _refreshError;
  DateTime? _lastUpdated;
  bool _isRefreshing = false;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    _identity = widget.session.user;
    WidgetsBinding.instance.addObserver(this);
    _isForeground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (!widget.session.isDemo && _isForeground) {
      _startTimer();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refresh());
      });
    }
  }

  @override
  void didUpdateWidget(covariant CollaboratorProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.user != widget.session.user) {
      _identity = widget.session.user;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground && !widget.session.isDemo) {
      _startTimer();
      unawaited(_refresh());
    } else {
      _stopTimer();
    }
  }

  void _startTimer() {
    _stopTimer();
    if (!_isForeground || widget.session.isDemo || !mounted) return;
    _timer = Timer.periodic(
      CollaboratorProfilePage.refreshInterval,
      (_) => unawaited(_refresh()),
    );
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _refresh() async {
    if (!mounted || !_isForeground || widget.session.isDemo || _isRefreshing) {
      return;
    }
    setState(() => _isRefreshing = true);
    try {
      final refreshed = await widget.authRepository.refreshSession(
        widget.session,
      );
      if (!mounted) return;
      if (refreshed.role != AccountRole.collaborator ||
          refreshed.id != widget.session.user.id) {
        setState(() {
          _refreshError = const AuthException(
            'O perfil desta conta foi alterado. A sessão será terminada.',
            code: 'ROLE_CHANGED',
          );
        });
        _rejectSession(_refreshError!.message);
        return;
      }

      final changed = refreshed != _identity;
      setState(() {
        if (changed) _identity = refreshed;
        _refreshError = null;
        _lastUpdated = DateTime.now();
      });
      if (changed) {
        widget.onSessionUpdated(widget.session.copyWithUser(refreshed));
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _refreshError = error);
      if (error.code == 'UNAUTHENTICATED' || error.code == 'FORBIDDEN') {
        _rejectSession(error.message);
      }
    } on Object {
      if (!mounted) return;
      setState(() {
        _refreshError = const AuthException(
          'Não foi possível atualizar os dados do perfil.',
          code: 'PROFILE_REFRESH_FAILED',
        );
      });
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  void _rejectSession(String message) {
    final rejected = widget.onSessionRejected;
    if (rejected == null) {
      unawaited(widget.onLogout());
    } else {
      rejected(message);
    }
  }

  String _updatedLabel(BuildContext context) {
    final value = _lastUpdated;
    if (value == null) return 'Dados recebidos no início da sessão';
    return 'Atualizado às ${TimeOfDay.fromDateTime(value).format(context)}';
  }

  @override
  Widget build(BuildContext context) {
    final hasProfileName = _identity.displayName.trim().isNotEmpty;
    return RefreshIndicator(
      onRefresh: _refresh,
      color: gold,
      child: PageBody(
        children: [
          const Eyebrow('CONTA / COLABORADOR'),
          const SizedBox(height: 22),
          Center(
            child: CircleAvatar(
              radius: 36,
              backgroundColor: gold,
              child: Text(
                _identity.initials,
                style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              hasProfileName ? _identity.displayName : 'Perfil indisponível',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          ),
          Center(
            child: Text(
              widget.session.isDemo
                  ? 'Técnica de prótese'
                  : _identity.role.label,
              style: const TextStyle(color: muted),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: StatusBadge(
              widget.session.isDemo ? 'Demonstração local' : 'Sessão ativa',
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              widget.session.isDemo
                  ? 'Dados locais de demonstração'
                  : _updatedLabel(context),
              style: const TextStyle(fontSize: 12, color: muted),
            ),
          ),
          if (_isRefreshing) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2),
          ],
          const SizedBox(height: 24),
          if (!hasProfileName)
            const Panel(
              title: 'Sem dados de perfil',
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('A API não devolveu um nome para esta conta.'),
              ),
            )
          else if (!widget.session.isDemo) ...[
            Panel(
              title: 'Dados da sessão',
              child: Column(
                children: [
                  SurfaceTile(
                    leading: const Icon(Icons.badge_outlined, color: gold),
                    title: const Text('Identificador da conta'),
                    subtitle: SelectableText(_identity.id),
                  ),
                  if (_identity.email.isNotEmpty)
                    SurfaceTile(
                      leading: const Icon(Icons.email_outlined, color: gold),
                      title: const Text('Email'),
                      subtitle: SelectableText(_identity.email),
                    ),
                  if (_identity.clinicId != null)
                    SurfaceTile(
                      leading: const Icon(Icons.local_hospital_outlined),
                      title: const Text('Clínica associada'),
                      subtitle: SelectableText(_identity.clinicId!),
                    ),
                ],
              ),
            ),
            Panel(
              title: 'Permissões informativas',
              child: Column(
                children: [
                  SurfaceTile(
                    leading: Icon(
                      _identity.canCreateOrders
                          ? Icons.check_circle_outline
                          : Icons.remove_circle_outline,
                      color: _identity.canCreateOrders ? gold : muted,
                    ),
                    title: const Text('Criar encomendas'),
                    subtitle: Text(
                      _identity.canCreateOrders ? 'Permitido' : 'Não permitido',
                    ),
                  ),
                  SurfaceTile(
                    leading: Icon(
                      _identity.canCreateWorks
                          ? Icons.check_circle_outline
                          : Icons.remove_circle_outline,
                      color: _identity.canCreateWorks ? gold : muted,
                    ),
                    title: const Text('Criar trabalhos'),
                    subtitle: Text(
                      _identity.canCreateWorks ? 'Permitido' : 'Não permitido',
                    ),
                  ),
                ],
              ),
            ),
            const Panel(
              title: 'Privacidade e dados',
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Informação provisória: esta funcionalidade está em validação isolada e não constitui uma política de privacidade aprovada. Não define fundamento jurídico, prazos de conservação ou responsáveis. Utilize apenas dados sintéticos até essas regras serem aprovadas.',
                ),
              ),
            ),
          ] else
            const Panel(
              title: 'Perfil de colaborador',
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Este perfil não permite gerir clínicas, utilizadores, permissões ou configurações globais.',
                ),
              ),
            ),
          if (_refreshError != null)
            Panel(
              title: 'Atualização indisponível',
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _refreshError!.message,
                  style: const TextStyle(color: Color(0xffa9433d)),
                ),
              ),
            ),
          SyncView(settings: true, onReview: widget.onReview),
          OutlinedButton.icon(
            onPressed: () => unawaited(widget.onLogout()),
            icon: const Icon(Icons.logout),
            label: const Text('Terminar sessão'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stopTimer();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
