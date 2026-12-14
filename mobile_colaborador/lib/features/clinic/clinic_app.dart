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

  Future<void> load(int index) async {
    final version = ++revision;
    setState(() {
      tab = index;
      query = '';
      records = null;
      error = null;
    });
    try {
      final data = await ClinicRepository(auth!.apiClient)
          .load(session!.token!, ClinicSection.values[index]);
      if (mounted && version == revision) setState(() => records = data);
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
    title: 'Catarina Domingos — Clínica (protótipo)',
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
    final section = ClinicSection.values[tab];
    final rows = records
        ?.where(
          (r) => '${r.name} ${r.description}'.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: const LaboratoryMark(),
        title: Text(section.label),
        actions: [
          IconButton(
            onPressed: () => load(tab),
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
            child: Text(switch (section) {
              ClinicSection.patients =>
                'Protótipo · Nomes por encomenda. Podem existir homónimos.',
              ClinicSection.doctors =>
                'Protótipo · Médicos associados à clínica',
              ClinicSection.orders => 'Protótipo · Encomendas da clínica',
            }),
          ),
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
                    child: TextButton(
                      onPressed: () => load(tab),
                      child: Text(error!),
                    ),
                  )
                : rows == null
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? const Center(child: Text('Sem resultados.'))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) => Card(
                      child: ListTile(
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
