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
