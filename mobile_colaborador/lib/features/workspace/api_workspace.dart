import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../auth/auth_session.dart';
import '../auth/collaborator_profile_page.dart';
import '../production/production_controller.dart';
import '../production/production_repository.dart';
import '../production/production_widgets.dart';

enum WorkspaceTab {
  home('Início', Icons.grid_view),
  works('Trabalhos', Icons.science_outlined),
  notifications('Notificações', Icons.notifications_none),
  profile('Perfil', Icons.person_outline);

  const WorkspaceTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class ApiWorkspace extends StatefulWidget {
  const ApiWorkspace({
    super.key,
    required this.session,
    required this.authRepository,
    required this.productionRepository,
    required this.onSessionUpdated,
    required this.onSessionRejected,
    required this.onLogout,
  });

  final AuthSession session;
  final AuthRepository authRepository;
  final ProductionRepository? productionRepository;
  final ValueChanged<AuthSession> onSessionUpdated;
  final ValueChanged<String> onSessionRejected;
  final Future<void> Function() onLogout;

  @override
  State<ApiWorkspace> createState() => _ApiWorkspaceState();
}

class _ApiWorkspaceState extends State<ApiWorkspace>
    with WidgetsBindingObserver {
  late final ProductionController _production;
  WorkspaceTab _tab = WorkspaceTab.home;
  Timer? _timer;
  bool _checkingDenied = false;

  @override
  void initState() {
    super.initState();
    _production = ProductionController(
      repository: widget.productionRepository,
      token: widget.session.token,
      onSessionExpired: () => widget.onSessionRejected(
        'A sessão expirou ou foi revogada. Inicie sessão novamente.',
      ),
    )..addListener(_checkDeniedSession);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_production.refresh());
    _startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      unawaited(_production.refresh());
      _startPolling();
    }
  }

  void _startPolling() {
    _timer = Timer.periodic(
      CollaboratorProfilePage.refreshInterval,
      (_) => unawaited(_production.refresh(showLoading: false)),
    );
  }

  Future<void> _checkDeniedSession() async {
    if (_production.status != ProductionStatus.accessDenied ||
        _checkingDenied) {
      return;
    }
    _checkingDenied = true;
    try {
      final identity = await widget.authRepository.refreshSession(
        widget.session,
      );
      if (!mounted) return;
      if (identity.role != AccountRole.collaborator ||
          identity.id != widget.session.user.id) {
        widget.onSessionRejected('O perfil desta sessão deixou de ter acesso.');
      }
    } on AuthException catch (error) {
      if (mounted && {'FORBIDDEN', 'UNAUTHENTICATED'}.contains(error.code)) {
        widget.onSessionRejected(error.message);
      }
    } finally {
      _checkingDenied = false;
    }
  }

  void _select(WorkspaceTab tab) {
    setState(() => _tab = tab);
    if (tab == WorkspaceTab.works) unawaited(_production.refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _production.dispose();
    super.dispose();
  }

  Widget _body() => switch (_tab) {
    WorkspaceTab.home => ListenableBuilder(
      listenable: _production,
      builder: (context, _) => PageBody(
        children: [
          Text(
            'Olá, ${widget.session.user.displayName.trim().split(RegExp(r'\s+')).first}.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          _statusCard(),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _select(WorkspaceTab.works),
            icon: const Icon(Icons.science_outlined),
            label: const Text('Ver trabalhos'),
          ),
        ],
      ),
    ),
    WorkspaceTab.works => ListenableBuilder(
      listenable: _production,
      builder: (context, _) {
        if (_production.selectedWorkId case final workId?) {
          return ProductionWorkDetailView(
            detail: _production.detail,
            loading: _production.detailLoading,
            commanding: _production.commanding,
            error: _production.detailError,
            userId: widget.session.user.id,
            onBack: _production.closeWork,
            onRetry: () => unawaited(_production.openWork(workId)),
            onCommand: _executeCommand,
          );
        }
        return RefreshIndicator(
          onRefresh: _production.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _statusCard(),
              if (_production.queues case final queues?) ...[
                const SizedBox(height: 16),
                if (!queues.isEmpty) ...[
                  _Queue(
                    title: 'Atribuídos a mim',
                    page: queues.assigned,
                    onOpen: (work) => unawaited(_production.openWork(work.id)),
                  ),
                  const SizedBox(height: 12),
                  _Queue(
                    title: 'Disponíveis',
                    page: queues.available,
                    onOpen: (work) => unawaited(_production.openWork(work.id)),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    ),
    WorkspaceTab.notifications => const PageBody(
      children: [
        Panel(
          title: 'Notificações indisponíveis',
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'O serviço de notificações ainda não está ligado à app.',
            ),
          ),
        ),
      ],
    ),
    WorkspaceTab.profile => CollaboratorProfilePage(
      session: widget.session,
      authRepository: widget.authRepository,
      onSessionUpdated: widget.onSessionUpdated,
      onSessionRejected: widget.onSessionRejected,
      onLogout: widget.onLogout,
    ),
  };

  Widget _statusCard() => ProductionStatusCard(
    status: _production.status,
    loadingQueues:
        _production.status == ProductionStatus.available &&
        _production.queues == null,
    onRetry: () => unawaited(_production.refresh()),
  );

  Future<ProductionFailure?> _executeCommand(
    String action,
    ProductionStage stage, {
    String? reason,
    String? assigneeId,
    String? nextStageId,
  }) async {
    final failure = await _production.execute(
      action,
      stage,
      reason: reason,
      assigneeId: assigneeId,
      nextStageId: nextStageId,
    );
    if (failure != null && mounted) {
      final message = switch (failure) {
        ProductionFailure.sessionExpired => 'A sessão expirou.',
        ProductionFailure.accessDenied ||
        ProductionFailure.notFound => 'A operação não está autorizada.',
        ProductionFailure.conflict =>
          'O estado mudou. O detalhe foi atualizado.',
        ProductionFailure.validation => 'Verifique os campos obrigatórios.',
        ProductionFailure.communication =>
          'Falha de comunicação. Tente novamente.',
      };
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
    return failure;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == WorkspaceTab.home,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _select(WorkspaceTab.home);
    },
    child: Scaffold(
      appBar: AppBar(
        leading: const Center(child: ToothIcon()),
        title: Text(_tab.label),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xfff1ebdf),
              child: Text(
                widget.session.user.initials,
                style: const TextStyle(fontSize: 11, color: Color(0xff493b20)),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(bottom: false, child: _body()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (index) => _select(WorkspaceTab.values[index]),
        destinations: [
          for (final tab in WorkspaceTab.values)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    ),
  );
}

class _Queue extends StatelessWidget {
  const _Queue({required this.title, required this.page, required this.onOpen});
  final String title;
  final WorkQueuePage page;
  final ValueChanged<WorkSummary> onOpen;

  @override
  Widget build(BuildContext context) => Panel(
    title: title,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page.items.isEmpty)
            const Text('A API confirmou que esta fila está vazia.'),
          for (final work in page.items)
            WorkSummaryCard(work: work, onTap: () => onOpen(work)),
          if (page.hasMore) const Text('A mostrar a primeira página da fila.'),
        ],
      ),
    ),
  );
}
