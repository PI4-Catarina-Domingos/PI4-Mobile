import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'production_controller.dart';
import 'production_repository.dart';

class ProductionStatusCard extends StatelessWidget {
  const ProductionStatusCard({
    super.key,
    required this.status,
    required this.onRetry,
    this.loadingQueues = false,
  });

  final ProductionStatus status;
  final VoidCallback onRetry;
  final bool loadingQueues;

  @override
  Widget build(BuildContext context) {
    final (title, text, icon) = switch (status) {
      ProductionStatus.loading => (
        'A consultar produção',
        'A verificar a disponibilidade na API.',
        Icons.sync,
      ),
      ProductionStatus.unavailable => (
        'Produção indisponível',
        'A produção ainda não está configurada na API. As filas serão mostradas quando estiverem disponíveis.',
        Icons.science_outlined,
      ),
      ProductionStatus.available => (
        'Produção disponível',
        loadingQueues
            ? 'A consultar as filas de trabalhos.'
            : 'Consulte os trabalhos da sua área.',
        Icons.check_circle_outline,
      ),
      ProductionStatus.empty => (
        'Sem trabalhos nas suas filas',
        'A API confirmou que não existem trabalhos atribuídos nem disponíveis para si.',
        Icons.inbox_outlined,
      ),
      ProductionStatus.offline => (
        'Falha de comunicação',
        'Não foi possível consultar a produção. Verifique a ligação e tente novamente.',
        Icons.cloud_off_outlined,
      ),
      ProductionStatus.accessDenied => (
        'Acesso à produção negado',
        'A sua sessão não tem acesso a esta área.',
        Icons.lock_outline,
      ),
    };
    final loading = status == ProductionStatus.loading || loadingQueues;
    return Panel(
      title: title,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: gold),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(color: muted, height: 1.5)),
            if (loading) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ] else if ({
              ProductionStatus.unavailable,
              ProductionStatus.offline,
              ProductionStatus.accessDenied,
            }.contains(status)) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Tentar novamente'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class WorkSummaryCard extends StatelessWidget {
  const WorkSummaryCard({super.key, required this.work, this.onTap});

  final WorkSummary work;
  final VoidCallback? onTap;

  static const statusLabels = {
    'AVAILABLE': 'Disponível',
    'BLOCKED': 'Bloqueado',
    'IN_PROGRESS': 'Em execução',
    'PAUSED': 'Em pausa',
    'COMPLETED': 'Concluído',
  };
  static const priorityLabels = {
    'NORMAL': 'Normal',
    'URGENT': 'Urgente',
    'HIGH': 'Alta',
  };

  @override
  Widget build(BuildContext context) {
    final state = statusLabels[work.status];
    final priority = priorityLabels[work.priority];
    final due = work.dueDate;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                work.typeName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(work.id, style: const TextStyle(color: muted, fontSize: 12)),
              if (state != null || priority != null || due != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (state != null) StatusBadge(state),
                    if (priority != null) StatusBadge('Prioridade $priority'),
                    if (due != null)
                      StatusBadge(
                        'Prazo ${due.day.toString().padLeft(2, '0')}/'
                        '${due.month.toString().padLeft(2, '0')}/${due.year}',
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerRight,
                child: Icon(Icons.chevron_right, color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef ProductionCommand = Future<ProductionFailure?> Function(
  String action,
  ProductionStage stage, {
  String? reason,
  String? assigneeId,
  String? nextStageId,
});

class ProductionWorkDetailView extends StatelessWidget {
  const ProductionWorkDetailView({
    super.key,
    required this.detail,
    required this.loading,
    required this.commanding,
    required this.error,
    required this.userId,
    required this.onBack,
    required this.onRetry,
    required this.onCommand,
    this.collaboration,
  });

  final ProductionWorkDetail? detail;
  final bool loading;
  final bool commanding;
  final String? error;
  final String userId;
  final VoidCallback onBack;
  final VoidCallback onRetry;
  final ProductionCommand onCommand;
  final Widget? collaboration;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final work = detail;
    if (work == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error ?? 'Não foi possível carregar o trabalho.'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
            TextButton(onPressed: onBack, child: const Text('Voltar')),
          ],
        ),
      );
    }

    final currentIndex = work.stages.indexWhere(
      (stage) => {'AVAILABLE', 'IN_PROGRESS', 'PAUSED'}.contains(stage.status),
    );
    final current = currentIndex < 0 ? null : work.stages[currentIndex];
    final ownsCurrent = current?.assigneeId == userId;
    final nextStage = currentIndex >= 0 && currentIndex + 1 < work.stages.length
        ? work.stages[currentIndex + 1]
        : null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onBack,
              tooltip: 'Voltar aos trabalhos',
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                work.typeName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        Text('Trabalho ${work.id}', style: const TextStyle(color: muted)),
        const SizedBox(height: 14),
        Panel(
          title: 'Etapas',
          child: Column(
            children: [
              for (final (index, stage) in work.stages.indexed)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: stage.status == 'COMPLETED' ? gold : ivory,
                    child: Text('${index + 1}'),
                  ),
                  title: Text(stage.name),
                  subtitle: Text(_stageStatus(stage.status)),
                  trailing: stage.status == 'COMPLETED'
                      ? const Icon(Icons.check, color: gold)
                      : null,
                ),
            ],
          ),
        ),
        if (current != null) ...[
          const SizedBox(height: 12),
          Panel(
            title: 'Estado atual',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    current.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(_stageStatus(current.status)),
                  if (current.pauseReason != null) ...[
                    const SizedBox(height: 8),
                    Text('Justificação: ${current.pauseReason}'),
                  ],
                  const SizedBox(height: 14),
                  if (current.status == 'AVAILABLE' &&
                      current.assigneeId == null)
                    FilledButton(
                      onPressed: commanding
                          ? null
                          : () => onCommand('CLAIM', current),
                      child: const Text('Assumir etapa'),
                    ),
                  if (current.status == 'AVAILABLE' && ownsCurrent)
                    FilledButton(
                      onPressed: commanding
                          ? null
                          : () => onCommand('START', current),
                      child: const Text('Iniciar execução'),
                    ),
                  if (current.status == 'AVAILABLE' &&
                      ownsCurrent &&
                      work.recipients.isNotEmpty)
                    OutlinedButton(
                      onPressed: commanding
                          ? null
                          : () => _forward(context, current),
                      child: const Text('Encaminhar'),
                    ),
                  if (current.status == 'IN_PROGRESS' && ownsCurrent) ...[
                    OutlinedButton(
                      onPressed: commanding
                          ? null
                          : () => _pause(context, current),
                      child: const Text('Pausar'),
                    ),
                    FilledButton(
                      onPressed: commanding
                          ? null
                          : () => onCommand(
                              'COMPLETE',
                              current,
                              nextStageId: nextStage?.id,
                            ),
                      child: const Text('Concluir etapa'),
                    ),
                  ],
                  if (current.status == 'PAUSED' && ownsCurrent)
                    FilledButton(
                      onPressed: commanding
                          ? null
                          : () => onCommand('RESUME', current),
                      child: const Text('Retomar execução'),
                    ),
                  if (commanding) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
        ] else
          const Panel(
            title: 'Estado atual',
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Todas as etapas deste trabalho estão concluídas.'),
            ),
          ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!, style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 12),
        Panel(
          title: 'Histórico',
          child: work.events.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Ainda não existem operações registadas.'),
                )
              : Column(
                  children: [
                    for (final event in work.events)
                      ListTile(
                        leading: const Icon(Icons.history, color: gold),
                        title: Text(_eventTitle(event.operation)),
                        subtitle: Text(
                          '${event.occurredAt.toLocal()}'
                          '${event.reason == null ? '' : '\n${event.reason}'}',
                        ),
                      ),
                  ],
                ),
        ),
        ?collaboration,
      ],
    );
  }

  String _stageStatus(String value) => switch (value) {
    'BLOCKED' => 'Bloqueada',
    'AVAILABLE' => 'Disponível',
    'IN_PROGRESS' => 'Em execução',
    'PAUSED' => 'Em pausa',
    'COMPLETED' => 'Concluída',
    _ => value,
  };

  String _eventTitle(String value) => switch (value) {
    'CLAIM' => 'Etapa assumida',
    'START' => 'Execução iniciada',
    'PAUSE' => 'Execução pausada',
    'RESUME' => 'Execução retomada',
    'COMPLETE' => 'Etapa concluída',
    'FORWARD' => 'Execução encaminhada',
    'NEXT_AVAILABLE' => 'Etapa seguinte disponível',
    _ => value,
  };

  Future<void> _pause(BuildContext context, ProductionStage stage) async {
    final reason = await _reasonDialog(context, 'Justificação da pausa');
    if (reason != null && context.mounted) {
      await onCommand('PAUSE', stage, reason: reason);
    }
  }

  Future<void> _forward(BuildContext context, ProductionStage stage) async {
    final details = await _forwardDialog(context);
    if (details != null && context.mounted) {
      await onCommand(
        'FORWARD',
        stage,
        assigneeId: details.$1,
        reason: details.$2,
      );
    }
  }

  Future<String?> _reasonDialog(BuildContext context, String title) async {
    var reason = '';
    String? validationError;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Motivo obrigatório',
                ),
                onChanged: (value) => setDialogState(() {
                  reason = value;
                  validationError = null;
                }),
              ),
              if (validationError != null)
                Text(
                  validationError!,
                  style: const TextStyle(color: Colors.red),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final value = reason.trim();
                if (value.isEmpty) {
                  setDialogState(
                    () => validationError = 'A justificação é obrigatória.',
                  );
                  return;
                }
                Navigator.pop(context, value);
              },
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    );
    return result;
  }

  Future<(String, String)?> _forwardDialog(BuildContext context) async {
    var assignee = '';
    var reason = '';
    String? validationError;
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Encaminhar etapa'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Colaborador elegível',
                ),
                items: [
                  for (final entry in detail!.recipients.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        '${entry.value} · ${entry.key.split('-').first}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setDialogState(() {
                  assignee = value ?? '';
                  validationError = null;
                }),
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Justificação'),
                minLines: 2,
                maxLines: 3,
                onChanged: (value) => setDialogState(() {
                  reason = value;
                  validationError = null;
                }),
              ),
              if (validationError != null)
                Text(
                  validationError!,
                  style: const TextStyle(color: Colors.red),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final assigneeId = assignee.trim();
                final justification = reason.trim();
                if (assigneeId.isEmpty || justification.isEmpty) {
                  setDialogState(
                    () => validationError = 'Preencha colaborador e motivo.',
                  );
                  return;
                }
                Navigator.pop(context, (assigneeId, justification));
              },
              child: const Text('Encaminhar'),
            ),
          ],
        ),
      ),
    );
    return result;
  }
}
