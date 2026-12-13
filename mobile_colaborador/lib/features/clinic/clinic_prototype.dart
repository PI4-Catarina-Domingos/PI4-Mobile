import 'package:flutter/material.dart';

import '../../core/theme.dart';

class ClinicPrototypeApp extends StatelessWidget {
  const ClinicPrototypeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Catarina Domingos — Clínica (protótipo)',
    theme: atelierTheme(),
    home: const ClinicWorkspace(),
  );
}

class _Doctor {
  const _Doctor(this.name, this.specialty, this.code);

  final String name;
  final String specialty;
  final String code;
}

class _Patient {
  const _Patient({
    required this.name,
    required this.code,
    this.contact = '',
    this.active = true,
  });

  final String name;
  final String code;
  final String contact;
  final bool active;
}

const _doctors = [
  _Doctor('Dra. Exemplo 01', 'Medicina Dentária', 'MED-001'),
  _Doctor('Dr. Exemplo 02', 'Ortodontia', 'MED-002'),
  _Doctor('Dra. Exemplo 03', 'Prótese Dentária', 'MED-003'),
];

const _initialPatients = [
  _Patient(name: 'Paciente Demonstração 01', code: 'PAC-001'),
  _Patient(name: 'Paciente Demonstração 02', code: 'PAC-002'),
  _Patient(name: 'Paciente Demonstração 03', code: 'PAC-003', active: false),
];

class ClinicWorkspace extends StatefulWidget {
  const ClinicWorkspace({super.key});

  @override
  State<ClinicWorkspace> createState() => _ClinicWorkspaceState();
}

class _ClinicWorkspaceState extends State<ClinicWorkspace> {
  final _searchController = TextEditingController();
  final _patients = [..._initialPatients];
  int _tabIndex = 0;
  String _query = '';
  String _patientFilter = 'Todos';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _registerPatient() async {
    final patient = await Navigator.of(context).push<_Patient>(
      MaterialPageRoute(builder: (_) => const _PatientRegistrationPage()),
    );
    if (patient == null || !mounted) return;
    setState(() {
      _patients.insert(0, patient);
      _tabIndex = 1;
      _query = '';
      _searchController.clear();
      _patientFilter = 'Todos';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPatients = _tabIndex == 1;
    return Scaffold(
      appBar: AppBar(
        leading: const LaboratoryMark(),
        title: Text(isPatients ? 'Pacientes' : 'Médicos'),
        actions: [
          IconButton(
            tooltip: 'Limpar pesquisa',
            onPressed: _query.isEmpty
                ? null
                : () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: Column(
        children: [
          const _PrototypeNotice(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: isPatients
                    ? 'Pesquisar pacientes'
                    : 'Pesquisar médicos',
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Expanded(child: isPatients ? _patientList() : _doctorList()),
        ],
      ),
      floatingActionButton: isPatients
          ? FloatingActionButton.extended(
              onPressed: _registerPatient,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Registar paciente'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          setState(() {
            _tabIndex = index;
            _query = '';
            _searchController.clear();
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.medical_services_outlined),
            label: 'Médicos',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Pacientes',
          ),
        ],
      ),
    );
  }

  Widget _doctorList() {
    final doctors = _doctors
        .where(
          (doctor) =>
              doctor.name.toLowerCase().contains(_query.toLowerCase()) ||
              doctor.specialty.toLowerCase().contains(_query.toLowerCase()) ||
              doctor.code.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    if (doctors.isEmpty) {
      return const _EmptyState('Não foram encontrados médicos.');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        const _SectionIntro(
          eyebrow: 'EQUIPA CLÍNICA',
          title: 'Médicos',
          description: 'Diretório demonstrativo da clínica.',
        ),
        for (final doctor in doctors)
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(doctor.name),
              subtitle: Text('${doctor.specialty}\n${doctor.code}'),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _DoctorProfilePage(doctor: doctor),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _patientList() {
    final patients = _patients.where((patient) {
      final matchesQuery =
          patient.name.toLowerCase().contains(_query.toLowerCase()) ||
          patient.code.toLowerCase().contains(_query.toLowerCase());
      final matchesFilter = switch (_patientFilter) {
        'Ativos' => patient.active,
        'Inativos' => !patient.active,
        _ => true,
      };
      return matchesQuery && matchesFilter;
    }).toList();
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              for (final filter in ['Todos', 'Ativos', 'Inativos'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter),
                    selected: _patientFilter == filter,
                    onSelected: (_) => setState(() => _patientFilter = filter),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: patients.isEmpty
              ? const _EmptyState('Não foram encontrados pacientes.')
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    const _SectionIntro(
                      eyebrow: 'REGISTO CLÍNICO',
                      title: 'Pacientes',
                      description: 'Lista e filtros com dados demonstrativos.',
                    ),
                    for (final patient in patients)
                      Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(patient.name),
                          subtitle: Text(
                            '${patient.code} · ${patient.active ? 'Ativo' : 'Inativo'}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  _PatientProfilePage(patient: patient),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _PrototypeNotice extends StatelessWidget {
  const _PrototypeNotice();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: const Color(0xfffff2d8),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    child: const Text(
      'Protótipo · dados de exemplo · sem ligação à API',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

class _SectionIntro extends StatelessWidget {
  const _SectionIntro({
    required this.eyebrow,
    required this.title,
    required this.description,
  });

  final String eyebrow;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 6),
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(description, style: const TextStyle(color: muted)),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}

class _DoctorProfilePage extends StatelessWidget {
  const _DoctorProfilePage({required this.doctor});

  final _Doctor doctor;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ficha do médico')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _PrototypeNotice(),
        const SizedBox(height: 16),
        const CircleAvatar(
          radius: 34,
          child: Icon(Icons.person_outline, size: 36),
        ),
        const SizedBox(height: 16),
        Text(
          doctor.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(doctor.specialty, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Identificador demonstrativo'),
                subtitle: Text(doctor.code),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Dados profissionais'),
                subtitle: Text('A validar com os requisitos da clínica.'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PatientProfilePage extends StatelessWidget {
  const _PatientProfilePage({required this.patient});

  final _Patient patient;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ficha do paciente')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _PrototypeNotice(),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(patient.name),
                subtitle: Text(patient.code),
                trailing: StatusBadge(patient.active ? 'Ativo' : 'Inativo'),
              ),
              if (patient.contact.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.contact_phone_outlined),
                  title: Text(patient.contact),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => _OdontogramPage(patient: patient),
            ),
          ),
          icon: const Icon(Icons.grid_view),
          label: const Text('Abrir odontograma'),
        ),
        const SizedBox(height: 12),
        const Text(
          'A ficha e os dados clínicos são apenas demonstrativos. '
          'Não guardar nem utilizar informação real neste protótipo.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted),
        ),
      ],
    ),
  );
}

class _OdontogramPage extends StatefulWidget {
  const _OdontogramPage({required this.patient});

  final _Patient patient;

  @override
  State<_OdontogramPage> createState() => _OdontogramPageState();
}

class _OdontogramPageState extends State<_OdontogramPage> {
  final Set<int> _selectedTeeth = {};

  @override
  Widget build(BuildContext context) {
    const upper = [
      18,
      17,
      16,
      15,
      14,
      13,
      12,
      11,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
    ];
    const lower = [
      48,
      47,
      46,
      45,
      44,
      43,
      42,
      41,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
    ];
    final selectedTeeth = _selectedTeeth.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Odontograma')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _PrototypeNotice(),
          const SizedBox(height: 16),
          Text(
            widget.patient.name,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          const Text(
            'Seleciona dentes para demonstrar a interação. '
            'A seleção não é guardada.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 20),
          const Text('MAXILAR', textAlign: TextAlign.center),
          const SizedBox(height: 8),
          _ToothRow(teeth: upper, selected: _selectedTeeth, onTap: _toggle),
          const Divider(height: 32),
          const Text('MANDÍBULA', textAlign: TextAlign.center),
          const SizedBox(height: 8),
          _ToothRow(teeth: lower, selected: _selectedTeeth, onTap: _toggle),
          const SizedBox(height: 24),
          Text(
            'Dentes selecionados: ${selectedTeeth.isEmpty ? 'nenhum' : selectedTeeth}',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _toggle(int tooth) {
    setState(() {
      if (!_selectedTeeth.add(tooth)) _selectedTeeth.remove(tooth);
    });
  }
}

class _ToothRow extends StatelessWidget {
  const _ToothRow({
    required this.teeth,
    required this.selected,
    required this.onTap,
  });

  final List<int> teeth;
  final Set<int> selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 4,
    runSpacing: 8,
    children: [
      for (final tooth in teeth)
        SizedBox(
          width: 40,
          height: 48,
          child: Tooltip(
            message: 'Dente $tooth',
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(40, 48),
                backgroundColor: selected.contains(tooth) ? gold : Colors.white,
              ),
              onPressed: () => onTap(tooth),
              child: Text(
                '$tooth',
                style: const TextStyle(fontSize: 10, color: ink),
              ),
            ),
          ),
        ),
    ],
  );
}

class _PatientRegistrationPage extends StatefulWidget {
  const _PatientRegistrationPage();

  @override
  State<_PatientRegistrationPage> createState() =>
      _PatientRegistrationPageState();
}

class _PatientRegistrationPageState extends State<_PatientRegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Registar paciente')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _PrototypeNotice(),
          const SizedBox(height: 16),
          const _SectionIntro(
            eyebrow: 'NOVO REGISTO',
            title: 'Dados do paciente',
            description:
                'Campos provisórios. Validar os requisitos e a base legal '
                'antes de recolher dados reais.',
          ),
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nome completo *'),
            textCapitalization: TextCapitalization.words,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Indica o nome do paciente.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _contactController,
            decoration: const InputDecoration(
              labelText: 'Contacto (opcional)',
              hintText: 'Telefone ou email',
            ),
            keyboardType: TextInputType.text,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            child: const Text('Guardar no protótipo'),
          ),
        ],
      ),
    ),
  );

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _Patient(
        name: _nameController.text.trim(),
        code: 'PAC-DEMO-${DateTime.now().millisecondsSinceEpoch}',
        contact: _contactController.text.trim(),
      ),
    );
  }
}
