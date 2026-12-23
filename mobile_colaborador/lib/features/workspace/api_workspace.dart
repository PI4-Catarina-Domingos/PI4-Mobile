import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/mobile_sync.dart';
import '../../core/odontogram_panel.dart';
import '../../core/odontogram_repository.dart';
import '../../core/sync_view.dart';
import '../auth/api_auth_repository.dart';
import '../auth/auth_session.dart';
import '../auth/collaborator_profile_page.dart';
import '../production/production_controller.dart';
import '../production/production_repository.dart';
import '../production/production_widgets.dart';
import 'collaboration_repository.dart';
import 'collaboration_widgets.dart';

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
    this.collaborationRepository,
  });

  final AuthSession session;
  final AuthRepository authRepository;
  final ProductionRepository? productionRepository;
  final CollaborationRepository? collaborationRepository;
  final ValueChanged<AuthSession> onSessionUpdated;
  final ValueChanged<String> onSessionRejected;
  final Future<void> Function() onLogout;

  @override
  State<ApiWorkspace> createState() => _ApiWorkspaceState();
}

class _ApiWorkspaceState extends State<ApiWorkspace>
    with WidgetsBindingObserver {
  late final ProductionController _production;
  late final CollaborationRepository? _collaboration;
  late final OdontogramRepository? _odontogram;
  WorkspaceTab _tab = WorkspaceTab.home;
  Timer? _timer;
  Timer? _searchDebounce;
  final _searchController = TextEditingController();
  final _typeFilterController = TextEditingController();
  final _stageFilterController = TextEditingController();
  final _notificationsKey = GlobalKey<NotificationCenterState>();
  String _searchQuery = '';
  String _typeFilter = '';
  String _stageFilter = '';
  String _sort = 'id';
  bool _filtersExpanded = false;
  bool _checkingDenied = false;
  MobileSync? _sync;
  int _completed = 0;
  NotificationPage? _alerts;
  WorkspaceTab _back = WorkspaceTab.works;
  int _alertsVersion = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final engine = SyncScope.of(context);
    _sync = engine;
    if (engine == null) return;
    _timer?.cancel();
    if (engine.completed != _completed) {
      _completed = engine.completed;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_refreshLive());
      });
    }
  }

  Future<void> _refreshLive() async {
    await _production.refresh(showLoading: false);
    if (!mounted) return;
    if (!{
      ProductionStatus.available,
      ProductionStatus.empty,
    }.contains(_production.status)) {
      setState(() => _alerts = null);
      if (_production.status == ProductionStatus.accessDenied ||
          _production.status == ProductionStatus.unavailable) {
        _production.closeWork();
      }
      return;
    }
    await Future.wait([_production.reloadOpen(), _recent()]);
  }

  Future<void> _recent() async {
    final version = ++_alertsVersion;
    if (_sync == null ||
        _collaboration == null ||
        widget.session.token == null) {
      return;
    }
    try {
      final result = await _collaboration.notifications(widget.session.token!);
      if (mounted && version == _alertsVersion) {
        setState(() => _alerts = result);
      }
    } on CollaborationFailure catch (e) {
      if (!mounted) return;
      if (e == CollaborationFailure.sessionExpired) {
        widget.onSessionRejected('A sessão expirou.');
      } else if (version == _alertsVersion) {
        setState(() => _alerts = null);
      }
    }
  }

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
    final auth = widget.authRepository;
    _collaboration =
        widget.collaborationRepository ??
        (auth is ApiAuthRepository
            ? ApiCollaborationRepository(auth.apiClient)
            : null);
    _odontogram = auth is ApiAuthRepository
        ? OdontogramRepository(auth.apiClient)
        : null;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_production.refresh());
    _startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      unawaited(_production.refresh());
      unawaited(
        _notificationsKey.currentState?.refresh() ?? Future<void>.value(),
      );
      _startPolling();
    }
  }

  void _startPolling() {
    if (_sync != null) return;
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
    FocusManager.instance.primaryFocus?.unfocus();
    if (tab != WorkspaceTab.works || _tab == WorkspaceTab.works) {
      _production.closeWork();
    }
    if (_tab == WorkspaceTab.notifications && tab != _tab) unawaited(_recent());
    setState(() => _tab = tab);
    if (tab == WorkspaceTab.works) unawaited(_production.refresh());
    if (tab == WorkspaceTab.notifications) {
      unawaited(
        _notificationsKey.currentState?.refresh() ?? Future<void>.value(),
      );
    }
  }

  void _search(String value) {
    _searchQuery = value.trim();
    _scheduleQueueRefresh();
  }

  void _filter() {
    _typeFilter = _typeFilterController.text.trim();
    _stageFilter = _stageFilterController.text.trim();
    _scheduleQueueRefresh();
  }

  void _scheduleQueueRefresh() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted && _tab == WorkspaceTab.works) {
        unawaited(_refreshQueues());
      }
    });
  }

  void _setSort(String value) {
    _sort = value;
    unawaited(_refreshQueues());
  }

  Future<void> _refreshQueues() => _production.refresh(
    showLoading: _production.queues == null,
    query: _searchQuery,
    type: _typeFilter,
    stage: _stageFilter,
    sort: _sort,
  );

  void _clearFilters() {
    _typeFilterController.clear();
    _stageFilterController.clear();
    _typeFilter = '';
    _stageFilter = '';
    unawaited(_refreshQueues());
  }

  void _openNotificationWork(String workId) {
    _back = _tab;
    setState(() => _tab = WorkspaceTab.works);
    unawaited(_production.openWork(workId));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _typeFilterController.dispose();
    _stageFilterController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _production.dispose();
    super.dispose();
  }

  void _backFromWork() {
    _production.closeWork();
    if (_back != WorkspaceTab.works) _select(_back);
    _back = WorkspaceTab.works;
  }

  List<Widget> _overview() {
    final engine = _sync;
    if (engine == null) return [_statusCard()];
    final rows = engine.rows;
    final active = rows.where((r) => r['status'] == 'IN_PROGRESS');
    final mine = rows.where(
      (r) => r['mine'] == true && r['status'] != 'COMPLETED',
    );
    final ready = rows.where((r) => r['mine'] == false);
    final alerts = _alerts;
    return [
      Text(widget.session.user.email, style: const TextStyle(color: muted)),
      const SyncView(),
      if (engine.last != null &&
          !{
            ProductionStatus.accessDenied,
            ProductionStatus.unavailable,
          }.contains(_production.status))
        DashboardFigures({
          'Atribuídos': mine.length,
          'Disponíveis': ready.length,
          'Em execução': active.length,
          'Concluídos': rows.where((r) => r['status'] == 'COMPLETED').length,
        }),
      if (_production.status != ProductionStatus.available ||
          engine.last == null)
        _statusCard(),
      if (active.isNotEmpty) ...[
        const SectionTitle('Em execução'),
        for (final row in active)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.timelapse),
            title: Text(
              'Trabalho · ${row['id'].toString().substring(0, 8)}',
              style: const TextStyle(fontFamily: 'IBM Plex Mono'),
            ),
            trailing: const Icon(Icons.arrow_forward),
            onTap: engine.online
                ? () => _openNotificationWork(row['id'])
                : null,
          ),
      ],
      if (alerts != null) ...[
        SectionTitle('Notificações · ${alerts.unreadCount} por ler'),
        if (alerts.items.isEmpty) const Text('Sem notificações recentes.'),
        for (final a in alerts.items.take(3))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              a.isRead
                  ? Icons.notifications_none
                  : Icons.notifications_active_outlined,
            ),
            title: Text(a.title),
            subtitle: Text(shortDate(a.createdAt)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openNotificationWork(a.workId),
          ),
      ],
    ];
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
          const SizedBox(height: 4),
          ..._overview(),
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
            onBack: _backFromWork,
            onRetry: () => unawaited(_production.openWork(workId)),
            onCommand: _executeCommand,
            odontogram: LazyWorkOdontogramPanel(
              repository: _odontogram,
              token: widget.session.token,
              workId: workId,
              onSessionExpired: () => widget.onSessionRejected(
                'A sessão expirou ou foi revogada. Inicie sessão novamente.',
              ),
            ),
            collaboration: WorkCollaborationPanel(
              repository: _collaboration,
              token: widget.session.token,
              workId: workId,
              onSessionExpired: () => widget.onSessionRejected(
                'A sessão expirou ou foi revogada. Inicie sessão novamente.',
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: _sync?.refresh ?? _production.refresh,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_sync != null) const SyncView(),
                  if (_sync == null ||
                      _production.status != ProductionStatus.available)
                    _statusCard(),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: _search,
                decoration: const InputDecoration(
                  labelText: 'Pesquisar trabalhos',
                  hintText: 'ID, tipo de trabalho ou etapa',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 8),
              ExpansionTile(
                initiallyExpanded: _filtersExpanded,
                onExpansionChanged: (expanded) => _filtersExpanded = expanded,
                tilePadding: EdgeInsets.zero,
                title: const Text('Filtros'),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                children: [
                  TextField(
                    controller: _typeFilterController,
                    onChanged: (_) => _filter(),
                    decoration: const InputDecoration(
                      labelText: 'Tipo de trabalho',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _stageFilterController,
                    onChanged: (_) => _filter(),
                    decoration: const InputDecoration(labelText: 'Etapa'),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _typeFilter.isEmpty && _stageFilter.isEmpty
                          ? null
                          : _clearFilters,
                      child: const Text('Limpar filtros'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _sort,
                decoration: const InputDecoration(labelText: 'Ordenar por'),
                items: const [
                  DropdownMenuItem(value: 'id', child: Text('Identificador')),
                  DropdownMenuItem(
                    value: 'updated',
                    child: Text('Atividade recente'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) _setSort(value);
                },
              ),
              if (_production.queues case final queues?) ...[
                const SizedBox(height: 16),
                _Queue(
                  title: 'Atribuídos a mim',
                  page: queues.assigned,
                  onOpen: (work) {
                    _back = WorkspaceTab.works;
                    unawaited(_production.openWork(work.id));
                  },
                  onLoadMore: () =>
                      unawaited(_production.loadMore(assigned: true)),
                ),
                const SizedBox(height: 12),
                _Queue(
                  title: 'Disponíveis',
                  page: queues.available,
                  onOpen: (work) {
                    _back = WorkspaceTab.works;
                    unawaited(_production.openWork(work.id));
                  },
                  onLoadMore: () =>
                      unawaited(_production.loadMore(assigned: false)),
                ),
              ],
            ],
          ),
        );
      },
    ),
    WorkspaceTab.notifications => NotificationCenter(
      key: _notificationsKey,
      repository: _collaboration,
      token: widget.session.token,
      onOpenWork: _openNotificationWork,
      onSessionExpired: () => widget.onSessionRejected(
        'A sessão expirou ou foi revogada. Inicie sessão novamente.',
      ),
    ),
    WorkspaceTab.profile => CollaboratorProfilePage(
      session: widget.session,
      authRepository: widget.authRepository,
      onSessionUpdated: widget.onSessionUpdated,
      onSessionRejected: widget.onSessionRejected,
      onLogout: widget.onLogout,
      onReview: _openNotificationWork,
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
      if (popped) return;
      if (_tab == WorkspaceTab.works && _production.selectedWorkId != null) {
        _backFromWork();
        return;
      }
      _select(WorkspaceTab.home);
    },
    child: Scaffold(
      appBar: AppBar(
        leading: const LaboratoryMark(),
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
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 870),
            child: _body(),
          ),
        ),
      ),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : NavigationBar(
              labelBehavior:
                  MediaQuery.sizeOf(context).width < 360 ||
                      MediaQuery.textScalerOf(context).scale(11) > 13
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: _tab.index,
              onDestinationSelected: (index) =>
                  _select(WorkspaceTab.values[index]),
              destinations: [
                for (final tab in WorkspaceTab.values)
                  NavigationDestination(
                    icon:
                        tab == WorkspaceTab.notifications &&
                            (_alerts?.unreadCount ?? 0) > 0
                        ? Badge.count(
                            count: _alerts!.unreadCount,
                            child: Icon(tab.icon),
                          )
                        : Icon(tab.icon),
                    label: tab.label,
                  ),
              ],
            ),
    ),
  );
}

class _Queue extends StatelessWidget {
  const _Queue({
    required this.title,
    required this.page,
    required this.onOpen,
    required this.onLoadMore,
  });
  final String title;
  final WorkQueuePage page;
  final ValueChanged<WorkSummary> onOpen;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) => Panel(
    title: title,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page.items.isEmpty) const Text('Sem trabalhos nesta fila.'),
          for (final work in page.items)
            WorkSummaryCard(work: work, onTap: () => onOpen(work)),
          if (page.hasMore)
            OutlinedButton(
              onPressed: onLoadMore,
              child: const Text('Carregar mais'),
            ),
        ],
      ),
    ),
  );
}
