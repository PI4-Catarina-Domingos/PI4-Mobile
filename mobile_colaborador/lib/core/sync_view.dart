import 'package:flutter/material.dart';

import 'mobile_sync.dart';
import 'theme.dart';

String shortDate(DateTime value) {
  final d = value.toLocal();
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(d.day)}/${pad(d.month)} · ${pad(d.hour)}:${pad(d.minute)}';
}

class SyncView extends StatelessWidget {
  const SyncView({
    super.key,
    this.settings = false,
    this.onRefresh,
    this.onReview,
  });
  final bool settings;
  final Future<void> Function()? onRefresh;
  final ValueChanged<String>? onReview;

  @override
  Widget build(BuildContext context) {
    final sync = SyncScope.of(context);
    if (sync == null) return const SizedBox.shrink();
    final pending = sync.operations.values
        .where((row) => row['status'] == 'Pendente')
        .length;
    final label = switch (sync.link) {
      LinkState.online => 'Online',
      LinkState.offline => 'Sem ligação',
      LinkState.stale => 'Dados desatualizados',
      LinkState.connecting => 'A estabelecer ligação',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              switch (sync.link) {
                LinkState.connecting => Icons.cloud_sync_outlined,
                LinkState.online => Icons.cloud_done_outlined,
                LinkState.stale => Icons.update,
                LinkState.offline => Icons.cloud_off_outlined,
              },
              size: 19,
              color: sync.online ? const Color(0xff235745) : accentText,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$label${sync.last == null ? '' : '  ·  ${shortDate(sync.last!)}'}',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Sincronizar agora',
              onPressed: sync.busy
                  ? null
                  : () async {
                      await sync.refresh();
                      if (context.mounted && sync.online) {
                        await onRefresh?.call();
                      }
                    },
              icon: sync.busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
            ),
          ],
        ),
        if (sync.link == LinkState.offline || sync.link == LinkState.stale)
          const Text(
            'A informação pode estar desatualizada. Sincronize antes de continuar.',
          ),
        if (pending > 0)
          Text(
            'Por confirmar: $pending. Consulte o histórico antes de repetir qualquer operação.',
          ),
        if (settings) ...[
          const Divider(),
          const Eyebrow('DEFINIÇÕES'),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Atualização frequente'),
            subtitle: Text(
              'Com a aplicação aberta · a cada ${sync.period.inMinutes} min',
            ),
            value: sync.fast,
            onChanged: sync.cadence,
          ),
          Text('Sessão válida até ${shortDate(sync.session.expiresAt!)}'),
          if (sync.operations.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Registo de operações'),
              children: [
                for (final r
                    in (sync.operations.values.toList()
                      ..sort((a, b) => (b['at'] as String).compareTo(a['at']))))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      "${const {'CLAIM': 'Assumir', 'START': 'Iniciar', 'PAUSE': 'Pausar', 'RESUME': 'Retomar', 'COMPLETE': 'Concluir', 'FORWARD': 'Encaminhar', 'NOTE': 'Nota', 'DOCUMENT': 'Documento'}[r['action']]} · ${r['status']}",
                    ),
                    subtitle: Text(
                      "${shortDate(DateTime.parse(r['at']))} · ${(r['work'] as String).substring(0, 8)}",
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onReview == null ? null : () => onReview!(r['work']),
                  ),
              ],
            ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}

class DashboardFigures extends StatelessWidget {
  const DashboardFigures(this.figures, {super.key});
  final Map<String, int> figures;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ink,
    child: LayoutBuilder(
      builder: (context, c) {
        final columns =
            c.maxWidth >= 610 && MediaQuery.textScalerOf(context).scale(14) < 20
            ? 4
            : 2;
        final cells = figures.entries.toList();
        return Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
          border: const TableBorder.symmetric(
            inside: BorderSide(color: Color(0xff383735)),
          ),
          children: [
            for (int i = 0; i < cells.length; i += columns)
              TableRow(
                children: [
                  for (final entry in cells.skip(i).take(columns))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(15, 14, 12, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.value.toString().padLeft(2, '0'),
                            style: const TextStyle(
                              fontFamily: 'IBM Plex Mono',
                              color: Color(0xffe6c794),
                              fontSize: 28,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            entry.key,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 9),
    child: Row(
      children: [
        Expanded(child: Eyebrow(label.toUpperCase())),
        const SizedBox(width: 24, child: Divider(color: gold, thickness: 2)),
      ],
    ),
  );
}
