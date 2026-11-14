import '../features/production/work.dart';

// Snapshot of src/App.tsx: initialJobTypes, initialOrders, mobileNotifications.
const workflows = <String, List<String>>{
  'total': [
    'Receção',
    'Gesso',
    'Articulação',
    'Montagem de dentes',
    'Prova',
    'Preparação',
    'Finalização',
    'Faturação e envio',
  ],
  'fixa': [
    'Receção',
    'Preparação',
    'Produção',
    'Acabamento',
    'Controlo de qualidade',
  ],
  'goteira': [
    'Receção',
    'Preparação digital',
    'Impressão 3D',
    'Acabamento',
    'Controlo',
    'Envio',
  ],
  'coroa': [
    'Receção e preparação',
    'Modelação',
    'Produção',
    'Acabamento',
    'Controlo de qualidade',
  ],
  'ponte': ['Receção', 'Modelação', 'Produção', 'Acabamento', 'Controlo'],
  'removivel': [
    'Receção',
    'Gesso',
    'Articulação',
    'Montagem',
    'Prova',
    'Finalização',
  ],
};
List<Work> createDemoWorks() {
  Work seed(
    String id,
    String order,
    String name,
    String flow,
    String patient,
    String deadline,
    WorkStatus status, {
    int current = 0,
    String responsible = 'Por atribuir',
    String notes = '',
  }) {
    return Work(
      id: id,
      orderId: '#2026-$order',
      typeName: name,
      patient: patient,
      deadline: '$deadline Nov 2026',
      notes: notes,
      status: status,
      responsible: responsible,
      stages: workflows[flow]!
          .asMap()
          .entries
          .map(
            (e) => WorkStage(
              id: '$id-stage-${e.key + 1}',
              name: e.value,
              responsible: e.key == current ? responsible : 'Por atribuir',
              status: status == WorkStatus.completed || e.key < current
                  ? StageStatus.completed
                  : e.key > current
                  ? StageStatus.pending
                  : switch (status) {
                      WorkStatus.running => StageStatus.running,
                      WorkStatus.paused => StageStatus.paused,
                      _ => StageStatus.available,
                    },
            ),
          )
          .toList(),
    );
  }

  return [
    seed(
      'TR-0142',
      '0142',
      'Prótese Total',
      'total',
      'Maria Silva',
      '12',
      WorkStatus.running,
      current: 3,
      responsible: 'Ana Martins',
      notes: 'Maxilar superior · Acrílico PMMA · Cor A2',
    ),
    seed(
      'TR-0142-B',
      '0142',
      'Goteira',
      'goteira',
      'Maria Silva',
      '14',
      WorkStatus.completed,
      current: 5,
      responsible: 'Daniel Pereira',
      notes: 'Arcada inferior · Digital',
    ),
    seed(
      'TR-0151',
      '0151',
      'Aparelho Ortodôntico',
      'fixa',
      'Rita Lopes',
      '16',
      WorkStatus.available,
      notes: 'Arcada superior · Resina fotopolimerizável',
    ),
    seed(
      'TR-0145',
      '0145',
      'Prótese Híbrida',
      'fixa',
      'José Santos',
      '10',
      WorkStatus.paused,
      current: 2,
      responsible: 'Daniel Pereira',
      notes: 'Fluxo demonstrativo CAD/CAM',
    ),
    seed(
      'TR-0146-A',
      '0146',
      'Coroa',
      'coroa',
      'Ana Ferreira',
      '18',
      WorkStatus.pending,
    ),
    seed(
      'TR-0146-B',
      '0146',
      'Ponte',
      'ponte',
      'Ana Ferreira',
      '18',
      WorkStatus.pending,
    ),
    seed(
      'TR-0146-C',
      '0146',
      'Goteira',
      'goteira',
      'Ana Ferreira',
      '18',
      WorkStatus.pending,
    ),
    seed(
      'TR-0138',
      '0138',
      'Prótese Esquelética',
      'removivel',
      'Luís Martins',
      '08',
      WorkStatus.running,
      current: 1,
      responsible: 'João Ferreira',
    ),
    seed(
      'TR-0147',
      '0147',
      'Goteira',
      'goteira',
      'Ana Ferreira',
      '14',
      WorkStatus.pending,
      current: 2,
    ),
  ];
}

class DemoNotification {
  const DemoNotification(this.title, this.text, this.time, this.workId);
  final String title, text, time, workId;
}

const demoNotifications = [
  DemoNotification(
    'Nova etapa disponível',
    'Receção está disponível em TR-0151.',
    'Agora',
    'TR-0151',
  ),
  DemoNotification(
    'Prazo próximo',
    'TR-0142 tem prazo previsto para 12 Nov.',
    'Há 20 min',
    'TR-0142',
  ),
  DemoNotification(
    'Trabalho atribuído',
    'Montagem de dentes em TR-0142.',
    'Hoje · 09:10',
    'TR-0142',
  ),
];
