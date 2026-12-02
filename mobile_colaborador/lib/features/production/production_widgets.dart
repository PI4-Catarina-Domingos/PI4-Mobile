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
  const WorkSummaryCard({super.key, required this.work});

  final WorkSummary work;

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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(work.typeName, style: Theme.of(context).textTheme.titleMedium),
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
          ],
        ),
      ),
    );
  }
}
