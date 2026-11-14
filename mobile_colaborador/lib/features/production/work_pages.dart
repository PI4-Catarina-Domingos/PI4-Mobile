import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'work.dart';

class WorkDetailPage extends StatelessWidget {
  const WorkDetailPage({super.key, required this.work, required this.execute});
  final Work work;
  final VoidCallback execute;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: PageBody(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: ink,
                border: Border(top: BorderSide(color: gold, width: 4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Eyebrow('WORK / ${work.id.replaceFirst('TR-', '')}'),
                      StatusBadge(work.status.label),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    work.typeName,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${work.orderId} · prazo ${work.deadline}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xffa29c93),
                    ),
                  ),
                  const SizedBox(height: 20),
                  LinearProgressIndicator(
                    value: work.progress / 100,
                    backgroundColor: const Color(0xff363636),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Panel(
              title: 'Informação técnica',
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) => Wrap(
                        spacing: 12,
                        runSpacing: 18,
                        children: [
                          for (final info in [
                            ('Etapa atual', work.current.name),
                            ('Prioridade', work.priority),
                            ('Paciente', work.patient),
                            ('Natureza', 'Digital'),
                          ])
                            SizedBox(
                              width: (constraints.maxWidth - 12) / 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    info.$1,
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    info.$2,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (work.notes.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 18),
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: Color(0xfffaf9f6),
                          border: Border(
                            left: BorderSide(color: gold, width: 3),
                          ),
                        ),
                        child: Text(
                          work.notes,
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Panel(
              title: 'Odontograma FDI',
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    const Text(
                      'DIREITA',
                      style: TextStyle(
                        fontFamily: 'IBM Plex Mono',
                        fontSize: 10,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) => Wrap(
                        spacing: 3,
                        runSpacing: 3,
                        children: [
                          for (final tooth in [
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
                          ])
                            Semantics(
                              label: 'Dente $tooth',
                              selected: [11, 12, 21].contains(tooth),
                              child: Container(
                                width: (constraints.maxWidth - 21) / 8,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: [11, 12, 21].contains(tooth)
                                      ? gold
                                      : Colors.white,
                                  border: Border.all(color: line),
                                ),
                                child: Column(
                                  children: [
                                    const ToothIcon(color: ink),
                                    Text(
                                      '$tooth',
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'ESQUERDA',
                      style: TextStyle(
                        fontFamily: 'IBM Plex Mono',
                        fontSize: 10,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Panel(
              title: 'Workflow',
              child: Column(
                children: [
                  for (final entry in work.stages.indexed)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: line)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 15,
                            backgroundColor:
                                entry.$2.status == StageStatus.pending
                                ? ivory
                                : gold,
                            child: Text(
                              '${entry.$1 + 1}',
                              style: const TextStyle(fontSize: 12, color: ink),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.$2.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                StatusBadge(entry.$2.status.label),
                                if (entry.$2.pauseReason != null)
                                  Text(entry.$2.pauseReason!),
                              ],
                            ),
                          ),
                          if (entry.$2.status == StageStatus.completed)
                            const Icon(Icons.check, size: 18),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Panel(
              title: 'Histórico da sessão',
              child: work.history.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Sem ações nesta sessão\nAs ações executadas serão registadas aqui.',
                      ),
                    )
                  : Column(
                      children: [
                        for (final event in work.history)
                          SurfaceTile(
                            leading: const Icon(Icons.check, color: gold),
                            title: Text(event.detail),
                            subtitle: Text(
                              '${event.actor} · ${event.time.hour.toString().padLeft(2, '0')}:${event.time.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      if (work.status != WorkStatus.completed)
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: execute,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Abrir execução'),
            ),
          ),
        ),
    ],
  );
}

class ExecutionPage extends StatelessWidget {
  const ExecutionPage({super.key, required this.work, required this.onChanged});
  final Work work;
  final VoidCallback onChanged;
  void act(
    BuildContext context,
    ProductionAction action,
    String stageId, [
    String reason = '',
  ]) {
    final changed = work.transition(action, stageId: stageId, reason: reason);
    onChanged();
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed
              ? work.history.first.detail
              : 'A transição não é compatível com o estado atual.',
        ),
      ),
    );
  }

  Future<void> confirm(BuildContext context, bool pause) async {
    final stageId = work.current.id;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ProductionSheet(pause: pause),
    );
    if (result != null && context.mounted) {
      act(
        context,
        pause ? ProductionAction.pause : ProductionAction.complete,
        stageId,
        result,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ink,
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white),
      child: PageBody(
        children: [
          Eyebrow('${work.id} / ${work.current.id}'),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(work.current.status.label),
          ),
          const SizedBox(height: 18),
          Text(
            work.current.name,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
          ),
          Text(work.typeName, style: const TextStyle(color: muted)),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xff151515),
              border: Border.all(color: const Color(0xff393939)),
            ),
            child: Column(
              children: [
                const Icon(Icons.access_time, color: gold, size: 32),
                const SizedBox(height: 18),
                const Eyebrow('PROGRESSO DO TRABALHO'),
                Text(
                  '${work.progress}%',
                  style: const TextStyle(
                    fontFamily: 'IBM Plex Mono',
                    fontSize: 60,
                  ),
                ),
                LinearProgressIndicator(
                  value: work.progress / 100,
                  backgroundColor: const Color(0xff383838),
                ),
              ],
            ),
          ),
          SurfaceTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: gold,
              child: Icon(Icons.person_outline, color: ink),
            ),
            title: const Text(
              'RESPONSÁVEL',
              style: TextStyle(fontSize: 10, color: muted),
            ),
            subtitle: Text(
              work.responsible,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          if (work.current.pauseReason != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(work.current.pauseReason!),
            ),
          const SizedBox(height: 16),
          if (work.current.status == StageStatus.available)
            FilledButton(
              onPressed: () =>
                  act(context, ProductionAction.start, work.current.id),
              child: const Text('Iniciar execução'),
            ),
          if (work.current.status == StageStatus.running) ...[
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () => confirm(context, true),
              child: const Text('Pausar'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => confirm(context, false),
              child: const Text('Concluir etapa'),
            ),
          ],
          if (work.current.status == StageStatus.paused)
            FilledButton(
              onPressed: () =>
                  act(context, ProductionAction.resume, work.current.id),
              child: const Text('Retomar etapa'),
            ),
          if (work.status == WorkStatus.completed)
            const Center(child: StatusBadge('Concluído')),
          const SizedBox(height: 20),
          const Text(
            'Ações incompatíveis são bloqueadas de acordo com o estado atual.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class ProductionSheet extends StatefulWidget {
  const ProductionSheet({super.key, required this.pause});
  final bool pause;
  @override
  State<ProductionSheet> createState() => _ProductionSheetState();
}

class _ProductionSheetState extends State<ProductionSheet> {
  String reason = '';
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              tooltip: 'Fechar',
              icon: const Icon(Icons.close),
            ),
          ),
          Text(
            widget.pause ? 'Pausar etapa?' : 'Concluir etapa?',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            widget.pause
                ? 'Indique obrigatoriamente o motivo.'
                : 'A etapa seguinte ficará disponível.',
          ),
          const SizedBox(height: 18),
          if (widget.pause)
            TextField(
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Justificação da pausa…',
              ),
              onChanged: (v) => setState(() => reason = v),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: widget.pause && reason.trim().isEmpty
                ? null
                : () => Navigator.pop(context, reason.trim()),
            child: Text(widget.pause ? 'Confirmar pausa' : 'Concluir etapa'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    ),
  );
}
