import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/demo_data.dart';
import '../auth/auth_session.dart';
import '../auth/collaborator_profile_page.dart';
import '../production/work.dart';
import '../production/work_pages.dart';

enum MobilePage { home, works, detail, execute, notifications, profile }

class Workspace extends StatefulWidget {
  const Workspace({
    super.key,
    required this.works,
    required this.session,
    required this.authRepository,
    required this.onSessionUpdated,
    required this.onLogout,
  });

  final List<Work> works;
  final AuthSession session;
  final AuthRepository authRepository;
  final ValueChanged<AuthSession> onSessionUpdated;
  final Future<void> Function() onLogout;
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  MobilePage page = MobilePage.home;
  Work? selected;
  final read = <int>{};
  void open(String id) => setState(() {
    selected = widget.works.firstWhere((w) => w.id == id);
    page = MobilePage.detail;
  });
  void go(MobilePage next) => setState(() => page = next);
  void back() => go(
    page == MobilePage.execute
        ? MobilePage.detail
        : page == MobilePage.detail
        ? MobilePage.works
        : MobilePage.home,
  );
  @override
  Widget build(BuildContext context) {
    if (!widget.session.isDemo) {
      return _ApiWorkspace(
        session: widget.session,
        authRepository: widget.authRepository,
        onSessionUpdated: widget.onSessionUpdated,
        onLogout: widget.onLogout,
      );
    }
    final index = switch (page) {
      MobilePage.home => 0,
      MobilePage.notifications => 2,
      MobilePage.profile => 3,
      _ => 1,
    };
    final title = switch (page) {
      MobilePage.home => 'Início',
      MobilePage.works => 'Trabalhos',
      MobilePage.detail => selected!.id,
      MobilePage.execute => 'Executar etapa',
      MobilePage.notifications => 'Notificações',
      MobilePage.profile => 'Perfil',
    };
    return PopScope(
      canPop: page == MobilePage.home,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: [MobilePage.detail, MobilePage.execute].contains(page)
              ? IconButton(
                  onPressed: back,
                  tooltip: 'Voltar',
                  icon: const Icon(Icons.chevron_left, color: gold),
                )
              : const Center(child: ToothIcon()),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'LDP / COLLAB',
                style: TextStyle(
                  fontFamily: 'IBM Plex Mono',
                  fontSize: 9,
                  color: gold,
                ),
              ),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xfff1ebdf),
                child: Text(
                  widget.session.user.initials,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xff493b20),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (!widget.session.isDemo && page != MobilePage.profile)
                const _DemoDataNotice(),
              Expanded(
                child: switch (page) {
                  MobilePage.home => HomePage(
                    works: widget.works,
                    displayName: widget.session.user.displayName,
                    isDemo: widget.session.isDemo,
                    open: open,
                    showWorks: () => go(MobilePage.works),
                  ),
                  MobilePage.works => WorksPage(
                    works: widget.works,
                    open: open,
                  ),
                  MobilePage.detail => WorkDetailPage(
                    work: selected!,
                    execute: () => go(MobilePage.execute),
                  ),
                  MobilePage.execute => ExecutionPage(
                    work: selected!,
                    onChanged: () => setState(() {}),
                  ),
                  MobilePage.notifications => PageBody(
                    children: [
                      const Eyebrow('ATUALIZAÇÕES'),
                      const Text(
                        'Notificações',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => read.addAll([0, 1, 2])),
                        child: const Text('Marcar todas como lidas'),
                      ),
                      ...demoNotifications.asMap().entries.map(
                        (e) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              left: BorderSide(
                                width: 3,
                                color: read.contains(e.key) ? line : gold,
                              ),
                            ),
                          ),
                          child: SurfaceTile(
                            contentPadding: const EdgeInsets.all(12),
                            leading: const Icon(
                              Icons.notifications_none,
                              color: gold,
                            ),
                            title: Text(
                              e.value.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text('${e.value.text}\n${e.value.time}'),
                            trailing: read.contains(e.key)
                                ? null
                                : const Icon(
                                    Icons.circle,
                                    size: 7,
                                    color: gold,
                                  ),
                            onTap: () {
                              read.add(e.key);
                              open(e.value.workId);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  MobilePage.profile => CollaboratorProfilePage(
                    session: widget.session,
                    authRepository: widget.authRepository,
                    onSessionUpdated: widget.onSessionUpdated,
                    onLogout: widget.onLogout,
                  ),
                },
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            color: ink,
            child: Row(
              children: [
                for (final item in [
                  (MobilePage.home, 'Início', Icons.grid_view),
                  (MobilePage.works, 'Trabalhos', Icons.science_outlined),
                  (
                    MobilePage.notifications,
                    'Alertas',
                    Icons.notifications_none,
                  ),
                  (MobilePage.profile, 'Perfil', Icons.person_outline),
                ].indexed)
                  Expanded(
                    child: Semantics(
                      selected: index == item.$1,
                      child: InkWell(
                        onTap: () => go(item.$2.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                width: 2,
                                color: index == item.$1 ? gold : ink,
                              ),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Badge(
                                isLabelVisible: item.$1 == 2 && read.length < 3,
                                label: Text('${3 - read.length}'),
                                backgroundColor: gold,
                                child: Icon(
                                  item.$2.$3,
                                  color: index == item.$1
                                      ? gold
                                      : const Color(0xff88837b),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.$2.$2,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: index == item.$1
                                      ? gold
                                      : const Color(0xff88837b),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApiWorkspace extends StatefulWidget {
  const _ApiWorkspace({
    required this.session,
    required this.authRepository,
    required this.onSessionUpdated,
    required this.onLogout,
  });

  final AuthSession session;
  final AuthRepository authRepository;
  final ValueChanged<AuthSession> onSessionUpdated;
  final Future<void> Function() onLogout;

  @override
  State<_ApiWorkspace> createState() => _ApiWorkspaceState();
}

class _ApiWorkspaceState extends State<_ApiWorkspace> {
  var index = 0;

  @override
  Widget build(BuildContext context) {
    const labels = ['Início', 'Trabalhos', 'Alertas', 'Perfil'];
    const icons = [
      Icons.grid_view,
      Icons.science_outlined,
      Icons.notifications_none,
      Icons.person_outline,
    ];
    final body = index == 3
        ? CollaboratorProfilePage(
            session: widget.session,
            authRepository: widget.authRepository,
            onSessionUpdated: widget.onSessionUpdated,
            onLogout: widget.onLogout,
          )
        : _NotIntegratedPage(
            section: labels[index],
            displayName: widget.session.user.displayName,
            home: index == 0,
          );
    return Scaffold(
      appBar: AppBar(
        leading: const Center(child: ToothIcon()),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'LDP / COLLAB',
              style: TextStyle(
                fontFamily: 'IBM Plex Mono',
                fontSize: 9,
                color: gold,
              ),
            ),
            Text(
              labels[index],
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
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
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (next) => setState(() => index = next),
          destinations: [
            for (var item = 0; item < labels.length; item++)
              NavigationDestination(
                icon: Icon(icons[item]),
                label: labels[item],
              ),
          ],
        ),
      ),
    );
  }
}

class _NotIntegratedPage extends StatelessWidget {
  const _NotIntegratedPage({
    required this.section,
    required this.displayName,
    required this.home,
  });

  final String section;
  final String displayName;
  final bool home;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Eyebrow('SESSÃO AUTENTICADA'),
      const SizedBox(height: 8),
      Text(
        home
            ? 'Olá, ${displayName.trim().split(RegExp(r'\s+')).first}.'
            : section,
        style: const TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
        ),
      ),
      const SizedBox(height: 5),
      const Text(
        'Identidade e sessão obtidas através da API Django.',
        style: TextStyle(color: muted, fontSize: 12),
      ),
      const SizedBox(height: 22),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: line),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.integration_instructions_outlined, color: gold),
            SizedBox(height: 14),
            Eyebrow('FUNCIONALIDADE NÃO INTEGRADA'),
            SizedBox(height: 8),
            Text(
              'Esta secção ainda não está ligada à API.',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 8),
            Text(
              'Sem registos. Os trabalhos, indicadores, alertas e ações de produção só serão apresentados após uma consulta real ao backend.',
              style: TextStyle(color: muted, height: 1.5),
            ),
          ],
        ),
      ),
    ],
  );
}

class _DemoDataNotice extends StatelessWidget {
  const _DemoDataNotice();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(15, 10, 15, 0),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xfff1ebdf),
      border: Border.all(color: line),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: gold, size: 18),
        SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow('DADOS DE DEMONSTRAÇÃO'),
              SizedBox(height: 3),
              Text(
                'Trabalhos, indicadores e alertas ainda não vêm da API PI4.',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.works,
    required this.displayName,
    required this.isDemo,
    required this.open,
    required this.showWorks,
  });

  final List<Work> works;
  final String displayName;
  final bool isDemo;
  final ValueChanged<String> open;
  final VoidCallback showWorks;
  @override
  Widget build(BuildContext context) {
    final active = works.firstWhere(
      (w) => [WorkStatus.running, WorkStatus.paused].contains(w.status),
      orElse: () => works.first,
    );
    return PageBody(
      children: [
        const Eyebrow('SEGUNDA · 02 NOV 2026'),
        const SizedBox(height: 8),
        Text(
          'Bom dia, ${displayName.trim().split(RegExp(r'\s+')).first}.',
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.5,
          ),
        ),
        Text(
          isDemo ? 'Técnica de prótese · turno ativo' : 'Perfil de colaborador',
          style: const TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 18),
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(), bottom: BorderSide()),
          ),
          child: Row(
            children: [
              for (final stat in [
                (
                  'Atribuídos',
                  works.where((w) => w.responsible == 'Ana Martins').length,
                ),
                (
                  'Em curso',
                  works
                      .where(
                        (w) => [
                          WorkStatus.running,
                          WorkStatus.paused,
                        ].contains(w.status),
                      )
                      .length,
                ),
                (
                  'Disponíveis',
                  works
                      .where(
                        (w) => [
                          WorkStatus.available,
                          WorkStatus.pending,
                        ].contains(w.status),
                      )
                      .length,
                ),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.$1,
                          style: const TextStyle(fontSize: 11, color: muted),
                        ),
                        Text(
                          '${stat.$2}',
                          style: const TextStyle(
                            fontFamily: 'IBM Plex Mono',
                            fontSize: 25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(19),
          decoration: const BoxDecoration(
            color: ink,
            border: Border(top: BorderSide(color: gold, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Eyebrow('CONTINUAR TRABALHO'),
                  StatusBadge(active.status.label),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                active.id,
                style: const TextStyle(
                  fontFamily: 'IBM Plex Mono',
                  color: gold,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                active.current.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${active.typeName} · ${active.orderId}',
                style: const TextStyle(color: Color(0xffaaa49a), fontSize: 12),
              ),
              const SizedBox(height: 18),
              LinearProgressIndicator(
                value: active.progress / 100,
                backgroundColor: Color(0xff343434),
              ),
              const SizedBox(height: 15),
              FilledButton(
                onPressed: () => open(active.id),
                child: const Text('Abrir trabalho'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          title: 'Prioridades',
          child: Column(
            children: [
              ...works
                  .where(
                    (w) =>
                        w.status == WorkStatus.available ||
                        w.priority == 'Urgente',
                  )
                  .take(2)
                  .map(
                    (w) => SurfaceTile(
                      leading: const Icon(Icons.warning_amber, color: gold),
                      title: Text(w.status.label),
                      subtitle: Text(
                        '${w.id} · ${w.typeName}\nPrazo ${w.deadline}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => open(w.id),
                    ),
                  ),
              TextButton(onPressed: showWorks, child: const Text('Ver todas')),
            ],
          ),
        ),
      ],
    );
  }
}

class WorksPage extends StatefulWidget {
  const WorksPage({super.key, required this.works, required this.open});
  final List<Work> works;
  final ValueChanged<String> open;
  @override
  State<WorksPage> createState() => _WorksPageState();
}

class _WorksPageState extends State<WorksPage> {
  String query = '', filter = 'Todos';
  @override
  Widget build(BuildContext context) {
    final visible = widget.works
        .where(
          (w) =>
              (filter == 'Todos' || w.status.label == filter) &&
              '${w.id} ${w.typeName} ${w.orderId}'.toLowerCase().contains(
                query.toLowerCase(),
              ),
        )
        .toList();
    return PageBody(
      children: [
        const Eyebrow('PRODUÇÃO'),
        const Text(
          'Trabalhos',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
        ),
        const Text(
          'Consulte e execute as etapas autorizadas.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 18),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Pesquisar referência…',
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final label in [
                'Todos',
                'Disponível',
                'Em processamento',
                'Em pausa',
                'Concluído',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: filter == label,
                    onSelected: (_) => setState(() => filter = label),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          const Panel(
            title: 'Sem trabalhos',
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Não existem trabalhos neste estado.'),
            ),
          ),
        ...visible.map(
          (w) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: line),
            ),
            child: InkWell(
              onTap: () => widget.open(w.id),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.id,
                      style: const TextStyle(
                        fontFamily: 'IBM Plex Mono',
                        fontSize: 12,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      w.typeName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${w.orderId} · ${w.current.name}',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        StatusBadge(w.status.label),
                        Text(w.deadline, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
