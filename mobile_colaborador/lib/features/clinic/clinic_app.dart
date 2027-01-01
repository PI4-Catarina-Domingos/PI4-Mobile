import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/api_client.dart';
import '../../core/mobile_sync.dart';
import '../../core/odontogram_panel.dart';
import '../../core/odontogram_repository.dart';
import '../../core/sync_view.dart';
import '../../core/theme.dart';
import '../auth/api_auth_repository.dart';
import '../auth/auth_session.dart';
import 'clinic_repository.dart';

class ClinicApp extends StatelessWidget {
  const ClinicApp({
    super.key,
    this.baseUrl = const String.fromEnvironment('PI4_API_BASE_URL'),
    this.repository,
  });
  final String baseUrl;
  final ApiAuthRepository? repository;
  @override
  Widget build(BuildContext context) => SessionApp(
    authRepository: repository,
    apiBaseUrl: baseUrl,
    clinicBuilder: (api, session, logout, reject) => _ClinicWorkspace(
      api: api,
      session: session,
      logout: logout,
      reject: reject,
    ),
  );
}

enum _Tab {
  home('Início', Icons.grid_view_rounded),
  doctors('Médicos', Icons.medical_services_outlined),
  patients('Pacientes', Icons.people_outline),
  orders('Encomendas', Icons.inventory_2_outlined),
  reports('Relatórios', Icons.analytics_outlined),
  profile('Perfil', Icons.person_outline);

  const _Tab(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _states = [
  'Novo',
  'Por aceitar',
  'Aceite',
  'Em processamento',
  'Concluído',
];

class _ClinicWorkspace extends StatefulWidget {
  const _ClinicWorkspace({
    required this.api,
    required this.session,
    required this.logout,
    required this.reject,
  });
  final ApiAuthRepository api;
  final AuthSession session;
  final Future<void> Function() logout;
  final ValueChanged<String> reject;
  @override
  State<_ClinicWorkspace> createState() => _ClinicWorkspaceState();
}

class _ClinicWorkspaceState extends State<_ClinicWorkspace> {
  late final repo = ClinicRepository(widget.api.apiClient);
  late final odontoRepo = OdontogramRepository(widget.api.apiClient);
  String get token => widget.session.token!;
  String get clinic => widget.session.user.clinicId!;
  _Tab tab = _Tab.home;
  ClinicOverview? overview;
  ClinicReport? report;
  ClinicEntry? person;
  Map<String, dynamic>? profile;
  OdontogramCapabilities odontoCaps = const OdontogramCapabilities.disabled();
  PatientOdontogramData? patientOdontogram;
  Map<String, WorkOdontogramData> workOdontograms = const {};
  String? orderId, status, genderFilter, error;
  bool registry = false, registered = false, loading = true;
  bool odontogramLoadFailed = false, odontogramRetrying = false;
  DateTime? reportFrom, reportTo;
  List<ClinicEntry> items = [];
  final search = TextEditingController();
  int revision = 0, syncCount = 0;
  bool get detail => person != null || orderId != null;
  bool get directory =>
      !detail && {_Tab.doctors, _Tab.patients, _Tab.orders}.contains(tab);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final count = SyncScope.of(context)?.completed ?? 0;
    if (count != syncCount) {
      syncCount = count;
      if (!loading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_load(quiet: true));
        });
      }
    }
  }

  @override
  void dispose() {
    revision++;
    search.dispose();
    super.dispose();
  }

  void _select(_Tab next, {String? filter}) {
    FocusManager.instance.primaryFocus?.unfocus();
    tab = next;
    status = filter;
    genderFilter = null;
    search.clear();
    person = null;
    orderId = null;
    registered = false;
    patientOdontogram = null;
    workOdontograms = const {};
    unawaited(_load());
  }

  void _back() {
    if (orderId != null) {
      orderId = null;
      workOdontograms = const {};
    } else if (person != null) {
      person = null;
      patientOdontogram = null;
    } else {
      _select(_Tab.home);
      return;
    }
    unawaited(_load());
  }

  void _open(String id) {
    FocusManager.instance.primaryFocus?.unfocus();
    orderId = id;
    workOdontograms = const {};
    unawaited(_load());
  }

  Future<OdontogramCapabilities> _loadOdontogramCapabilities() async {
    try {
      return await odontoRepo.capabilities(token);
    } on ApiTransportError catch (e) {
      if (e.code == 'UNAUTHENTICATED') rethrow;
      return const OdontogramCapabilities.disabled();
    } on Object {
      return const OdontogramCapabilities.disabled();
    }
  }

  Future<void> _load({bool quiet = false}) async {
    final version = ++revision;
    setState(() {
      if (!quiet || error != null) {
        loading = true;
        items = [];
        profile = null;
        patientOdontogram = null;
        workOdontograms = const {};
        odontogramLoadFailed = false;
      }
      error = null;
    });
    try {
      final id = orderId;
      final selected = person;
      final rows = <ClinicEntry>[];
      ClinicOverview? identity;
      ClinicReport? reportData;
      Map<String, dynamic>? info;
      var available = registry;
      var caps = odontoCaps;
      PatientOdontogramData? loadedPatientOdonto;
      var odontoFailed = false;
      var loadedWorkOdontos = <String, WorkOdontogramData>{};
      if (id != null) {
        rows.addAll(await repo.order(token, id));
        caps = await _loadOdontogramCapabilities();
        if (caps.odontogram && rows.length > 1) {
          final workResults = await Future.wait([
            for (final work in rows.skip(1))
              odontoRepo
                  .workOdontogram(token, work.id)
                  .then<WorkOdontogramData?>((v) => v)
                  .catchError((Object err) {
                    if (err is ApiTransportError &&
                        err.code == 'UNAUTHENTICATED') {
                      throw err;
                    }
                    odontoFailed = true;
                    return null;
                  }),
          ]);
          for (final item in workResults) {
            if (item != null) loadedWorkOdontos[item.workId] = item;
          }
        }
      } else if (selected != null) {
        final patient = tab == _Tab.patients;
        info = await repo.person(
          token,
          patient ? ClinicSection.records : ClinicSection.doctors,
          selected.id,
        );
        if (patient) {
          rows.addAll(
            await repo.load(
              token,
              ClinicSection.orders,
              patientId: selected.id,
            ),
          );
          caps = await _loadOdontogramCapabilities();
          if (caps.odontogram) {
            try {
              loadedPatientOdonto = await odontoRepo.patientOdontogram(
                token,
                selected.id,
              );
            } on ApiTransportError catch (e) {
              if (e.code == 'UNAUTHENTICATED') rethrow;
              odontoFailed = true;
            } on Object {
              odontoFailed = true;
            }
          }
        }
      } else {
        switch (tab) {
          case _Tab.home:
            final data = await Future.wait<Object>([
              repo.overview(token, clinic),
              repo.load(token, ClinicSection.orders),
            ]);
            identity = data.first as ClinicOverview;
            rows.addAll(data.last as List<ClinicEntry>);
          case _Tab.profile:
            identity = await repo.overview(token, clinic);
          case _Tab.doctors:
            rows.addAll(await repo.load(token, ClinicSection.doctors));
          case _Tab.orders:
            rows.addAll(await repo.load(token, ClinicSection.orders));
          case _Tab.reports:
            reportData = await repo.report(
              token,
              clinic,
              from: reportFrom,
              to: reportTo,
            );
          case _Tab.patients:
            available = await repo.hasRegistry(token);
            if (!mounted || version != revision) return;
            if (available) {
              caps = await _loadOdontogramCapabilities();
              if (!mounted || version != revision) return;
            } else {
              caps = const OdontogramCapabilities.disabled();
            }
            rows.addAll(
              await repo.load(
                token,
                registered && available
                    ? ClinicSection.records
                    : ClinicSection.patients,
              ),
            );
        }
      }
      if (!mounted || version != revision) return;
      setState(() {
        registry = available;
        if (!available) registered = false;
        odontoCaps = caps;
        profile = info;
        patientOdontogram = loadedPatientOdonto;
        workOdontograms = Map.unmodifiable(loadedWorkOdontos);
        odontogramLoadFailed = odontoFailed;
        if (identity != null) overview = identity;
        report = reportData;
        items = rows;
        loading = false;
      });
    } on Object catch (e) {
      if (!mounted || version != revision) return;
      if (e is ApiTransportError && e.code == 'UNAUTHENTICATED') {
        widget.reject(e.message);
        return;
      }
      setState(() {
        items = [];
        profile = null;
        patientOdontogram = null;
        workOdontograms = const {};
        odontogramLoadFailed = false;
        loading = false;
        error = e is ApiTransportError
            ? e.message
            : 'Não foi possível validar os dados da clínica.';
      });
    }
  }

  Future<void> _retryOdontogram() async {
    if (odontogramRetrying) return;
    setState(() => odontogramRetrying = true);
    try {
      await _load(quiet: true);
    } finally {
      if (mounted) setState(() => odontogramRetrying = false);
    }
  }

  Widget _odontogramWarning() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Não foi possível carregar todos os odontogramas.'),
        TextButton(
          onPressed: odontogramRetrying ? null : _retryOdontogram,
          child: Text(odontogramRetrying ? 'A consultar…' : 'Tentar novamente'),
        ),
      ],
    ),
  );

  List<ClinicEntry> get _filtered {
    final q = search.text.toLowerCase().trim();
    return items
        .where(
          (r) =>
              (status == null || r.status == status) &&
              (tab != _Tab.patients ||
                  !registered ||
                  genderFilter == null ||
                  r.gender == genderFilter) &&
              '${r.id} ${r.name} ${r.description} ${r.nif ?? ''} ${r.phone ?? ''} ${r.email ?? ''} ${r.notes ?? ''}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
  }

  Widget _item(ClinicEntry e) {
    final order = e.status != null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: line)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 5),
        title: Text(
          e.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (order) ...[
              Text(
                '${e.doctor} · ${e.workCount} ${e.workCount == 1 ? 'trabalho' : 'trabalhos'}',
              ),
              if (e.createdAt != null) Text(shortDate(e.createdAt!)),
              const SizedBox(height: 5),
              StatusBadge(e.status!),
            ] else if (tab == _Tab.doctors)
              Text(e.description)
            else if (registered && e.description != 'Ficha · ${e.id}')
              Text(e.description),
            if (tab != _Tab.doctors || order)
              Text(
                order || registered ? e.id : 'Encomenda · ${e.id}',
                style: const TextStyle(
                  fontFamily: 'IBM Plex Mono',
                  fontSize: 12,
                ),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          if (order || (tab == _Tab.patients && !registered)) {
            _open(e.id);
            return;
          }
          person = e;
          unawaited(_load());
        },
      ),
    );
  }

  Widget _field(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(label.toUpperCase()),
        Text(
          value == null || '$value'.trim().isEmpty ? 'Não indicado' : '$value',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  List<Widget> _home(MobileSync? sync) {
    final info = overview!;
    final stats = info.summary;
    final processing = items.where((e) => e.status == 'Em processamento');
    final alerts = sync?.snapshot.state['alerts'] as Map? ?? {};
    return [
      const Eyebrow('ÁREA DA CLÍNICA'),
      Text(
        info.profile['name'],
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SyncView(),
      DashboardFigures({
        'Encomendas': stats['totalOrders'],
        'Trabalhos': stats['totalWorks'],
        'Médicos': stats['distinctDoctors'],
        'Nomes distintos': stats['distinctPatients'],
      }),
      const SectionTitle('Acompanhamento'),
      for (final state in ['Em processamento', 'Concluído'])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            state == 'Concluído' ? Icons.task_alt : Icons.timelapse,
          ),
          title: Text(state == 'Concluído' ? 'Encomendas concluídas' : state),
          subtitle: state == 'Em processamento'
              ? Text(
                  '${processing.fold<int>(0, (n, e) => n + e.workCount!)} trabalhos nestas encomendas',
                )
              : null,
          trailing: Text(
            '${items.where((r) => r.status == state).length}  ›',
            style: const TextStyle(fontSize: 18, fontFamily: 'IBM Plex Mono'),
          ),
          onTap: () => _select(_Tab.orders, filter: state),
        ),
      const SectionTitle('Alterações observadas'),
      if (alerts.isEmpty)
        const Text('Sem alterações desde a primeira sincronização.'),
      for (final e in alerts.entries.toList().reversed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.notifications_outlined),
          title: Text('${e.value} · ${e.key.toString().characters.take(8)}'),
          onTap: () => _open(e.key),
        ),
      const SectionTitle('Encomendas recentes'),
      if (items.isEmpty) const Text('Ainda não há encomendas.'),
      for (final row in items.take(5)) _item(row),
      OutlinedButton(
        onPressed: () => _select(_Tab.orders),
        child: const Text('Ver todas as encomendas'),
      ),
    ];
  }

  List<Widget> _order() {
    final o = items.first;
    final current = _states.indexOf(o.status!);
    return [
      const Eyebrow('ENCOMENDA'),
      Text(
        o.id,
        style: const TextStyle(fontFamily: 'IBM Plex Mono', fontSize: 13),
      ),
      _field('Paciente', o.name),
      if (o.patientId != null) _field('Ficha associada', o.patientId),
      _field('Médico', o.doctor),
      if (o.createdAt != null) _field('Registada', shortDate(o.createdAt!)),
      const SectionTitle('Estado da encomenda'),
      if (current < 0)
        Text(o.status!)
      else
        for (final (i, step) in _states.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(
              i < current
                  ? Icons.check_circle
                  : i == current
                  ? Icons.adjust
                  : Icons.radio_button_unchecked,
              color: i <= current ? accentText : muted,
            ),
            title: Text(
              step,
              style: TextStyle(
                fontWeight: i == current ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            selected: i == current,
            selectedTileColor: const Color(0xffeadfcf),
          ),
      SectionTitle('Trabalhos · ${items.length - 1}'),
      if (items.length == 1) const Text('Sem trabalhos associados.'),
      for (final work in items.skip(1)) ...[
        ListTile(
          key: ValueKey(work.reference ?? work.id),
          contentPadding: EdgeInsets.zero,
          title: Text(work.name),
          subtitle: Text(
            '${work.description}\n${work.id}',
            style: const TextStyle(fontFamily: 'IBM Plex Mono', fontSize: 12),
          ),
        ),
        if (workOdontograms[work.id] case final workOdonto?)
          WorkOdontogramSection(
            key: ValueKey('work-odontogram-${work.id}'),
            workId: work.id,
            initialTeeth: workOdonto.teeth,
            editable:
                odontoCaps.odontogramWritesEnabled &&
                (o.status == 'Novo' || o.status == 'Por aceitar'),
            onSave: (teeth) async {
              final saved = await odontoRepo.saveWorkOdontogram(
                token,
                work.id,
                teeth,
              );
              if (mounted) {
                setState(() {
                  workOdontograms = {...workOdontograms, work.id: saved};
                });
              }
              return saved;
            },
          ),
      ],
    ];
  }

  String? _formatBirthDate(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    return parsed == null ? raw : shortDate(parsed);
  }

  List<Widget> _person() {
    final p = profile!;
    final showDetails =
        odontoCaps.patientDetails ||
        p['gender'] != null ||
        p['age'] != null ||
        p['birthDate'] != null ||
        p['nif'] != null ||
        p['phone'] != null ||
        p['email'] != null ||
        p['notes'] != null;
    return [
      Eyebrow(tab == _Tab.doctors ? 'FICHA PROFISSIONAL' : 'FICHA DE PACIENTE'),
      Text(p['name'], style: Theme.of(context).textTheme.headlineSmall),
      Text(
        p['id'],
        style: const TextStyle(fontFamily: 'IBM Plex Mono', fontSize: 13),
      ),
      if (tab == _Tab.doctors) ...[
        _field('Especialidade', p['specialty']),
        _field('Cédula', p['licenseNumber']),
        _field('Email', p['email']),
        _field('Telefone', p['phone']),
      ] else ...[
        _field('Registo', shortDate(DateTime.parse(p['createdAt']))),
        if (showDetails) ...[
          _field('Género', p['gender']),
          _field('Idade', p['age'] != null ? '${p['age']} anos' : null),
          _field('Data de nascimento', _formatBirthDate(p['birthDate'])),
          _field('NIF', p['nif']),
          _field('Telefone', p['phone']),
          _field('Email', p['email']),
          _field('Notas clínicas', p['notes']),
        ],
        if (patientOdontogram != null) ...[
          const SizedBox(height: 16),
          PatientOdontogramSection(
            data: patientOdontogram!,
            onOpenOrder: _open,
          ),
        ],
        SectionTitle('Encomendas associadas · ${items.length}'),
        if (items.isEmpty)
          const Text('Não existem encomendas ligadas a esta ficha.'),
        for (final o in items) _item(o),
      ],
    ];
  }

  List<Widget> _profile() {
    final p = overview!.profile;
    return [
      const Eyebrow('DADOS INSTITUCIONAIS'),
      Text(p['name'], style: Theme.of(context).textTheme.headlineSmall),
      _field('NIF', p['nif']),
      _field('Morada', p['address']),
      _field('Email', p['email']),
      _field('Telefone', p['phone']),
      const SectionTitle('Conta'),
      Text(widget.session.user.displayName),
      Text(widget.session.user.email),
      const SyncView(settings: true),
      OutlinedButton.icon(
        onPressed: widget.logout,
        icon: const Icon(Icons.logout),
        label: const Text('Terminar sessão'),
      ),
    ];
  }

  Future<void> _pickReportRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: reportFrom == null || reportTo == null
          ? null
          : DateTimeRange(start: reportFrom!, end: reportTo!),
      helpText: 'PERÍODO DO RELATÓRIO',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar',
    );
    if (range == null || !mounted) return;
    setState(() {
      reportFrom = range.start;
      reportTo = range.end;
    });
    await _load();
  }

  Future<void> _clearReportRange() async {
    setState(() {
      reportFrom = null;
      reportTo = null;
    });
    await _load();
  }

  List<Widget> _reports() {
    final data = report!;
    final summary = data.summary;
    final totals = summary.fold(
      (orders: 0, works: 0, doctors: 0, patients: 0),
      (current, row) => (
        orders: current.orders + row.totalOrders,
        works: current.works + row.totalWorks,
        doctors: current.doctors + row.distinctDoctors,
        patients: current.patients + row.distinctPatients,
      ),
    );
    final localizations = MaterialLocalizations.of(context);
    final period = data.from == null && data.to == null
        ? 'Todo o histórico'
        : '${data.from == null ? 'Início' : localizations.formatMediumDate(data.from!)} — '
              '${data.to == null ? 'Atual' : localizations.formatMediumDate(data.to!)}';

    return [
      const Eyebrow('RELATÓRIOS / CLIENTES E CLÍNICAS'),
      Text(
        'Atividade da clínica',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _pickReportRange,
        icon: const Icon(Icons.date_range_outlined),
        label: Text(period),
      ),
      if (reportFrom != null || reportTo != null)
        TextButton(
          onPressed: _clearReportRange,
          child: const Text('Limpar período'),
        ),
      const SectionTitle('Resumo'),
      DashboardFigures({
        'Encomendas': totals.orders,
        'Trabalhos': totals.works,
        'Médicos': totals.doctors,
        'Pacientes': totals.patients,
      }),
      const SectionTitle('Por tipo de trabalho'),
      if (data.byWorkType.isEmpty)
        const Text('Sem tipos de trabalho registados.')
      else
        for (final row in data.byWorkType)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(row.workType),
            trailing: Text(
              '${row.totalWorks}',
              style: const TextStyle(
                fontFamily: 'IBM Plex Mono',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      const SectionTitle('Evolução mensal'),
      if (data.monthly.isEmpty)
        const Text('Sem atividade mensal registada.')
      else
        for (final row in data.monthly)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(localizations.formatMonthYear(row.month)),
            subtitle: Text(
              '${row.totalOrders} ${row.totalOrders == 1 ? 'encomenda' : 'encomendas'}',
            ),
            trailing: Text(
              '${row.totalWorks} ${row.totalWorks == 1 ? 'trabalho' : 'trabalhos'}',
            ),
          ),
    ];
  }

  Widget _directory({required bool offline}) {
    final results = _filtered;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverList.list(
          children: [
            if (offline) const SyncView(),
            if (tab == _Tab.patients) ...[
              if (registry)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Por encomenda')),
                    ButtonSegment(value: true, label: Text('Fichas')),
                  ],
                  selected: {registered},
                  onSelectionChanged: (v) {
                    registered = v.single;
                    if (!registered) genderFilter = null;
                    search.clear();
                    unawaited(_load());
                  },
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  registered
                      ? 'O identificador distingue fichas com o mesmo nome.'
                      : 'Nomes registados por encomenda. Podem existir homónimos.',
                ),
              ),
              if (registered && odontoCaps.patientDetails)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in [
                        (null, 'Todos'),
                        ('Feminino', 'Feminino'),
                        ('Masculino', 'Masculino'),
                        ('Outro', 'Outro'),
                      ])
                        ChoiceChip(
                          label: Text(option.$2),
                          selected: genderFilter == option.$1,
                          onSelected: (_) =>
                              setState(() => genderFilter = option.$1),
                        ),
                    ],
                  ),
                ),
            ],
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Pesquisar',
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpar pesquisa',
                        onPressed: () => setState(search.clear),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            if (tab == _Tab.orders)
              DropdownButton<String>(
                isExpanded: true,
                value: status ?? '',
                items: [
                  for (final s in ['', ..._states])
                    DropdownMenuItem(
                      value: s,
                      child: Text(s.isEmpty ? 'Todos os estados' : s),
                    ),
                ],
                onChanged: (s) => setState(() => status = s == '' ? null : s),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Eyebrow(
                results.length == 1
                    ? '1 RESULTADO'
                    : '${results.length} RESULTADOS',
              ),
            ),
          ],
        ),
        if (results.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('Sem resultados.')),
          )
        else
          SliverList.builder(
            itemCount: results.length,
            itemBuilder: (_, i) => _item(results[i]),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sync = SyncScope.of(context);
    final title = orderId != null
        ? 'Encomenda'
        : person != null
        ? 'Ficha'
        : tab.label;
    final offline =
        sync != null &&
        (sync.link == LinkState.offline || sync.link == LinkState.stale);
    final showError = error != null;
    return PopScope(
      canPop: tab == _Tab.home && !detail,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: detail
              ? BackButton(onPressed: _back)
              : const LaboratoryMark(),
          title: Text(title),
          actions: [
            IconButton(
              tooltip: 'Atualizar',
              icon: const Icon(Icons.refresh),
              onPressed: () async {
                if (sync == null) {
                  await _load();
                } else {
                  await sync.refresh();
                }
              },
            ),
            IconButton(
              tooltip: 'Terminar sessão',
              icon: const Icon(Icons.logout),
              onPressed: widget.logout,
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 18, 0),
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : showError
                    ? ListView(
                        children: [
                          Text(error!),
                          const SyncView(),
                          if (sync?.last != null)
                            DashboardFigures({
                              'Encomendas guardadas': sync!.rows.length,
                              'Concluídas': sync.rows
                                  .where((e) => e['status'] == 'Concluído')
                                  .length,
                            }),
                          OutlinedButton(
                            onPressed: sync == null ? _load : sync.refresh,
                            child: const Text('Tentar novamente'),
                          ),
                        ],
                      )
                    : directory
                    ? _directory(offline: offline)
                    : ListView(
                        key: ValueKey('${tab.name}.${person?.id}.$orderId'),
                        padding: const EdgeInsets.only(bottom: 32),
                        children: orderId != null
                            ? [
                                if (offline) const SyncView(),
                                if (odontogramLoadFailed) _odontogramWarning(),
                                ..._order(),
                              ]
                            : person != null
                            ? [
                                if (offline) const SyncView(),
                                if (odontogramLoadFailed) _odontogramWarning(),
                                ..._person(),
                              ]
                            : tab == _Tab.home
                            ? _home(sync)
                            : tab == _Tab.reports
                            ? _reports()
                            : _profile(),
                      ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : NavigationBar(
                selectedIndex: tab.index,
                onDestinationSelected: (i) => _select(_Tab.values[i]),
                // Six destinations share the bar. Keep the full title in the
                // app bar and tooltip when the longest label cannot fit.
                labelBehavior:
                    MediaQuery.sizeOf(context).width / _Tab.values.length <
                        MediaQuery.textScalerOf(context).scale(11) * 7
                    ? NavigationDestinationLabelBehavior.alwaysHide
                    : NavigationDestinationLabelBehavior.alwaysShow,
                destinations: [
                  for (final t in _Tab.values)
                    NavigationDestination(
                      icon: Icon(t.icon),
                      label: t.label,
                      tooltip: t.label,
                    ),
                ],
              ),
      ),
    );
  }
}
