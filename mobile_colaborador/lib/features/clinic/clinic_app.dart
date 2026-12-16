import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../auth/api_auth_repository.dart';
import '../auth/auth_session.dart';
import '../auth/login_page.dart';
import 'clinic_repository.dart';

class ClinicApp extends StatefulWidget {
  const ClinicApp({
    super.key,
    this.baseUrl = const String.fromEnvironment('PI4_API_BASE_URL'),
    this.repository,
  });

  final String baseUrl;
  final ApiAuthRepository? repository;

  @override
  State<ClinicApp> createState() => _ClinicAppState();
}

class _ClinicAppState extends State<ClinicApp> with WidgetsBindingObserver {
  ApiAuthRepository? auth;
  AuthSession? session;
  Timer? expiry;
  String? notice;
  String query = '';
  int tab = 0;
  int revision = 0;
  List<ClinicEntry>? records;
  String? error;
  bool registryAvailable = false;
  bool showingRecords = false;
  String? orderId;
  String? patientId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      auth = widget.repository ?? ApiAuthRepository(baseUrl: widget.baseUrl);
    } on ArgumentError {
      notice = 'O serviço da clínica não está configurado.';
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (session == null) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(load(tab));
    } else if (state == AppLifecycleState.paused) {
      setState(() {
        revision++;
        records = null;
        query = '';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    expiry?.cancel();
    if (widget.repository == null) auth?.dispose();
    super.dispose();
  }

  Future<void> login(String email, String password) async {
    final result = await auth!.login(email, password);
    if (result.user.role != AccountRole.clinic ||
        result.user.clinicId == null) {
      try {
        await auth!.logout(result);
      } on AuthException {
        // Never open the directory for an unsupported account.
      }
      throw const AuthException(
        'Esta conta não tem acesso à aplicação da clínica.',
        code: 'FORBIDDEN',
      );
    }
    if (!mounted) return;
    expiry = Timer(
      result.expiresAt!.difference(DateTime.now()),
      () => clear('A sessão expirou.'),
    );
    session = result;
    await load(0);
  }

  void clear(String? message) {
    expiry?.cancel();
    if (!mounted) return;
    setState(() {
      revision++;
      notice = message;
      records = null;
      session = null;
      query = '';
      tab = 0;
      registryAvailable = showingRecords = false;
      orderId = patientId = null;
    });
  }

  Future<void> logout() async {
    final current = session;
    if (current == null) return;
    clear(null);
    final version = revision;
    try {
      await auth!.logout(current);
    } on AuthException {
      if (mounted && revision == version) {
        setState(
          () => notice = 'Sessão encerrada no dispositivo. Revogação no servidor por confirmar.',
        );
      }
    }
  }

  Future<void> load(
    int index, {
    bool registered = false,
    String? order,
    String? patient,
  }) async {
    final version = ++revision;
    setState(() {
      tab = index;
      orderId = order;
      patientId = patient;
      showingRecords = registered;
      query = '';
      records = null;
      error = null;
    });
    try {
      final repo = ClinicRepository(auth!.apiClient);
      final token = session!.token!;
      final section = registered
          ? ClinicSection.records
          : ClinicSection.values[index];
      final data = order != null
          ? await repo.order(token, order)
          : await repo.load(token, section, patientId: patient);
      var available = registryAvailable;
      if (section == ClinicSection.patients && order == null) {
        try {
          available = await repo.hasRegistry(token);
        } on ApiTransportError catch (e) {
          if (e.code == 'UNAUTHENTICATED') rethrow;
          available = false;
        }
      }
      if (mounted && version == revision) {
        setState(() {
          records = data;
          registryAvailable = available;
        });
      }
    } on ApiTransportError catch (e) {
      if (!mounted || version != revision) return;
      if (e.code == 'UNAUTHENTICATED') {
        clear(e.message);
      } else {
        setState(() => error = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Catarina Domingos — Clínica',
    theme: atelierTheme(),
    home: auth == null
        ? Scaffold(body: Center(child: Text(notice!)))
        : session == null
        ? LoginPage(
            key: ValueKey(notice),
            onLogin: login,
            demoMode: false,
            clinic: true,
            sessionNotice: notice,
          )
        : directory(),
  );

  Widget directory() {
    final section = showingRecords
        ? ClinicSection.records
        : ClinicSection.values[tab];
    final detail = orderId != null;
    void refresh() => load(
      tab,
      registered: showingRecords,
      order: orderId,
      patient: patientId,
    );
    final rows = records
        ?.where(
          (r) => '${r.name} ${r.description}'.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: detail || patientId != null
            ? BackButton(
                onPressed: () {
                  if (detail) {
                    load(tab, patient: patientId);
                  } else {
                    load(1, registered: true);
                  }
                },
              )
            : const LaboratoryMark(),
        title: Text(detail ? 'Encomenda' : section.label),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: logout,
            tooltip: 'Terminar sessão',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              detail
                  ? 'Trabalhos da encomenda'
                  : switch (section) {
                      ClinicSection.records => 'Fichas ativas da clínica',
                      ClinicSection.patients =>
                        'Nomes por encomenda. Podem existir homónimos.',
                      ClinicSection.doctors => 'Médicos associados à clínica',
                      ClinicSection.orders => 'Encomendas da clínica',
                    },
            ),
          ),
          if (tab == 1 && registryAvailable && !detail)
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Por encomenda')),
                ButtonSegment(value: true, label: Text('Fichas')),
              ],
              selected: {showingRecords},
              onSelectionChanged: (v) => load(1, registered: v.single),
            ),
          if (!detail)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: ValueKey(revision),
                decoration: const InputDecoration(
                  hintText: 'Pesquisar',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) =>
                    setState(() => query = value.trim().toLowerCase()),
              ),
            ),
          Expanded(
            child: error != null
                ? Center(
                    child: TextButton(onPressed: refresh, child: Text(error!)),
                  )
                : rows == null
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? const Center(child: Text('Sem resultados.'))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) => Card(
                      child: ListTile(
                        onTap: detail || section == ClinicSection.doctors
                            ? null
                            : () {
                                if (section == ClinicSection.records) {
                                  load(2, patient: rows[i].id);
                                } else {
                                  load(
                                    tab,
                                    order: rows[i].id,
                                    patient: patientId,
                                  );
                                }
                              },
                        trailing: !detail && section != ClinicSection.doctors
                            ? const Icon(Icons.chevron_right)
                            : null,
                        title: Text(rows[i].name),
                        subtitle: Text(rows[i].description),
                      ),
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: load,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.medical_services_outlined),
            label: 'Médicos',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Pacientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Encomendas',
          ),
        ],
      ),
    );
  }
}
