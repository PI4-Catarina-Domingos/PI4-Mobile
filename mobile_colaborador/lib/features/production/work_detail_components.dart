import 'package:flutter/material.dart';

import '../../core/theme.dart';

// Presenters for a future, authorized detail payload. The API workspace does
// not mount these components until that endpoint is implemented.
class WorkDetailSection extends StatelessWidget {
  const WorkDetailSection({
    super.key,
    required this.title,
    required this.entries,
  });

  final String title;
  final List<({String label, String value})> entries;

  @override
  Widget build(BuildContext context) => Panel(
    title: title,
    child: Column(
      children: [
        for (final entry in entries)
          ListTile(title: Text(entry.label), subtitle: Text(entry.value)),
      ],
    ),
  );
}

class StageTimeline extends StatelessWidget {
  const StageTimeline({super.key, required this.stages});

  final List<({String name, String statusLabel})> stages;

  @override
  Widget build(BuildContext context) => WorkDetailSection(
    title: 'Etapas',
    entries: [
      for (final stage in stages) (label: stage.name, value: stage.statusLabel),
    ],
  );
}

class FdiOdontogram extends StatelessWidget {
  const FdiOdontogram({super.key, required this.rows});

  final List<List<({String fdi, bool marked})>> rows;

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Odontograma',
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final tooth in row)
                  Semantics(
                    label: 'Dente ${tooth.fdi}',
                    selected: tooth.marked,
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Chip(
                        label: Text(tooth.fdi),
                        backgroundColor: tooth.marked
                            ? const Color(0xfff1ebdf)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

class WorkExecutionActions extends StatelessWidget {
  const WorkExecutionActions({super.key, required this.actions});

  final List<({String label, VoidCallback? onPressed})> actions;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final action in actions)
        OutlinedButton(onPressed: action.onPressed, child: Text(action.label)),
    ],
  );
}
