enum WorkStatus {
  available('Disponível'),
  pending('Por iniciar'),
  running('Em processamento'),
  paused('Em pausa'),
  completed('Concluído');

  const WorkStatus(this.label);
  final String label;
}

enum StageStatus {
  pending('Pendente'),
  available('Disponível'),
  running('Em execução'),
  paused('Em pausa'),
  completed('Concluída');

  const StageStatus(this.label);
  final String label;
}

enum ProductionAction { start, pause, resume, complete }

class WorkStage {
  WorkStage({
    required this.id,
    required this.name,
    required this.status,
    this.responsible = 'Por atribuir',
  });
  final String id, name;
  StageStatus status;
  String responsible;
  String? pauseReason;
  DateTime? startedAt, completedAt;
}

class HistoryEvent {
  const HistoryEvent(this.detail, this.stageId, this.time);
  final String detail, stageId;
  final DateTime time;
  String get actor => 'Ana Martins';
}

class Work {
  Work({
    required this.id,
    required this.orderId,
    required this.typeName,
    required this.deadline,
    required this.patient,
    required this.stages,
    required this.status,
    this.notes = '',
    this.responsible = 'Por atribuir',
    this.priority = 'Normal',
  });
  final String id, orderId, typeName, deadline, patient, notes, priority;
  final List<WorkStage> stages;
  final List<HistoryEvent> history = [];
  WorkStatus status;
  String responsible;
  WorkStage get current => stages.firstWhere(
    (s) => [
      StageStatus.available,
      StageStatus.running,
      StageStatus.paused,
    ].contains(s.status),
    orElse: () => stages.last,
  );
  int get progress =>
      (stages.where((s) => s.status == StageStatus.completed).length /
              stages.length *
              100)
          .round();
  // Mirrors MobileExecution and transitionWork; no API or administrative rules.
  bool transition(
    ProductionAction action, {
    required String stageId,
    String reason = '',
  }) {
    final stage = current;
    if (stage.id != stageId || status == WorkStatus.completed) return false;
    final now = DateTime.now();
    String detail;
    switch (action) {
      case ProductionAction.start:
        if (stage.status != StageStatus.available) return false;
        stage.status = StageStatus.running;
        stage.responsible = responsible = 'Ana Martins';
        stage.startedAt = now;
        status = WorkStatus.running;
        detail = 'Etapa iniciada';
      case ProductionAction.pause:
        if (stage.status != StageStatus.running || reason.trim().isEmpty) {
          return false;
        }
        stage.status = StageStatus.paused;
        stage.pauseReason = reason.trim();
        status = WorkStatus.paused;
        detail = 'Etapa pausada: ${reason.trim()}';
      case ProductionAction.resume:
        if (stage.status != StageStatus.paused) return false;
        stage.status = StageStatus.running;
        stage.pauseReason = null;
        status = WorkStatus.running;
        detail = 'Etapa retomada';
      case ProductionAction.complete:
        if (stage.status != StageStatus.running) return false;
        stage.status = StageStatus.completed;
        stage.completedAt = now;
        final index = stages.indexOf(stage);
        if (index == stages.length - 1) {
          status = WorkStatus.completed;
          detail = 'Trabalho concluído';
        } else {
          stages[index + 1].status = StageStatus.available;
          stages[index + 1].responsible = responsible = 'Por atribuir';
          status = WorkStatus.available;
          detail = 'Etapa concluída; etapa seguinte disponível';
        }
    }
    history.insert(0, HistoryEvent(detail, stageId, now));
    return true;
  }
}
